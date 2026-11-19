#!/usr/bin/env bash
# open-s1g-mesh - stop what mesh-up.sh started (used by 'systemctl stop s1g-mesh').
# SPDX-License-Identifier: GPL-2.0-or-later
HM_ROOT="${HM_ROOT:-/opt/s1g-mesh}"
# shellcheck source=../lib/common.sh
. "$HM_ROOT/lib/common.sh"
need_root
pkill -f "wpa_supplicant_s1g " 2>/dev/null
ip link set dev bat0 down 2>/dev/null
ip link delete bat0 2>/dev/null
ok "mesh stopped"
exit 0
