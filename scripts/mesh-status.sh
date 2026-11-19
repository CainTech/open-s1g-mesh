#!/usr/bin/env bash
# open-s1g-mesh - health check. Run on any node.
# SPDX-License-Identifier: GPL-2.0-or-later
HM_ROOT="${HM_ROOT:-/opt/s1g-mesh}"
# shellcheck source=../lib/common.sh
. "$HM_ROOT/lib/common.sh"
[ -r "$HM_CONF" ] && hm_load_config
hm_map_interfaces
echo "== S1G iface: ${IF_S1G:-<not found>}   country: ${MORSE_COUNTRY:-?}   mesh: ${MESH_ID:-?}   routing: ${BATMAN_ALGO:-BATMAN_IV}"
echo; echo "== S1G stack (driver, morse_cli and supplicant must be the same mm8108 release)"
echo "  driver:     $(modinfo -F version morse 2>/dev/null || echo '<morse module not found>')"
echo "  morse_cli:  $(morse_cli -i "$IF_S1G" version 2>&1 | head -n 3 | tr '\n' ' ')"
if grep -aq "to set Mesh Config" /usr/local/sbin/wpa_supplicant_s1g 2>/dev/null; then
    echo "  supplicant: OLD 1.x build  <-- the mesh cannot peer. Run build-morse.sh and reboot."
else
    src=$(cat "$HM_STATE/hostap_src" 2>/dev/null)
    echo "  supplicant: $(git -C "${src:-/nonexistent}" describe --tags --always 2>/dev/null || echo 'built (source tag unknown)')"
fi
echo; echo "== Radio mode (want: type mesh point)"; iw dev "$IF_S1G" info 2>/dev/null | grep -E "type|channel|txpower"
echo; echo "== 802.11s peers (radio links)"; iw dev "$IF_S1G" station dump 2>/dev/null | grep -E "^Station|signal:|mesh plink|tx bitrate" || echo "  none"
echo; echo "== BATMAN-adv neighbours"; batctl n 2>/dev/null || echo "  batctl not available"
echo; echo "== BATMAN-adv originators (every node reachable through the mesh)"; batctl o 2>/dev/null | head -20
echo; echo "== bat0"; ip -br addr show bat0 2>/dev/null; ip -br link show bat0 2>/dev/null
echo; echo "== Last wpa_supplicant_s1g log lines"; tail -n 15 /var/log/wpa_supplicant_s1g.log 2>/dev/null
