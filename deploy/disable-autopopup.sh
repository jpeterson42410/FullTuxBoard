#!/usr/bin/env bash
set -euo pipefail

systemctl --user disable --now fulltuxboard-lock-switch.service 2>/dev/null || true
rm -f "${HOME}/.config/systemd/user/fulltuxboard-lock-switch.service"
rm -f "${HOME}/.local/bin/fulltuxboard-lock-switch.sh"
rm -f "${HOME}/.local/share/applications/org.fullboard.keyboard.desktop"
systemctl --user daemon-reload 2>/dev/null || true

FALLBACK=""
for cand in \
    "/usr/share/applications/org.kde.plasma.keyboard.desktop" \
    "/usr/share/applications/com.github.maliit.keyboard.desktop"; do
    if [ -f "$cand" ]; then
        FALLBACK="$cand"
        break
    fi
done

kwriteconfig6 --file kwinrc --group Wayland --key InputMethod "$FALLBACK"
busctl --user emit /kwinrc org.kde.kconfig.notify ConfigChanged "a{saay}" 1 "Wayland" 1 \
    11 73 110 112 117 116 77 101 116 104 111 100 >/dev/null 2>&1 || true

echo "Disabled FullTuxBoard auto-popup and restored InputMethod -> ${FALLBACK:-none}"
