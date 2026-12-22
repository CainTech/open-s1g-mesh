#!/usr/bin/env bash
# open-s1g-mesh home node - install the add-on to /opt/s1g-home-node and the config to /etc/s1g-home-node.
#   sudo ./home-node/install.sh
# The first run copies the example config and STOPS so you can edit it.
# SPDX-License-Identifier: GPL-2.0-or-later
set -e
[ "${EUID:-$(id -u)}" -eq 0 ] || { echo "[!] Please run as root (sudo)."; exit 1; }
SRC="$(cd "$(dirname "$0")" && pwd)"
DEST=/opt/s1g-home-node
ETC=/etc/s1g-home-node

mkdir -p "$DEST" "$ETC"
for d in lib scripts tools systemd compose; do
    rm -rf "${DEST:?}/$d"
    cp -r "$SRC/$d" "$DEST/$d"
done
cp "$SRC/README.md" "$SRC/../VERSION" "$DEST/"
chmod 755 "$DEST"/scripts/*.sh "$DEST"/tools/*
chmod 644 "$DEST"/lib/*.sh
chmod 700 "$ETC"
echo "  [OK]   installed home node $(cat "$DEST/VERSION") to $DEST"

if [ ! -f "$ETC/home-node.conf" ]; then
    install -m 600 "$SRC/config/home-node.conf.example" "$ETC/home-node.conf"
    echo
    echo "  [!!]   $ETC/home-node.conf created from the example."
    echo "         1. Edit it:  sudo nano $ETC/home-node.conf"
    echo "         2. Then:     sudo $DEST/scripts/setup-all.sh"
    exit 0
fi
chmod 600 "$ETC/home-node.conf"
echo "  [OK]   keeping existing $ETC/home-node.conf"
