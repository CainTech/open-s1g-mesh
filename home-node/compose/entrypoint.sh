#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
set -e
APP_PY=$(/app/venv/bin/python3 -c 'import opentakserver, os; print(os.path.join(os.path.dirname(opentakserver.__file__), "app.py"))')
if [ ! -f /app/ots/ca/ca.pem ]; then
    echo "[OTS] Creating the certificate authority and server certificate..."
    /app/venv/bin/flask --app "$APP_PY" ots create-ca || true
fi
if [ "$#" -eq 0 ]; then
    /app/venv/bin/flask --app "$APP_PY" db upgrade || true
    exec /app/venv/bin/opentakserver
else
    exec "$@"
fi
