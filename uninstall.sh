#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TARGET_DIR="${HOME}/.local/share/plasma/plasmoids/org.fullboard.plasmoid"

if [ -x "${SCRIPT_DIR}/deploy/disable-autopopup.sh" ]; then
    "${SCRIPT_DIR}/deploy/disable-autopopup.sh" || true
fi

curl -s -X POST -H "X-FullBoard: 1" http://127.0.0.1:47291/shutdown >/dev/null 2>&1 || true

if [ -L "${TARGET_DIR}" ] || [ -d "${TARGET_DIR}" ]; then
    rm -rf "${TARGET_DIR}"
    echo "Removed ${TARGET_DIR}"
else
    echo "FullTuxBoard widget is not installed at ${TARGET_DIR}"
fi
