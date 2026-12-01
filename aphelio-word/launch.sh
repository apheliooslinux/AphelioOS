#!/bin/bash
set -euo pipefail

APP_DIR="${HOME}/.local/share/aphelio-word"
URL="http://127.0.0.1:8771"

if ! curl -s "${URL}/" >/dev/null 2>&1; then
    systemctl --user start aphelio-word.service 2>/dev/null || nohup python3 "${APP_DIR}/server.py" >/dev/null 2>&1 &
    for _ in $(seq 1 25); do
        curl -s "${URL}/" >/dev/null 2>&1 && break
        sleep 0.2
    done
fi

if command -v brave >/dev/null 2>&1; then
    exec brave --app="${URL}" --class="AphelioWord" --name="AphelioWord"
elif command -v chromium >/dev/null 2>&1; then
    exec chromium --app="${URL}" --class="AphelioWord"
else
    exec xdg-open "${URL}"
fi
