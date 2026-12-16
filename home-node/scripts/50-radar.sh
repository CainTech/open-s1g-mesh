#!/usr/bin/env bash
# Weather radar overlay: fetch every 5 min, serve radar.kmz on RADAR_PORT; ATAK refreshes it through
# the network link in the radar data package (60-map-packs.sh). US NEXRAD coverage only.
# SPDX-License-Identifier: GPL-2.0-or-later
set -e
HN_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
. "$HN_ROOT/lib/home-common.sh"
need_root; hn_load_config; hn_validate
printf 'RADAR_BBOX=%s\nRADAR_PORT=%s\n' "$RADAR_BBOX" "$RADAR_PORT" > "$HN_ETC/radar.env"
chmod 644 "$HN_ETC/radar.env"
for u in atak-radar-fetch.service atak-radar-fetch.timer atak-radar-web.service; do
    install -m 644 "$HN_ROOT/systemd/$u" "/etc/systemd/system/$u"
done
systemctl daemon-reload
systemctl start atak-radar-fetch.service
systemctl enable --now atak-radar-fetch.timer atak-radar-web.service >/dev/null 2>&1
systemctl restart atak-radar-web.service
sleep 2
curl -fs -o /dev/null "http://127.0.0.1:$RADAR_PORT/radar.kmz" && ok "radar served on port $RADAR_PORT" \
    || warn "radar.kmz not served yet: journalctl -u atak-radar-fetch"
