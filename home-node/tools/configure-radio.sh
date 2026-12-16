#!/usr/bin/env bash
# One-time setup of the Meshtastic radio on USB for the gateway:
#   region, MQTT client proxy over USB (no Wi-Fi needed), Wi-Fi and Bluetooth off,
#   public channel 0 and the optional private channel 1, uplink + downlink on both.
# Stops the gateway while it works (only one program can hold the USB port).
# The radio reboots after some settings: this script waits and reads back.
# SPDX-License-Identifier: GPL-2.0-or-later
set -e
HN_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
. "$HN_ROOT/lib/home-common.sh"
need_root; hn_load_config
[ -n "$MESH_LORA_REGION" ] || die "Set MESH_LORA_REGION in $HN_CONF (e.g. US). No default on purpose."
M="$HN_VENV/bin/meshtastic"
[ -x "$M" ] || die "Run scripts/40-meshtastic.sh first."
mt() { "$M" --port "$MESHTASTIC_SERIAL" --timeout 60 "$@" >/dev/null; sleep 20; }

systemctl stop tak-meshtastic 2>/dev/null || true
trap 'systemctl start tak-meshtastic 2>/dev/null || true' EXIT
echo "  ...configuring the radio (several minutes; it reboots in between)"
mt --set lora.region "$MESH_LORA_REGION"
mt --set mqtt.enabled true --set mqtt.proxy_to_client_enabled true --set mqtt.root opentakserver \
   --set mqtt.encryption_enabled true
mt --set network.wifi_enabled false --set bluetooth.enabled false
mt --ch-index 0 --ch-set uplink_enabled true --ch-set downlink_enabled true
if [ -n "$MESH_PRIVATE_CHANNEL" ]; then
    KEY="$(cat "$HN_ETC/private-channel.key")"
    "$M" --port "$MESHTASTIC_SERIAL" --timeout 60 --info 2>/dev/null | grep -q "\"name\": \"$MESH_PRIVATE_CHANNEL\"" \
        || mt --ch-add "$MESH_PRIVATE_CHANNEL"
    mt --ch-index 1 --ch-set psk "base64:$KEY"
    unset KEY
    # setting the key can clear the name on some firmware: set it again
    mt --ch-index 1 --ch-set name "$MESH_PRIVATE_CHANNEL" --ch-set uplink_enabled true --ch-set downlink_enabled true
fi
ok "radio configured. Check: $M --port $MESHTASTIC_SERIAL --info | grep -v psk"
