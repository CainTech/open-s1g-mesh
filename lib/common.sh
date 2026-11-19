# shellcheck shell=bash
# open-s1g-mesh - shared helpers. Sourced by every script, never run directly.
# SPDX-License-Identifier: GPL-2.0-or-later

HM_ROOT="${HM_ROOT:-/opt/s1g-mesh}"
HM_CONF="${HM_CONF:-/etc/s1g-mesh/mesh.conf}"
HM_RUN="${HM_RUN:-/run/s1g-mesh}"
HM_STATE="${HM_STATE:-/var/lib/s1g-mesh}"

ok()   { echo "  [OK]   $*"; }
warn() { echo "  [WARN] $*"; }
die()  { echo "[!] $*" >&2; exit 1; }
run()  { if "$@"; then ok "$*"; else warn "failed: $*"; fi; }

need_root() { [ "${EUID:-$(id -u)}" -eq 0 ] || die "Please run as root (sudo)."; }

# Load the config file. Does not validate; call hm_validate for that.
hm_load_config() {
    [ -f "$HM_CONF" ] || die "No config at $HM_CONF. Copy config/mesh.conf.example there and edit it."
    # shellcheck disable=SC1090
    . "$HM_CONF"
    MORSE_COUNTRY="${MORSE_COUNTRY:-$COUNTRY}"
}

hm_is_int() { [[ "$1" =~ ^[0-9]+$ ]]; }

# Weak or sample passwords that must never reach a deployment.
hm_weak_password() {
    local p="${1,,}"
    case "$p" in
        ""|change_me*|changeme*|password*|12345678*|example*|test*|mesh_password*) return 0 ;;
    esac
    return 1
}

# Valid US S1G channels (FCC Part 15, 902-928 MHz) for a given bandwidth.
hm_us_channel_ok() {   # <channel> <width MHz>
    local ch="$1" w="$2"
    case "$w" in
        1) [ "$ch" -ge 1 ] && [ "$ch" -le 51 ] && [ $((ch % 2)) -eq 1 ] ;;
        2) [ "$ch" -ge 2 ] && [ "$ch" -le 50 ] && [ $((ch % 4)) -eq 2 ] ;;
        4) [ "$ch" -ge 8 ] && [ "$ch" -le 48 ] && [ $((ch % 8)) -eq 0 ] ;;
        8) [ "$ch" -ge 12 ] && [ "$ch" -le 44 ] && [ $(((ch - 12) % 16)) -eq 0 ] ;;
        *) return 1 ;;
    esac
}

# Validate everything the radio depends on. Exits on the first problem; never guesses a region.
hm_validate() {
    local errs=0
    e() { echo "  [CONFIG] $*" >&2; errs=$((errs + 1)); }

    # --- region: REQUIRED, no default ---
    if [[ ! "${COUNTRY:-}" =~ ^[A-Z]{2}$ ]]; then
        e "COUNTRY is not set. Set the ISO country code where you operate (e.g. COUNTRY=\"US\")."
        e "There is no default region on purpose: see SAFETY-AND-REGULATORY.md."
    fi
    [[ "${MORSE_COUNTRY:-}" =~ ^[A-Z]{2}$ ]] || e "MORSE_COUNTRY must be a two-letter code (or empty to use COUNTRY)."
    [ "${REGULATORY_CONFIRMED:-no}" = "yes" ] || \
        e "REGULATORY_CONFIRMED is not \"yes\". Check SAFETY-AND-REGULATORY.md, then set it."

    # --- mesh channel ---
    hm_is_int "${CHANNEL:-}" || e "CHANNEL is not set (no default on purpose)."
    case "${CHWIDTH_MHZ:-}" in 1|2|4|8) ;; *) e "CHWIDTH_MHZ must be 1, 2, 4 or 8 (no default on purpose)." ;; esac
    if [ "${COUNTRY:-}" = "US" ] && hm_is_int "${CHANNEL:-}" && [ -n "${CHWIDTH_MHZ:-}" ]; then
        if ! hm_us_channel_ok "$CHANNEL" "$CHWIDTH_MHZ"; then
            e "CHANNEL $CHANNEL is not a US S1G channel for ${CHWIDTH_MHZ} MHz."
        fi
        local want_oc
        case "$CHWIDTH_MHZ" in 1) want_oc=68 ;; 2) want_oc=69 ;; 4) want_oc=70 ;; 8) want_oc=71 ;; esac
        if [ -z "${OP_CLASS:-}" ]; then
            OP_CLASS="$want_oc"
        elif [ "$OP_CLASS" != "${want_oc:-}" ]; then
            e "OP_CLASS $OP_CLASS does not match ${CHWIDTH_MHZ} MHz in the US (expected $want_oc)."
        fi
    elif [ -n "${COUNTRY:-}" ]; then
        # Outside the US this project ships no channel table. The operator must supply it.
        hm_is_int "${OP_CLASS:-}" || e "OP_CLASS must be set explicitly for COUNTRY=$COUNTRY (no channel table outside US)."
    fi
    if [ -z "${S1G_PRIM_CHWIDTH:-}" ]; then
        if [ "${CHWIDTH_MHZ:-}" = "1" ]; then S1G_PRIM_CHWIDTH=0; else S1G_PRIM_CHWIDTH=1; fi
    fi
    [ "${CHWIDTH_MHZ:-}" = "1" ] && [ "$S1G_PRIM_CHWIDTH" != "0" ] && e "S1G_PRIM_CHWIDTH must be 0 for 1 MHz operation."

    # --- mesh identity and password ---
    [ -n "${MESH_ID:-}" ] || e "MESH_ID is not set."
    [ "${#MESH_ID}" -le 32 ] || e "MESH_ID is longer than 32 bytes."
    if hm_weak_password "${MESH_PASSWORD:-}" || [ "${#MESH_PASSWORD}" -lt 12 ]; then
        e "MESH_PASSWORD is empty, too short (<12) or a sample value. Set a strong one."
    fi
    [[ "${MESH_PASSWORD:-}" == *[\"\\]* ]] && e "MESH_PASSWORD must not contain double quotes or backslashes."

    # --- routing and the optional bat0 address ---
    case "${BATMAN_ALGO:-BATMAN_IV}" in BATMAN_IV|BATMAN_V) ;; *) e "BATMAN_ALGO must be BATMAN_IV or BATMAN_V." ;; esac
    if [ -n "${BAT0_ADDRESS:-}" ] && [[ ! "$BAT0_ADDRESS" =~ ^[0-9]{1,3}(\.[0-9]{1,3}){3}/[0-9]{1,2}$ ]]; then
        e "BAT0_ADDRESS must look like 10.250.0.11/24 (or be empty)."
    fi

    unset -f e
    if [ "$errs" -gt 0 ]; then
        die "$errs problem(s) in $HM_CONF - nothing was started."
    fi
}

# Find the S1G interface unless IF_S1G is set in the config.
hm_map_interfaces() {
    local dev mac
    if [ -n "${IF_S1G:-}" ]; then return 0; fi
    for dev in /sys/class/net/*; do
        [ -d "$dev/wireless" ] || [ -e "$dev/phy80211" ] || continue
        mac=$(cat "$dev/address" 2>/dev/null || true)
        if [[ "$mac" =~ ^(0c:bf:74|32:5b:81) ]]; then   # Morse Micro MAC prefixes
            IF_S1G=$(basename "$dev")
            return 0
        fi
    done
}
