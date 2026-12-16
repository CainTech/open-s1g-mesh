#!/usr/bin/env bash
# One-screen health check of the home node. Read-only.
# SPDX-License-Identifier: GPL-2.0-or-later
HN_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
. "$HN_ROOT/lib/home-common.sh"
hn_load_config
echo "== home node $(cat "$HN_ROOT/VERSION" 2>/dev/null) on $(hostname) =="
chk() { if eval "$2" >/dev/null 2>&1; then ok "$1"; else warn "$1: not OK"; fi; }
yes_ "$ENABLE_TIME" && chk "time synced" "chronyc tracking | grep -q 'Leap status *: Normal'"
if yes_ "$ENABLE_TAK"; then
    chk "TAK server API" "curl -fs http://127.0.0.1:8081/api/health"
    chk "TAK web (8080)" "curl -fs http://127.0.0.1:8080/health"
    for c in ots-db rabbitmq opentakserver ots_cot_parser ots_eud_handler ots_eud_handler_ssl nginx-proxy; do
        chk "container $c" "[ \"\$(docker inspect -f '{{.State.Running}}' $c)\" = true ]"
    done
fi
yes_ "$ENABLE_MEDIAMTX"   && chk "video (mediamtx)" "systemctl is-active mediamtx"
yes_ "$ENABLE_MESHTASTIC" && chk "Meshtastic gateway" "systemctl is-active tak-meshtastic"
yes_ "$ENABLE_RADAR"      && chk "radar served" "curl -fs -o /dev/null http://127.0.0.1:$RADAR_PORT/radar.kmz"
yes_ "$ENABLE_FIREWALL"   && chk "firewall table" "nft list table inet s1g_home_node"
exit 0
