# FullTuxBoard

Full-size ANSI + Numpad touchscreen virtual keyboard for **KDE Plasma 6 (Wayland)** — built for desktop touchscreens and all-in-one monitors, complete with a **Super-Tux** cape key, icon-first media/system row, 1-tap Copy & Paste, Numpad ↔ Arrow mode, and native KWin Wayland auto-popup.

![FullTuxBoard KDE Plasma 6 Virtual Keyboard](screenshots/fulltuxboard-preview.png)

## Features

- **Full-Size Desktop Layout:** Full ANSI keyboard + dedicated 4-column **Numpad** spanning your touchscreen comfortably — no cramped mobile layout stretched edge-to-edge.
- **Super-Tux Key:** Custom SVG Linux Tux wearing a fluttering red superhero cape on both Super keys.
- **Icon-First Top Row + `Fn` Toggle:**
  - **Default (1-tap):** `🔇 Mute`, `🔉 Vol-`, `🔊 Vol+`, `⏮ Prev`, `⏯ Play/Pause`, `⏭ Next`, `☀-` / `☀+` Brightness, `🔍` KRunner Search, `🌐` Browser, `📁` Files, `🔒` Lock Screen, plus **`📷 PrtSc`** (auto-hides keyboard before opening Spectacle so it never photobombs your capture!).
  - **Tap `Fn`:** Switches the top row to standard **`F1–F12`**.
- **Top Bar Quick Actions:** 1-tap **`📋 Copy`** (`Ctrl+C`, or `Shift+Copy` for `Ctrl+Shift+C`) and **`📥 Paste`** (reads directly from the desktop clipboard via `QClipboard` / `wl-paste` / Klipper and types via `/dev/uinput` so it works in browsers, apps, and terminals alike; falls back to `Ctrl+V` for images/Unicode/long clips), **Dock / Float** toggle, **S / M / L** height presets, and live modifier/NumLock badges.
- **Numpad ↔ Arrow D-Pad + Calculator:**
  - **NumLock ON:** Dedicated `0–9`, `.`, `/`, `*`, `-`, `+`, `Enter`, plus **`🧮 Calc`** right above the numpad.
  - **NumLock OFF:** Transforms the Numpad into a highlighted **Arrow D-Pad** (`8=↑`, `4=←`, `6=→`, `2=↓`) + `Home`, `End`, `PgUp`, `PgDn`, `Ins`, `Del`.
- **Zero Focus Stealing on Wayland:** Renders via native KDE `org.kde.layershell` (`LayerOverlay`, `KeyboardInteractivityNone`) so tapping keys never steals focus from browsers, terminals, or editors.
- **Native KWin Auto-Popup + Automatic Lock-Screen Handoff:**
  - Optional 1-command script (`./deploy/enable-autopopup.sh`) registers a zero-dependency Wayland `zwp_input_method_v1` bridge so tapping any text field pops up **FullTuxBoard** automatically and hides it when you tap away.
  - Automatically hands off to KDE's built-in lock-screen keyboard (`plasma-keyboard` / `maliit-keyboard`) when locked so you can unlock with touch, then switches right back to **FullTuxBoard** on unlock.
- **Zero External Dependencies:** Pure Python stdlib `/dev/uinput` key injector + Wayland bridge (works out of the box on Fedora KDE Plasma 6 via KDE Connect's `uaccess` rule; automatic `ydotool` fallback included).

## Install

### Option A: Fedora Linux (COPR — Recommended)
Installs the KDE Plasma 6 widget, `/dev/uinput` udev rule, and `fulltuxboard-enable-autopopup` / `fulltuxboard-disable-autopopup` commands:
```bash
sudo dnf copr enable valhallatechrecovery/vtr-plasma-tools
sudo dnf install fulltuxboard
```

### Option B: From `.plasmoid` Release
Download `FullTuxBoard-Plasma.plasmoid` from [Releases](https://github.com/jpeterson42410/FullTuxBoard/releases) and install:
```bash
kpackagetool6 --type Plasma/Applet -i FullTuxBoard-Plasma.plasmoid
```

### Option C: From Source
```bash
./install.sh
```

Then right-click your KDE panel → **Add or Manage Widgets** → search **FullTuxBoard** → add it to your panel.

### Enable Auto-Popup on Text Fields (Wayland)
```bash
fulltuxboard-enable-autopopup   # if installed via Fedora COPR
# or from source: ./deploy/enable-autopopup.sh
```
To disable later: `fulltuxboard-disable-autopopup` (or `./deploy/disable-autopopup.sh`).

### Note on `/dev/uinput` Permissions
On Fedora KDE Plasma 6, `/dev/uinput` is already writable by the logged-in user (via `40-kdeconnect-uinput.rules`). On minimal systems without KDE Connect:
```bash
sudo cp deploy/99-fullboard-uinput.rules /etc/udev/rules.d/
sudo udevadm control --reload-rules && sudo udevadm trigger /dev/uinput
```

## License

MIT
