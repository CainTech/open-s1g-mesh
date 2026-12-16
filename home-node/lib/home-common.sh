# shellcheck shell=bash
# open-s1g-mesh home node - shared helpers. Sourced, never run directly.
# SPDX-License-Identifier: GPL-2.0-or-later

HN_ROOT="${HN_ROOT:-/opt/s1g-home-node}"
HN_ETC="${HN_ETC:-/etc/s1g-home-node}"
HN_CONF="${HN_CONF:-$HN_ETC/home-node.conf}"
HN_VENV="${HN_VENV:-$HN_ROOT/venv}"

ok()   { echo "  [OK]   $*"; }
warn() { echo "  [WARN] $*"; }
die()  { echo "[!] $*" >&2; exit 1; }
need_root() { [ "${EUID:-$(id -u)}" -eq 0 ] || die "Please run as root (sudo)."; }
yes_() { [ "${1:-no}" = "yes" ]; }

hn_load_config() {
    [ -f "$HN_CONF" ] || die "No config at $HN_CONF. Run home-node/install.sh first."
    # shellcheck disable=SC1090
    . "$HN_CONF"
    OTS_DIR="$DATA_DIR/opentakserver"
    FIRST_ADDRESS="${SERVER_ADDRESSES%% *}"
}

# Make a random secret once and keep it (root 600). Prints nothing.
hn_secret() {   # <name> [bytes]
    local f="$HN_ETC/$1.secret"
    if [ ! -s "$f" ]; then
        umask 077
        python3 -c "import secrets,sys;print(secrets.token_urlsafe(int(sys.argv[1])))" "${2:-24}" > "$f"
    fi
    chmod 600 "$f"
}
hn_secret_path() { echo "$HN_ETC/$1.secret"; }

hn_validate() {
    local errs=0
    e() { echo "  [CONFIG] $*" >&2; errs=$((errs + 1)); }
    case "$DATA_DIR" in /*) ;; *) e "DATA_DIR must be an absolute path." ;; esac
    if yes_ "$ENABLE_TAK"; then
        [ -n "$SERVER_ADDRESSES" ] || e "SERVER_ADDRESSES is empty: list the addresses phones use to reach this node."
    fi
    if yes_ "$ENABLE_MESHTASTIC"; then
        yes_ "$ENABLE_TAK" || e "ENABLE_MESHTASTIC needs ENABLE_TAK=yes."
        [[ "$MESHTASTIC_GATEWAY_IP" =~ ^[0-9]{1,3}(\.[0-9]{1,3}){3}$ ]] || e "MESHTASTIC_GATEWAY_IP must be an IPv4 address."
        [ -n "$MESH_PUBLIC_CHANNEL" ] || e "MESH_PUBLIC_CHANNEL is empty."
        [[ "${MESH_PRIVATE_CHANNEL:-}" =~ ^[A-Za-z0-9_-]*$ ]] || e "MESH_PRIVATE_CHANNEL: letters, digits, _ and - only."
        [ "${#MESH_PRIVATE_CHANNEL}" -le 11 ] || e "MESH_PRIVATE_CHANNEL must be 11 characters or fewer (Meshtastic limit)."
    fi
    if yes_ "$ENABLE_MEDIAMTX"; then
        yes_ "$ENABLE_TAK" || e "ENABLE_MEDIAMTX needs ENABLE_TAK=yes (logins come from the TAK server)."
        [[ "$MEDIAMTX_VERSION" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]] || e "MEDIAMTX_VERSION must look like v1.22.1."
    fi
    if yes_ "$ENABLE_RADAR"; then
        [[ "$RADAR_BBOX" =~ ^-?[0-9.]+,-?[0-9.]+,-?[0-9.]+,-?[0-9.]+$ ]] || e "RADAR_BBOX must be west,south,east,north."
        [ -n "$FIRST_ADDRESS" ] || e "RADAR needs SERVER_ADDRESSES (phones fetch the radar from the first address)."
    fi
    if yes_ "$ENABLE_FIREWALL"; then
        [ -n "$LAN_IFACE" ] || e "LAN_IFACE is empty."
    fi
    unset -f e
    [ "$errs" -eq 0 ] || die "$errs problem(s) in $HN_CONF - nothing was changed."
}

hn_compose() {
    if docker compose version >/dev/null 2>&1; then docker compose "$@"
    elif command -v docker-compose >/dev/null; then docker-compose "$@"
    else die "Docker Compose not found."; fi
}

# Wait for the OTS API (up to ~5 min).
hn_wait_ots() {
    local i
    for i in $(seq 1 60); do
        curl -fs http://127.0.0.1:8081/api/health >/dev/null 2>&1 && return 0
        sleep 5
    done
    return 1
}

# Run Python inside the OpenTAKServer app context. Script on stdin.
hn_ots_python() {
    docker exec -i opentakserver /app/venv/bin/python3 -
}

# Set one key in OpenTAKServer's config.yml (created on its first start). Value is written as-is.
hn_ots_setting() {   # <KEY> <value>
    local f="$OTS_DIR/ots_data/config.yml"
    [ -f "$f" ] || die "$f not found: start OpenTAKServer once first (20-tak.sh)."
    if grep -q "^$1:" "$f"; then
        sed -i "s|^$1:.*|$1: $2|" "$f"
    else
        echo "$1: $2" >> "$f"
    fi
}
