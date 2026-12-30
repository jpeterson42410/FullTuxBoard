#!/usr/bin/env bash
set -euo pipefail

# Enables native KWin Wayland text-field auto-popup for FullTuxBoard AND
# automatically hands back to your stock Plasma lock-screen keyboard
# (plasma-keyboard or maliit-keyboard) whenever the screen is locked.

PLASMOID_DIR=""
for cand_dir in \
    "${HOME}/.local/share/plasma/plasmoids/org.fullboard.plasmoid" \
    "/usr/share/plasma/plasmoids/org.fullboard.plasmoid"; do
    if [ -f "${cand_dir}/contents/scripts/fullboard-im-bridge.py" ]; then
        PLASMOID_DIR="${cand_dir}"
        break
    fi
done

BRIDGE_SCRIPT="${PLASMOID_DIR}/contents/scripts/fullboard-im-bridge.py"
APP_DIR="${HOME}/.local/share/applications"
BIN_DIR="${HOME}/.local/bin"
SERVICE_DIR="${HOME}/.config/systemd/user"
DESKTOP_FILE="${APP_DIR}/org.fullboard.keyboard.desktop"

if [ -z "${PLASMOID_DIR}" ] || [ ! -f "${BRIDGE_SCRIPT}" ]; then
    echo "Error: FullTuxBoard widget must be installed first (fullboard-im-bridge.py not found in ~/.local/share or /usr/share)." >&2
    exit 1
fi

if [ -w "${PLASMOID_DIR}/contents/scripts" ]; then
    chmod +x "${PLASMOID_DIR}/contents/scripts/"*.py
fi
mkdir -p "${APP_DIR}" "${BIN_DIR}" "${SERVICE_DIR}"

# Detect stock lock-screen keyboard fallback
LOCK_KB=""
for cand in \
    "/usr/share/applications/org.kde.plasma.keyboard.desktop" \
    "/usr/share/applications/com.github.maliit.keyboard.desktop"; do
    if [ -f "$cand" ]; then
        LOCK_KB="$cand"
        break
    fi
done

cat <<EOF > "${DESKTOP_FILE}"
[Desktop Entry]
Name=FullTuxBoard
Exec=/usr/bin/python3 ${BRIDGE_SCRIPT}
Type=Application
X-KDE-Wayland-VirtualKeyboard=true
Icon=input-keyboard-virtual
NoDisplay=true
EOF

cat <<EOF > "${BIN_DIR}/fulltuxboard-lock-switch.sh"
#!/usr/bin/env bash
set -u

LOCK_KB="${LOCK_KB}"
FULLBOARD_KB="${DESKTOP_FILE}"

apply_im() {
    local target="\$1"
    kwriteconfig6 --file kwinrc --group Wayland --key InputMethod "\$target" </dev/null
    kwriteconfig6 --file kwinrc --group Wayland --key VirtualKeyboardEnabled true </dev/null
    busctl --user emit /kwinrc org.kde.kconfig.notify ConfigChanged "a{saay}" 1 "Wayland" 2 \\
        11 73 110 112 117 116 77 101 116 104 111 100 \\
        22 86 105 114 116 117 97 108 75 101 121 98 111 97 114 100 69 110 97 98 108 101 100 \\
        </dev/null >/dev/null 2>&1 || true
}

if [ -n "\$LOCK_KB" ] && busctl --user call org.freedesktop.ScreenSaver /ScreenSaver org.freedesktop.ScreenSaver GetActive 2>/dev/null | grep -q "true"; then
    apply_im "\$LOCK_KB"
else
    apply_im "\$FULLBOARD_KB"
fi

exec 3< <(gdbus monitor --session --dest org.freedesktop.ScreenSaver --object-path /ScreenSaver)
while IFS= read -r -u 3 line; do
    if [[ "\$line" == *"ActiveChanged (true,)"* ]] && [ -n "\$LOCK_KB" ]; then
        apply_im "\$LOCK_KB"
    elif [[ "\$line" == *"ActiveChanged (false,)"* ]]; then
        apply_im "\$FULLBOARD_KB"
    fi
done
EOF
chmod +x "${BIN_DIR}/fulltuxboard-lock-switch.sh"

cat <<EOF > "${SERVICE_DIR}/fulltuxboard-lock-switch.service"
[Unit]
Description=FullTuxBoard Auto-Popup & Lock-Screen Keyboard Switcher
After=plasma-kwin_wayland.service graphical-session.target

[Service]
Type=simple
ExecStart=${BIN_DIR}/fulltuxboard-lock-switch.sh
Restart=always
RestartSec=2

[Install]
WantedBy=plasma-workspace.target default.target
EOF

systemctl --user daemon-reload
systemctl --user enable --now fulltuxboard-lock-switch.service

echo "Enabled FullTuxBoard Wayland auto-popup!"
if [ -n "${LOCK_KB}" ]; then
    echo "Lock-screen fallback configured -> ${LOCK_KB}"
else
    echo "Note: Neither plasma-keyboard nor maliit-keyboard found for lock-screen fallback."
fi
echo "Tap any text field on your touchscreen to pop up FullTuxBoard automatically."
