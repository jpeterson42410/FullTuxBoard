#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TARGET_DIR="${HOME}/.local/share/plasma/plasmoids/org.fullboard.plasmoid"

chmod +x "${SCRIPT_DIR}/plasmoid/contents/scripts/"*.py "${SCRIPT_DIR}/deploy/"*.sh

mkdir -p "$(dirname "${TARGET_DIR}")"
if [ -L "${TARGET_DIR}" ] || [ -d "${TARGET_DIR}" ]; then
    rm -rf "${TARGET_DIR}"
fi

ln -s "${SCRIPT_DIR}/plasmoid" "${TARGET_DIR}"
echo "Installed FullTuxBoard Plasma 6 widget -> ${TARGET_DIR}"

if [ -w /dev/uinput ]; then
    echo "Verified: /dev/uinput is writable by $(whoami) (direct zero-dependency mode ready)."
else
    echo "NOTE: /dev/uinput is not currently writable by $(whoami)."
    echo "If KDE Connect isn't installed, run once to enable /dev/uinput access:"
    echo "  sudo cp '${SCRIPT_DIR}/deploy/99-fullboard-uinput.rules' /etc/udev/rules.d/"
    echo "  sudo udevadm control --reload-rules && sudo udevadm trigger /dev/uinput"
fi

echo ""
echo "Next steps:"
echo "  1. Right-click your KDE panel -> Add or Manage Widgets -> search 'FullTuxBoard' -> add to panel."
echo "  2. Optional (Wayland touchscreen auto-popup + lock-screen handoff):"
echo "       ./deploy/enable-autopopup.sh"
