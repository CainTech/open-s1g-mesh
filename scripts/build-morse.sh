#!/usr/bin/env bash
# open-s1g-mesh - build the Morse Micro MM8108 driver, morse_cli and the S1G wpa_supplicant
# from Morse Micro's PUBLIC repositories at one pinned release.
#
# Nothing from those repositories is stored in this project: they are cloned onto the machine
# you run this on, under their own licences. Read those licences before redistributing builds.
#
# SPDX-License-Identifier: GPL-2.0-or-later
set -e
HM_ROOT="${HM_ROOT:-/opt/s1g-mesh}"
# shellcheck source=../lib/common.sh
. "$HM_ROOT/lib/common.sh"
need_root
hm_load_config
hm_validate radio

# Every Morse repo MUST be on the same release. A supplicant from a different line (for example
# the hostap repo's default branch, which was the old 1.x line) cannot peer with a 2.x driver.
VERSION="${MORSE_VERSION:-mm8108-2.0.0}"
SRC="${MORSE_SRC:-/usr/local/src/s1g-mesh}"
DRIVER_DIR="$SRC/morse_driver"
CLI_DIR="$SRC/morse_cli"
FIRMWARE_DIR="$SRC/morse-firmware"
HOSTAP_DIR="$SRC/hostap"
BUILD_MARK="/usr/local/sbin/.s1g-mesh-build-$VERSION"
mkdir -p "$SRC"

# Driver build options. CONFIG_MORSE_USB=y matches the reference hardware (Gateworks GW16167 on an
# M.2 E-key carrier). Change MORSE_BUILD_FLAGS for an SDIO/SPI module. The country here is only the
# driver's compiled-in default; the module option written by setup-node.sh is what it runs with.
MORSE_BUILD_FLAGS="${MORSE_BUILD_FLAGS:-CONFIG_MORSE_USB=y CONFIG_MORSE_USER_ACCESS=y CONFIG_MORSE_VENDOR_COMMAND=y CONFIG_MORSE_POWERSAVE_MODE=0 CONFIG_MORSE_RC=y CONFIG_MORSE_MONITOR=y CONFIG_MORSE_DEBUGFS=y CONFIG_WLAN_VENDOR_MORSE=m}"

sync_repo() {   # sync_repo <url> <dir>: clone at $VERSION, or force an existing checkout onto it
    local url="$1" dir="$2"
    if [ ! -d "$dir/.git" ]; then
        rm -rf "$dir"
        git clone --recurse-submodules -b "$VERSION" "$url" "$dir"
    else
        git -C "$dir" fetch --tags --force origin \
            || warn "could not fetch $dir (offline?) - using the local copy"
        git -C "$dir" checkout -f "$VERSION"
        git -C "$dir" submodule update --init --recursive || true
    fi
    ok "$dir is at $(git -C "$dir" describe --tags --always)"
}

strip_werror() { find "$1" -type f \( -name "Makefile*" -o -name "*.mk" -o -name "*.rules" \) -exec sed -i 's/-Werror//g' {} + || true; }

echo "[*] 1. Morse Micro driver + morse_cli ($VERSION)"
sync_repo https://github.com/MorseMicro/morse_driver.git "$DRIVER_DIR"
sync_repo https://github.com/MorseMicro/morse_cli.git    "$CLI_DIR"

echo "[*] 2. morse_cli"
strip_werror "$CLI_DIR"
make -C "$CLI_DIR" clean
make CONFIG_MORSE_TRANS_NL80211=1 -j "$(nproc)" -C "$CLI_DIR"
install -m 755 "$CLI_DIR/morse_cli" /usr/local/bin/morse_cli

echo "[*] 3. DKMS definition"
# KCFLAGS uses single quotes inside the MAKE string: nested double quotes break the line and DKMS
# then silently ignores every flag.
cat > "$DRIVER_DIR/dkms.conf" <<DKMSEOF
PACKAGE_NAME="morse"
PACKAGE_VERSION="$VERSION"
BUILT_MODULE_NAME[0]="morse"
BUILT_MODULE_LOCATION[0]="./"
DEST_MODULE_LOCATION[0]="/updates/dkms"
BUILT_MODULE_NAME[1]="dot11ah"
BUILT_MODULE_LOCATION[1]="dot11ah/"
DEST_MODULE_LOCATION[1]="/updates/dkms"
MAKE="make KERNEL_SRC=/lib/modules/\${kernelver}/build $MORSE_BUILD_FLAGS CONFIG_MORSE_COUNTRY=$MORSE_COUNTRY KCFLAGS='-Wno-error -Wno-error=implicit-function-declaration'"
CLEAN="make clean"
AUTOINSTALL="yes"
DKMSEOF

echo "[*] 4. DKMS build + install"
dkms remove -m morse -v "$VERSION" --all 2>/dev/null || true
rm -rf "/usr/src/morse-$VERSION"
cp -r "$DRIVER_DIR" "/usr/src/morse-$VERSION"
dkms add -m morse -v "$VERSION"
dkms build -m morse -v "$VERSION"
dkms install -m morse -v "$VERSION"

echo "[*] 5. Firmware and board configuration files (from Morse Micro's morse-firmware repo)"
sync_repo https://github.com/MorseMicro/morse-firmware.git "$FIRMWARE_DIR"
mkdir -p /lib/firmware/morse
cp "$FIRMWARE_DIR"/firmware/*.bin /lib/firmware/morse/ 2>/dev/null || true
cp -P "$FIRMWARE_DIR"/bcf/morsemicro/* /lib/firmware/morse/ 2>/dev/null || true
# The board configuration file (BCF) carries the module's RF calibration and power limits. Use the
# BCF your module vendor specifies for its certification (see SAFETY-AND-REGULATORY.md).

echo "[*] 6. Morse Micro hostap ($VERSION)"
sync_repo https://github.com/MorseMicro/hostap.git "$HOSTAP_DIR"
strip_werror "$HOSTAP_DIR"
if [ ! -f "$BUILD_MARK" ]; then
    rm -f /usr/local/sbin/wpa_supplicant_s1g
    make -C "$HOSTAP_DIR/wpa_supplicant" clean 2>/dev/null || true
fi

build_hostap() {   # build_hostap <subdir> <binary> <extra config lines...>
    local sub="$1" bin="$2"; shift 2
    [ -f "/usr/local/sbin/$bin" ] && return 0
    cp "$HOSTAP_DIR/$sub/defconfig" "$HOSTAP_DIR/$sub/.config"
    sed -i 's/^#CONFIG_DRIVER_NL80211=y/CONFIG_DRIVER_NL80211=y/' "$HOSTAP_DIR/$sub/.config"
    printf '%s\n' "$@" "CFLAGS += -Wno-error" >> "$HOSTAP_DIR/$sub/.config"
    make -j "$(nproc)" -C "$HOSTAP_DIR/$sub"
    install -m 755 "$HOSTAP_DIR/$sub/$bin" "/usr/local/sbin/$bin"
}

echo "[*] 7. wpa_supplicant_s1g WITH mesh"
build_hostap wpa_supplicant wpa_supplicant_s1g CONFIG_SAE=y CONFIG_IEEE80211W=y CONFIG_IEEE80211AH=y CONFIG_MESH=y

# A 1.x supplicant still drives the mesh through morse_cli commands that 2.x no longer has.
if grep -aq "to set Mesh Config" /usr/local/sbin/wpa_supplicant_s1g; then
    echo "[!] /usr/local/sbin/wpa_supplicant_s1g is an OLD 1.x build - the mesh will not peer."
    echo "    Check: git -C $HOSTAP_DIR describe --tags   (must say $VERSION)"
    exit 1
fi
ok "wpa_supplicant_s1g built from $(git -C "$HOSTAP_DIR" describe --tags --always)"
touch "$BUILD_MARK"
mkdir -p "$HM_STATE" && echo "$HOSTAP_DIR" > "$HM_STATE/hostap_src"

echo "[+] Morse driver, firmware and S1G supplicant are built."
dkms status
