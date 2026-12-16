#!/usr/bin/env bash
# OpenTAKServer in Docker (host networking). Data in $DATA_DIR/opentakserver.
# Ports: 8080 web, 8443 web/Marti TLS, 8446 certificate enrollment, 8089 CoT TLS, 8087 plain CoT, 1883 MQTT.
# SPDX-License-Identifier: GPL-2.0-or-later
set -e
HN_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
. "$HN_ROOT/lib/home-common.sh"
need_root; hn_load_config; hn_validate

# --- Docker ---
if ! command -v docker >/dev/null; then
    apt-get update
    apt-get install -y docker.io
fi
if ! docker compose version >/dev/null 2>&1 && ! command -v docker-compose >/dev/null; then
    apt-get install -y docker-compose-v2 2>/dev/null || apt-get install -y docker-compose
fi
apt-get install -y git curl python3 >/dev/null
systemctl enable --now docker
ok "Docker ready"

# --- OpenTAKServer-Docker checkout (nginx image + RabbitMQ config) ---
SRC="$OTS_DIR/OpenTAKServer-Docker"
mkdir -p "$OTS_DIR"/{ots_data,map_tiles,postgresql,rabbitmq}
if [ ! -d "$SRC/.git" ]; then
    git clone -q "$OTS_DOCKER_REPO" "$SRC"
fi
git -C "$SRC" fetch -q origin
git -C "$SRC" checkout -q "$OTS_DOCKER_REF" 2>/dev/null || git -C "$SRC" checkout -q "origin/$OTS_DOCKER_REF"
ok "OpenTAKServer-Docker at $(git -C "$SRC" rev-parse --short HEAD)"
# Host networking: RabbitMQ asks OTS on localhost; nginx health check on 8080.
sed -i 's/opentakserver:8081/127.0.0.1:8081/g' "$SRC/ots/configs/rabbitmq/99-opentakserver.conf"
sed -i 's|http://localhost/health|http://127.0.0.1:8080/health|g' "$SRC/ots/configs/nginx/Dockerfile"
chown -R 1024:1024 "$OTS_DIR/ots_data" "$OTS_DIR/map_tiles"

# --- secrets and environment (never printed) ---
hn_secret db-password 24
DBPW="$(cat "$(hn_secret_path db-password)")"
umask 077
cat > "$SRC/ots_config.env" <<ENV
SQLALCHEMY_DATABASE_URI=postgresql+psycopg://ots:${DBPW}@127.0.0.1/ots
OTS_FQDN=${FIRST_ADDRESS}
OTS_RABBITMQ_SERVER_ADDRESS=127.0.0.1
OTS_LISTENER_ADDRESS=127.0.0.1
OTS_LISTENER_PORT=8081
OTS_TCP_STREAMING_PORT=8087
OTS_UDP_PORT=8087
OTS_SSL_STREAMING_PORT=8089
OTS_MARTI_HTTP_PORT=8080
OTS_MARTI_HTTPS_PORT=8443
OTS_DATA_FOLDER=/app/ots
OTS_ADDRESS=127.0.0.1:8081
POSTGRES_PASSWORD=${DBPW}
POSTGRES_USER=ots
POSTGRES_DB=ots
PGUSER=ots
ENV
unset DBPW
cat > "$SRC/.env" <<ENV
OTS_DIR=${OTS_DIR}
HN_ROOT=${HN_ROOT}
OTS_VERSION=${OTS_VERSION}
ENV
umask 022
cp "$HN_ROOT/compose/docker-compose.yml" "$SRC/docker-compose.home-node.yml"

# --- build and start ---
cd "$SRC"
hn_compose -f docker-compose.home-node.yml build
hn_compose -f docker-compose.home-node.yml up -d
echo "  ...waiting for OpenTAKServer (first start takes a few minutes)"
hn_wait_ots || die "OpenTAKServer did not come up. Look at: docker logs opentakserver"
ok "OpenTAKServer is up"

# --- replace the default admin password ('password') with a random one ---
hn_secret ots-admin-password 18
docker exec -i opentakserver sh -c 'umask 077; cat > /tmp/adminpw' < "$(hn_secret_path ots-admin-password)"
hn_ots_python <<'PY'
from opentakserver.app import create_app
from flask_security import verify_password, hash_password
app = create_app(cli=True)
with app.app_context():
    ds = app.security.datastore
    u = ds.find_user(username="administrator")
    new = open("/tmp/adminpw").read().strip()
    if u and verify_password("password", u.password):
        u.password = hash_password(new); ds.commit(); print("  [OK]   administrator password replaced")
    else:
        print("  [OK]   administrator password already changed")
PY
docker exec opentakserver rm -f /tmp/adminpw
echo "         Web UI: http://${FIRST_ADDRESS}:8080  user administrator,"
echo "         password in $(hn_secret_path ots-admin-password) (sudo cat it once, then change it in the UI)."
