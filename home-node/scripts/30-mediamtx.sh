#!/usr/bin/env bash
# MediaMTX video server. Logins come from OpenTAKServer (same user/password as ATAK).
# Ports: RTSP 8554, RTMP 1935, HLS 8888, WebRTC 8889, SRT 8890 (UDP). API only on 127.0.0.1:9997.
# SPDX-License-Identifier: GPL-2.0-or-later
set -e
HN_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
. "$HN_ROOT/lib/home-common.sh"
need_root; hn_load_config; hn_validate

case "$(uname -m)" in
    aarch64|arm64) ARCH=linux_arm64 ;;
    x86_64|amd64)  ARCH=linux_amd64 ;;
    *) die "No MediaMTX build chosen for $(uname -m)." ;;
esac
DEST=/opt/mediamtx
if [ ! -x "$DEST/mediamtx" ] || ! "$DEST/mediamtx" --version 2>/dev/null | grep -q "$MEDIAMTX_VERSION"; then
    TMP="$(mktemp -d)"
    BASE="https://github.com/bluenviron/mediamtx/releases/download/$MEDIAMTX_VERSION"
    FILE="mediamtx_${MEDIAMTX_VERSION}_${ARCH}.tar.gz"
    curl -fsSL -o "$TMP/$FILE" "$BASE/$FILE"
    curl -fsSL -o "$TMP/checksums.sha256" "$BASE/checksums.sha256"
    (cd "$TMP" && grep -E "[ *]${FILE//./\\.}\$" checksums.sha256 | sha256sum -c --quiet -) || die "MediaMTX checksum mismatch."
    mkdir -p "$DEST"
    [ -f "$DEST/mediamtx.yml" ] && cp -a "$DEST/mediamtx.yml" "$DEST/mediamtx.yml.bak-$(date +%Y%m%d-%H%M)"
    tar -xzf "$TMP/$FILE" -C "$DEST" mediamtx mediamtx.yml
    rm -rf "$TMP"
    ok "MediaMTX $MEDIAMTX_VERSION installed"
fi
Y="$DEST/mediamtx.yml"
sed -i -e "s|^authMethod:.*|authMethod: http|" \
       -e "s|^authHTTPAddress:.*|authHTTPAddress: http://127.0.0.1:8081/api/external_auth|" \
       -e "s|^api:.*|api: true|" \
       -e "s|^apiAddress:.*|apiAddress: 127.0.0.1:9997|" "$Y"
if grep -q '^authHTTPExclude: \[\]' "$Y"; then
    sed -i 's|^authHTTPExclude: \[\]|authHTTPExclude:\n  - action: api\n  - action: metrics\n  - action: pprof|' "$Y"
fi
chmod 644 "$Y"
install -m 644 "$HN_ROOT/systemd/mediamtx.service" /etc/systemd/system/mediamtx.service
systemctl daemon-reload
systemctl enable mediamtx >/dev/null 2>&1
systemctl restart mediamtx

hn_secret mediamtx-token 32
hn_ots_setting OTS_MEDIAMTX_ENABLE true
hn_ots_setting OTS_MEDIAMTX_API_ADDRESS http://127.0.0.1:9997
hn_ots_setting OTS_MEDIAMTX_TOKEN "$(cat "$(hn_secret_path mediamtx-token)")"
docker restart opentakserver >/dev/null
hn_wait_ots || warn "OpenTAKServer slow to restart"
curl -fs -o /dev/null http://127.0.0.1:9997/v3/paths/list && ok "MediaMTX API answering" || warn "MediaMTX API not answering"
echo "         Stream: rtsp://USER:PASS@${FIRST_ADDRESS}:8554/<name>  (your TAK login)"
