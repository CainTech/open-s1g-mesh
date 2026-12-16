#!/usr/bin/env bash
# Set up every enabled part, in order. Safe to run again: each step keeps what is already there.
# SPDX-License-Identifier: GPL-2.0-or-later
set -e
HN_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
. "$HN_ROOT/lib/home-common.sh"
need_root; hn_load_config; hn_validate
echo "== open-s1g-mesh home node $(cat "$HN_ROOT/VERSION" 2>/dev/null) =="
yes_ "$ENABLE_TIME"       && "$HN_ROOT/scripts/10-time.sh"
yes_ "$ENABLE_TAK"        && "$HN_ROOT/scripts/20-tak.sh"
yes_ "$ENABLE_MEDIAMTX"   && "$HN_ROOT/scripts/30-mediamtx.sh"
yes_ "$ENABLE_MESHTASTIC" && "$HN_ROOT/scripts/40-meshtastic.sh"
yes_ "$ENABLE_RADAR"      && "$HN_ROOT/scripts/50-radar.sh"
{ yes_ "$ENABLE_MAPS" || yes_ "$ENABLE_RADAR"; } && yes_ "$ENABLE_TAK" && "$HN_ROOT/scripts/60-map-packs.sh"
yes_ "$ENABLE_FIREWALL"   && "$HN_ROOT/scripts/70-firewall.sh"
echo
"$HN_ROOT/scripts/home-status.sh" || true
