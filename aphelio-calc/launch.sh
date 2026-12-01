#!/bin/bash
set -euo pipefail

APP_DIR="${HOME}/.local/share/aphelio-calc"
URL="http://127.0.0.1:8770"

if ! curl -s "${URL}/" >/dev/null 2>&1; then
    systemctl --user start aphelio-calc.service 2>/dev/null || nohup python3 "${APP_DIR}/server.py" >/dev/null 2>&1 &
    for _ in $(seq 1 25); do
        curl -s "${URL}/" >/dev/null 2>&1 && break
        sleep 0.2
    done
fi

if command -v brave >/dev/null 2>&1; then
    exec brave --app="${URL}" --class="AphelioCalc" --name="AphelioCalc"
elif command -v chromium >/dev/null 2>&1; then
    exec chromium --app="${URL}" --class="AphelioCalc"
else
    exec xdg-open "${URL}"
fi
