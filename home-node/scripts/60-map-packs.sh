#!/usr/bin/env bash
# Build the ATAK data packages and put them on the TAK server, set to install on every phone when it
# enrolls or connects. Re-running replaces them.
# SPDX-License-Identifier: GPL-2.0-or-later
set -e
HN_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
. "$HN_ROOT/lib/home-common.sh"
need_root; hn_load_config; hn_validate
hn_wait_ots || die "OpenTAKServer is not running."
OUT="$(mktemp -d)"; trap 'rm -rf "$OUT"' EXIT
ARGS=()
yes_ "$ENABLE_MAPS"  && ARGS+=(--maps)
yes_ "$ENABLE_RADAR" && ARGS+=(--radar "$FIRST_ADDRESS" "$RADAR_PORT")
python3 "$HN_ROOT/tools/make-map-packs.py" "$OUT" "${ARGS[@]}"
psql_ots() { docker exec -i ots-db psql -U ots -d ots -qtA "$@"; }
for f in "$OUT"/*.zip; do
    name="$(basename "$f")"
    hash="$(sha256sum "$f" | cut -d' ' -f1)"
    # OpenTAKServer keeps one row per file name: drop the old one first.
    psql_ots -c "DELETE FROM data_packages WHERE filename='$name';" >/dev/null
    curl -fs -o /dev/null -F "assetfile=@$f;type=application/zip" \
        "http://127.0.0.1:8081/Marti/sync/missionupload?hash=$hash&filename=$name&creatorUid=home-node" \
        || die "upload of $name failed"
    psql_ots -c "UPDATE data_packages SET install_on_enrollment=true, install_on_connection=true WHERE hash='$hash';" >/dev/null
    ok "data package $name on the server (installs on connect)"
done
