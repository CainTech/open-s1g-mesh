#!/usr/bin/env bash
# open-s1g-mesh - prepare a fresh Ubuntu / Raspberry Pi OS machine: packages, kernel modules,
# Pi boot options, then build the Morse stack. Reboot afterwards.
# SPDX-License-Identifier: GPL-2.0-or-later
set -e
HM_ROOT="${HM_ROOT:-/opt/s1g-mesh}"
# shellcheck source=../lib/common.sh
. "$HM_ROOT/lib/common.sh"
need_root
hm_load_config
hm_validate            # refuse before installing anything if the region is not set

echo "[*] 1. Packages"
apt-get update
apt-get install -y git dkms build-essential "linux-headers-$(uname -r)" iw batctl rfkill \
    pkg-config libnl-3-dev libnl-genl-3-dev libnl-route-3-dev libusb-1.0-0-dev libudev-dev libssl-dev
# Some Ubuntu kernels ship batman-adv only in linux-modules-extra.
if ! modinfo batman-adv >/dev/null 2>&1; then
    apt-get install -y "linux-modules-extra-$(uname -r)" || true
    modinfo batman-adv >/dev/null 2>&1 || die "batman-adv kernel module not found for $(uname -r)"
fi
ok "batman-adv module available"

echo "[*] 2. Raspberry Pi boot options (skipped on other hardware)"
if [ -f /proc/device-tree/model ] && grep -q "Raspberry Pi" /proc/device-tree/model; then
    BOOT_CONF=/boot/firmware/config.txt
    [ -f "$BOOT_CONF" ] || BOOT_CONF=/boot/config.txt
    if [ -f "$BOOT_CONF" ]; then
        # PCIe for an M.2 carrier HAT, and full USB current for the radio.
        for param in "dtparam=pciex1" "dtparam=pciex1_gen=2" "usb_max_current_enable=1"; do
            grep -q "^$param" "$BOOT_CONF" || echo "$param" >> "$BOOT_CONF"
        done
        ok "Pi PCIe and USB current enabled in $BOOT_CONF"
    fi
else
    ok "not a Raspberry Pi - no boot changes"
fi

echo "[*] 3. RF-kill"
rfkill unblock wifi || true

echo "[*] 4. Kernel modules"
echo "options morse country=$MORSE_COUNTRY" > /etc/modprobe.d/s1g-mesh-morse.conf
printf 'morse\ndot11ah\nbatman-adv\n' > /etc/modules-load.d/s1g-mesh.conf
ok "morse country=$MORSE_COUNTRY"

echo "[*] 5. Morse driver + S1G supplicant"
bash "$HM_ROOT/scripts/build-morse.sh"

echo "=========================================================="
echo "[+] Bootstrap complete. Reboot, then: sudo $HM_ROOT/scripts/setup-node.sh"
echo "=========================================================="
