#!/usr/bin/env bash
# chrony with TIME_SERVERS.
# SPDX-License-Identifier: GPL-2.0-or-later
set -e
HN_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
. "$HN_ROOT/lib/home-common.sh"
need_root; hn_load_config
command -v chronyd >/dev/null || apt-get install -y chrony
mkdir -p /etc/chrony/conf.d
{
    echo "# open-s1g-mesh home node"
    for s in $TIME_SERVERS; do
        case "$s" in *pool*) echo "pool $s iburst" ;; *) echo "server $s iburst" ;; esac
    done
} > /etc/chrony/conf.d/s1g-home-node.conf
systemctl restart chrony 2>/dev/null || systemctl restart chronyd
ok "chrony: $TIME_SERVERS"
