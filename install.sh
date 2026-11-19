#!/usr/bin/env bash
# open-s1g-mesh - install the scripts to /opt/s1g-mesh and the config to /etc/s1g-mesh.
#   sudo ./install.sh
# The first run copies the example config and STOPS: nothing radio-related happens until you have
# set the region, channel and mesh password in /etc/s1g-mesh/mesh.conf.
# SPDX-License-Identifier: GPL-2.0-or-later
set -e
[ "${EUID:-$(id -u)}" -eq 0 ] || { echo "[!] Please run as root (sudo)."; exit 1; }
SRC_DIR="$(cd "$(dirname "$0")" && pwd)"
DEST=/opt/s1g-mesh
ETC=/etc/s1g-mesh

mkdir -p "$DEST" "$ETC"
for d in lib scripts systemd; do
    rm -rf "${DEST:?}/$d"
    cp -r "$SRC_DIR/$d" "$DEST/$d"
done
cp "$SRC_DIR/LICENSE" "$SRC_DIR/README.md" "$SRC_DIR/SAFETY-AND-REGULATORY.md" "$DEST/"
chmod 755 "$DEST"/scripts/*.sh
chmod 644 "$DEST"/lib/*.sh
chmod 700 "$ETC"
echo "  [OK]   installed to $DEST"

if [ ! -f "$ETC/mesh.conf" ]; then
    install -m 600 "$SRC_DIR/config/mesh.conf.example" "$ETC/mesh.conf"
    echo
    echo "  [!!]   $ETC/mesh.conf created from the example. It is NOT usable yet."
    echo "         1. Read $DEST/SAFETY-AND-REGULATORY.md"
    echo "         2. Set COUNTRY, CHANNEL, CHWIDTH_MHZ, MESH_ID, MESH_PASSWORD and"
    echo "            REGULATORY_CONFIRMED in $ETC/mesh.conf"
    echo "         3. Check it:   sudo $DEST/scripts/check-config.sh"
    echo "         4. Then:       sudo $DEST/scripts/bootstrap.sh   (packages + Morse build), reboot"
    echo "         5. Then:       sudo $DEST/scripts/setup-node.sh, reboot"
    exit 0
fi
chmod 600 "$ETC/mesh.conf"
echo "  [OK]   keeping existing $ETC/mesh.conf"
"$DEST/scripts/check-config.sh" || exit 1
