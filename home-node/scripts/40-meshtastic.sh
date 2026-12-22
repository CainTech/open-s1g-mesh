#!/usr/bin/env bash
# TAK <-> Meshtastic gateway: Meshtastic nodes show in ATAK, ATAK chat reaches the mesh.
# Needs the TAK server (20-tak.sh) and a Meshtastic radio on USB. Configure the radio once with
# tools/configure-radio.sh (it stops the gateway while it works).
# SPDX-License-Identifier: GPL-2.0-or-later
set -e
HN_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
. "$HN_ROOT/lib/home-common.sh"
need_root; hn_load_config; hn_validate

# --- Python environment ---
apt-get install -y python3-venv python3-dev build-essential libxml2-dev libxslt1-dev >/dev/null   # lxml (needed by the gateway) has no wheel for every Python/arch
[ -x "$HN_VENV/bin/python3" ] || python3 -m venv "$HN_VENV"
"$HN_VENV/bin/pip" install -q --upgrade pip
"$HN_VENV/bin/pip" install -q tak-meshtastic-gateway meshtastic paho-mqtt pika cryptography pypubsub
ok "gateway Python packages installed in $HN_VENV"

# --- secrets and ids (never printed) ---
hn_secret mqtt-meshtastic 24
umask 077
if [ -n "$MESH_PRIVATE_CHANNEL" ] && [ ! -s "$HN_ETC/private-channel.key" ]; then
    python3 -c "import base64,os;print(base64.b64encode(os.urandom(32)).decode())" > "$HN_ETC/private-channel.key"
    ok "new AES-256 key for private channel '$MESH_PRIVATE_CHANNEL' in $HN_ETC/private-channel.key"
fi
[ -s "$HN_ETC/gateway-id" ] || python3 -c "import os;print('!'+os.urandom(4).hex())" > "$HN_ETC/gateway-id"
cat > "$HN_ETC/gateway.env" <<ENV
HN_ETC=$HN_ETC
MESH_PUBLIC_CHANNEL=$MESH_PUBLIC_CHANNEL
MESH_PRIVATE_CHANNEL=$MESH_PRIVATE_CHANNEL
MESH_PUBLIC_PREFIX=$MESH_PUBLIC_PREFIX
MESH_POSITION_EVERY_S=$MESH_POSITION_EVERY_S
MESH_MAX_PER_MIN=$MESH_MAX_PER_MIN
MESH_MAP_NODES=${MESH_MAP_NODES:-yes}
GATEWAY_ID=$(cat "$HN_ETC/gateway-id")
ENV
umask 022

# --- broker user "meshtastic" (topic exchange + its own MQTT queues only) ---
if docker exec rabbitmq rabbitmqctl -q list_users | grep -q '^meshtastic\b'; then
    docker exec -i rabbitmq sh -c 'read -r p; rabbitmqctl -q change_password meshtastic "$p"' \
        < "$(hn_secret_path mqtt-meshtastic)" >/dev/null
else
    docker exec -i rabbitmq sh -c 'read -r p; rabbitmqctl -q add_user meshtastic "$p"' \
        < "$(hn_secret_path mqtt-meshtastic)" >/dev/null
fi
P='^(mqtt-subscription-.*|amq\.topic)$'
docker exec rabbitmq rabbitmqctl -q set_permissions -p / meshtastic "$P" "$P" "$P" >/dev/null
ok "broker user meshtastic ready"

# --- OpenTAKServer: Meshtastic on, channels it may decrypt ---
hn_ots_setting OTS_ENABLE_MESHTASTIC true
docker restart opentakserver >/dev/null
hn_wait_ots || die "OpenTAKServer did not come back."
if [ -n "$MESH_PRIVATE_CHANNEL" ]; then
    docker exec -i opentakserver sh -c 'umask 077; cat > /tmp/privkey' < "$HN_ETC/private-channel.key"
fi
docker exec -i -e PUB="$MESH_PUBLIC_CHANNEL" -e PRIV="$MESH_PRIVATE_CHANNEL" opentakserver \
    /app/venv/bin/python3 - <<'PY'
import base64, os
from opentakserver.app import create_app
app = create_app(cli=True)
from opentakserver.extensions import db
from opentakserver.models.Meshtastic import MeshtasticChannel
from opentakserver.blueprints.ots_api.meshtastic_api import save_channel
from meshtastic.protobuf import apponly_pb2
want = [(os.environ["PUB"], b"\x01")]
if os.environ.get("PRIV"):
    want.append((os.environ["PRIV"], base64.b64decode(open("/tmp/privkey").read().strip())))
with app.app_context():
    # OpenTAKServer 1.8.x defaults this to a list but uses it as a dict (name -> key) once running.
    if not isinstance(app.config.get("OTS_MESHTASTIC_DOWNLINK_CHANNELS"), dict):
        app.config["OTS_MESHTASTIC_DOWNLINK_CHANNELS"] = {}
    for name, psk in want:
        if db.session.query(MeshtasticChannel).filter_by(name=name).first():
            print(f"  [OK]   OTS already has channel {name}"); continue
        cs = apponly_pb2.ChannelSet()
        s = cs.settings.add(); s.name = name; s.psk = psk
        s.uplink_enabled = True; s.downlink_enabled = True; s.module_settings.position_precision = 32
        cs.lora_config.use_preset = True; cs.lora_config.hop_limit = 3; cs.lora_config.tx_enabled = True
        save_channel(cs)
        print(f"  [OK]   OTS channel {name} added")
PY
docker exec opentakserver rm -f /tmp/privkey
docker restart opentakserver >/dev/null; hn_wait_ots || warn "OpenTAKServer slow to restart"

# --- the gateway service ---
sed -e "s|@SERIAL@|$MESHTASTIC_SERIAL|" -e "s|@IP@|$MESHTASTIC_GATEWAY_IP|" -e "s|@ROOT@|$HN_ROOT|g" \
    "$HN_ROOT/systemd/tak-meshtastic.service" > /etc/systemd/system/tak-meshtastic.service
systemctl daemon-reload
systemctl enable tak-meshtastic >/dev/null 2>&1
systemctl restart tak-meshtastic
ok "tak-meshtastic gateway started (journalctl -u tak-meshtastic)"
echo "         If the radio is new: sudo $HN_ROOT/tools/configure-radio.sh"
