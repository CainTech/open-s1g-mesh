#!/usr/bin/env bash
# open-s1g-mesh - after bootstrap and a reboot: check the config, write the driver's country
# option, and start the mesh at boot.
#   sudo /opt/s1g-mesh/scripts/setup-node.sh
# SPDX-License-Identifier: GPL-2.0-or-later
set -e
HM_ROOT="${HM_ROOT:-/opt/s1g-mesh}"
# shellcheck source=../lib/common.sh
. "$HM_ROOT/lib/common.sh"
need_root
hm_load_config
hm_validate

chmod 600 "$HM_CONF"
echo "options morse country=$MORSE_COUNTRY" > /etc/modprobe.d/s1g-mesh-morse.conf
ok "driver country $MORSE_COUNTRY (takes effect when the morse module next loads)"

# NetworkManager must leave the S1G radio and bat0 alone (mesh-up.sh owns them). The radio exists
# now (after bootstrap and a reboot), so list it by its real name.
hm_map_interfaces
if systemctl is-active --quiet NetworkManager; then
    [ -n "$IF_S1G" ] || die "No S1G interface found. Check: lsmod | grep morse ; dmesg | grep -i morse"
    mkdir -p /etc/NetworkManager/conf.d
    {
        echo "# open-s1g-mesh: mesh-up.sh owns these interfaces."
        echo "[keyfile]"
        echo "unmanaged-devices=interface-name:$IF_S1G;interface-name:bat0"
    } > /etc/NetworkManager/conf.d/10-s1g-mesh-unmanaged.conf
    systemctl reload NetworkManager || systemctl restart NetworkManager || true
    ok "NetworkManager leaves $IF_S1G and bat0 alone"
fi

install -m 644 "$HM_ROOT/systemd/s1g-mesh.service" /etc/systemd/system/
systemctl daemon-reload
systemctl enable s1g-mesh.service
ok "s1g-mesh.service enabled"

echo "=========================================================="
echo "[+] Done. Reboot (or: sudo systemctl restart s1g-mesh), then:"
echo "    sudo $HM_ROOT/scripts/mesh-status.sh"
echo "=========================================================="
