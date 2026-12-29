pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import org.kde.layershell 1.0 as LayerShell

Window {
    id: overlay

    property int targetHeight: 360
    property int opacityPercent: 95
    property bool dockMode: true
    property bool numLockOn: true
    property bool fnOn: false
    property bool capsOn: false
    property int shiftState: 0   // 0=off, 1=armed, 2=locked
    property int ctrlState: 0
    property int altState: 0
    property int metaState: 0
    property bool backendOnline: false
    property string backendMode: "offline"
    property string backendError: ""
    property string pasteStatus: ""

    signal keyTap(string code, bool isLetter)
    signal toggleMod(string modName)
    signal toggleCaps()
    signal toggleNumLock()
    signal toggleFn()
    signal triggerScreenshot()
    signal triggerCopy()
    signal triggerPaste()
    signal triggerCalc()
    signal triggerApp(string actionName)
    signal hideRequested()
    signal changeHeight(int newHeight)
    signal toggleDockMode()
    signal retryBackend()

    readonly property bool shiftActive: shiftState > 0
    readonly property bool upperLetters: shiftActive !== capsOn

    width: Screen.width > 0 ? Screen.width : 1280
    height: targetHeight
    minimumHeight: targetHeight
    maximumHeight: targetHeight

    flags: Qt.FramelessWindowHint | Qt.WindowDoesNotAcceptFocus
    color: "transparent"

    LayerShell.Window.anchors: LayerShell.Window.AnchorBottom | LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorRight
    LayerShell.Window.layer: LayerShell.Window.LayerOverlay
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone
    LayerShell.Window.activateOnShow: false
    LayerShell.Window.wantsToBeOnActiveScreen: true
    LayerShell.Window.exclusionZone: dockMode ? height : 0
    LayerShell.Window.scope: "fullboard-keyboard"

    function symPrimary(normal, shifted) {
        return shiftActive ? shifted : normal
    }
    function symSecondary(normal, shifted) {
        return shiftActive ? normal : shifted
    }
    function letterLabel(ch) {
        return upperLetters ? ch.toUpperCase() : ch.toLowerCase()
    }

    Rectangle {
        id: chassis
        anchors.fill: parent
        color: Qt.rgba(0.06, 0.08, 0.11, Math.max(0.60, Math.min(1.0, overlay.opacityPercent / 100.0)))
        border.width: 1
        border.color: "#1e293b"

        // Top accent hairline
        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 2
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "#0ea5e9" }
                GradientStop { position: 0.5; color: "#10b981" }
                GradientStop { position: 1.0; color: "#0ea5e9" }
            }
            opacity: 0.85
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.topMargin: 6
            anchors.bottomMargin: 8
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            spacing: 6

            // ==================== TOP UTILITY STRIP ====================
            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 32
                Layout.maximumHeight: 34
                spacing: 8

                // Brand + Backend status pill (tap to retry if offline)
                Rectangle {
                    Layout.preferredHeight: 28
                    Layout.preferredWidth: statusRow.implicitWidth + 18
                    radius: 7
                    color: "#131924"
                    border.width: 1
                    border.color: overlay.backendOnline ? "#1e3a4c" : "#7f1d1d"

                    RowLayout {
                        id: statusRow
                        anchors.centerIn: parent
                        spacing: 7

                        Rectangle {
                            Layout.preferredWidth: 8
                            Layout.preferredHeight: 8
                            radius: 4
                            color: overlay.backendOnline
                                   ? (overlay.backendMode === "uinput" ? "#10b981" : "#f59e0b")
                                   : "#ef4444"
                        }

                        Text {
                            text: overlay.backendOnline
                                  ? ("FullTuxBoard  ·  " + overlay.backendMode)
                                  : "FullTuxBoard  ·  offline (tap retry)"
                            color: overlay.backendOnline ? "#cbd5e1" : "#fca5a5"
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: overlay.retryBackend()
                    }
                }

                // Live NumLock / Arrow Mode indicator pill
                Rectangle {
                    Layout.preferredHeight: 28
                    Layout.preferredWidth: numPillText.implicitWidth + 18
                    radius: 7
                    color: overlay.numLockOn ? "#064e3b" : "#164e63"
                    border.width: 1
                    border.color: overlay.numLockOn ? "#10b981" : "#22d3ee"

                    Text {
                        id: numPillText
                        anchors.centerIn: parent
                        text: overlay.numLockOn ? "NUMPAD: 0-9" : "NUMPAD: ARROWS ↑↓←→"
                        color: overlay.numLockOn ? "#6ee7b7" : "#67e8f9"
                        font.pixelSize: 11
                        font.weight: Font.Bold
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: overlay.toggleNumLock()
                    }
                }

                // Active modifiers indicator (visible only when a mod is active)
                Rectangle {
                    visible: overlay.shiftState > 0 || overlay.ctrlState > 0 || overlay.altState > 0 || overlay.metaState > 0 || overlay.capsOn
                    Layout.preferredHeight: 28
                    Layout.preferredWidth: modReadout.implicitWidth + 16
                    radius: 7
                    color: "#0c4a6e"
                    border.width: 1
                    border.color: "#38bdf8"

                    Text {
                        id: modReadout
                        anchors.centerIn: parent
                        text: {
                            var parts = []
                            if (overlay.capsOn) parts.push("CAPS")
                            if (overlay.shiftState === 2) parts.push("SHIFT🔒")
                            else if (overlay.shiftState === 1) parts.push("SHIFT")
                            if (overlay.ctrlState === 2) parts.push("CTRL🔒")
                            else if (overlay.ctrlState === 1) parts.push("CTRL")
                            if (overlay.altState === 2) parts.push("ALT🔒")
                            else if (overlay.altState === 1) parts.push("ALT")
                            if (overlay.metaState === 2) parts.push("SUPER🔒")
                            else if (overlay.metaState === 1) parts.push("SUPER")
                            return parts.join(" + ")
                        }
                        color: "#e0f2fe"
                        font.pixelSize: 11
                        font.weight: Font.Bold
                    }
                }

                Item { Layout.fillWidth: true }

                // Size presets: S / M / L
                RowLayout {
                    spacing: 4
                    Repeater {
                        model: [
                            { label: "S", h: 300 },
                            { label: "M", h: 360 },
                            { label: "L", h: 430 }
                        ]
                        delegate: Rectangle {
                            id: sizePresetBtn
                            required property var modelData
                            Layout.preferredWidth: 30
                            Layout.preferredHeight: 26
                            radius: 6
                            color: Math.abs(overlay.targetHeight - sizePresetBtn.modelData.h) <= 15 ? "#0284c7" : "#1e293b"
                            border.width: 1
                            border.color: Math.abs(overlay.targetHeight - sizePresetBtn.modelData.h) <= 15 ? "#38bdf8" : "#334155"

                            Text {
                                anchors.centerIn: parent
                                text: sizePresetBtn.modelData.label
                                color: "#f8fafc"
                                font.pixelSize: 11
                                font.weight: Font.Bold
                            }

                            MouseArea {
                                anchors.fill: parent
                                onClicked: overlay.changeHeight(sizePresetBtn.modelData.h)
                            }
                        }
                    }
                }

                // Dock vs Float mode toggle
                Rectangle {
                    Layout.preferredHeight: 26
                    Layout.preferredWidth: dockText.implicitWidth + 16
                    radius: 6
                    color: overlay.dockMode ? "#1e3a5f" : "#1e293b"
                    border.width: 1
                    border.color: overlay.dockMode ? "#38bdf8" : "#475569"

                    Text {
                        id: dockText
                        anchors.centerIn: parent
                        text: overlay.dockMode ? "Dock" : "Float"
                        color: "#f1f5f9"
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: overlay.toggleDockMode()
                    }
                }

                // Quick Copy & Paste buttons (Ctrl+C / Ctrl+V)
                Rectangle {
                    Layout.preferredHeight: 28
                    Layout.preferredWidth: copyBarText.implicitWidth + 18
                    radius: 7
                    color: copyArea.pressed ? "#38bdf8" : "#1e3a5f"
                    border.width: 1
                    border.color: "#38bdf8"

                    Text {
                        id: copyBarText
                        anchors.centerIn: parent
                        text: "📋 Copy"
                        color: copyArea.pressed ? "#0b1120" : "#e0f2fe"
                        font.pixelSize: 12
                        font.weight: Font.Bold
                    }

                    MouseArea {
                        id: copyArea
                        anchors.fill: parent
                        onClicked: overlay.triggerCopy()
                    }
                }

                Rectangle {
                    Layout.preferredHeight: 28
                    Layout.preferredWidth: pasteBarText.implicitWidth + 18
                    radius: 7
                    color: pasteArea.pressed ? "#2dd4bf" : "#0f766e"
                    border.width: 1
                    border.color: "#2dd4bf"

                    Text {
                        id: pasteBarText
                        anchors.centerIn: parent
                        text: overlay.pasteStatus === "Pasted"
                              ? "✓ Pasted"
                              : (overlay.pasteStatus === "Empty" ? "📥 Empty" : "📥 Paste")
                        color: pasteArea.pressed ? "#0b1120" : "#f0fdfa"
                        font.pixelSize: 12
                        font.weight: Font.Bold
                    }

                    MouseArea {
                        id: pasteArea
                        anchors.fill: parent
                        onClicked: overlay.triggerPaste()
                    }
                }

                // Hide Keyboard button
                Rectangle {
                    Layout.preferredHeight: 28
                    Layout.preferredWidth: 66
                    radius: 7
                    color: closeArea.pressed ? "#ef4444" : "#334155"
                    border.width: 1
                    border.color: "#64748b"

                    Text {
                        anchors.centerIn: parent
                        text: "✕ Hide"
                        color: "#f8fafc"
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                    }

                    MouseArea {
                        id: closeArea
                        anchors.fill: parent
                        onClicked: overlay.hideRequested()
                    }
                }
            }

            // ==================== MAIN KEYBOARD + NUMPAD ====================
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 12

                // ---------- LEFT ZONE: FULL ANSI KEYBOARD (75%) ----------
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 750
                    spacing: 5

                    // Row 0: Media/System Icons by default, F1-F12 when Fn is toggled ON
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredHeight: 78
                        spacing: 5

                        KeyButton { label: "Esc"; variant: "func"; keyWeight: 1.15; repeatable: false; onTriggered: overlay.keyTap("ESC", false) }
                        Item { Layout.fillWidth: true; Layout.preferredWidth: 25 }
                        KeyButton {
                            label: overlay.fnOn ? "F1" : "🔇"
                            secondaryLabel: overlay.fnOn ? "🔇" : "F1"
                            variant: overlay.fnOn ? "arrow" : "func"
                            keyWeight: 1.0; repeatable: false
                            onTriggered: overlay.keyTap(overlay.fnOn ? "F1" : "MUTE", false)
                        }
                        KeyButton {
                            label: overlay.fnOn ? "F2" : "🔉"
                            secondaryLabel: overlay.fnOn ? "🔉" : "F2"
                            variant: overlay.fnOn ? "arrow" : "func"
                            keyWeight: 1.0; repeatable: !overlay.fnOn
                            onTriggered: overlay.keyTap(overlay.fnOn ? "F2" : "VOLUMEDOWN", false)
                        }
                        KeyButton {
                            label: overlay.fnOn ? "F3" : "🔊"
                            secondaryLabel: overlay.fnOn ? "🔊" : "F3"
                            variant: overlay.fnOn ? "arrow" : "func"
                            keyWeight: 1.0; repeatable: !overlay.fnOn
                            onTriggered: overlay.keyTap(overlay.fnOn ? "F3" : "VOLUMEUP", false)
                        }
                        KeyButton {
                            label: overlay.fnOn ? "F4" : "⏮"
                            secondaryLabel: overlay.fnOn ? "⏮" : "F4"
                            variant: overlay.fnOn ? "arrow" : "func"
                            keyWeight: 1.0; repeatable: false
                            onTriggered: overlay.keyTap(overlay.fnOn ? "F4" : "PREVIOUSSONG", false)
                        }
                        Item { Layout.fillWidth: true; Layout.preferredWidth: 20 }
                        KeyButton {
                            label: overlay.fnOn ? "F5" : "⏯"
                            secondaryLabel: overlay.fnOn ? "⏯" : "F5"
                            variant: overlay.fnOn ? "arrow" : "func"
                            keyWeight: 1.0; repeatable: false
                            onTriggered: overlay.keyTap(overlay.fnOn ? "F5" : "PLAYPAUSE", false)
                        }
                        KeyButton {
                            label: overlay.fnOn ? "F6" : "⏭"
                            secondaryLabel: overlay.fnOn ? "⏭" : "F6"
                            variant: overlay.fnOn ? "arrow" : "func"
                            keyWeight: 1.0; repeatable: false
                            onTriggered: overlay.keyTap(overlay.fnOn ? "F6" : "NEXTSONG", false)
                        }
                        KeyButton {
                            label: overlay.fnOn ? "F7" : "☀-"
                            secondaryLabel: overlay.fnOn ? "☀-" : "F7"
                            variant: overlay.fnOn ? "arrow" : "func"
                            keyWeight: 1.0; repeatable: !overlay.fnOn
                            onTriggered: overlay.keyTap(overlay.fnOn ? "F7" : "BRIGHTNESSDOWN", false)
                        }
                        KeyButton {
                            label: overlay.fnOn ? "F8" : "☀+"
                            secondaryLabel: overlay.fnOn ? "☀+" : "F8"
                            variant: overlay.fnOn ? "arrow" : "func"
                            keyWeight: 1.0; repeatable: !overlay.fnOn
                            onTriggered: overlay.keyTap(overlay.fnOn ? "F8" : "BRIGHTNESSUP", false)
                        }
                        Item { Layout.fillWidth: true; Layout.preferredWidth: 20 }
                        KeyButton {
                            label: overlay.fnOn ? "F9" : "🔍"
                            secondaryLabel: overlay.fnOn ? "🔍" : "F9"
                            variant: overlay.fnOn ? "arrow" : "func"
                            keyWeight: 1.0; repeatable: false
                            onTriggered: overlay.fnOn ? overlay.keyTap("F9", false) : overlay.triggerApp("search")
                        }
                        KeyButton {
                            label: overlay.fnOn ? "F10" : "🌐"
                            secondaryLabel: overlay.fnOn ? "🌐" : "F10"
                            variant: overlay.fnOn ? "arrow" : "func"
                            keyWeight: 1.0; repeatable: false
                            onTriggered: overlay.fnOn ? overlay.keyTap("F10", false) : overlay.triggerApp("browser")
                        }
                        KeyButton {
                            label: overlay.fnOn ? "F11" : "📁"
                            secondaryLabel: overlay.fnOn ? "📁" : "F11"
                            variant: overlay.fnOn ? "arrow" : "func"
                            keyWeight: 1.0; repeatable: false
                            onTriggered: overlay.fnOn ? overlay.keyTap("F11", false) : overlay.triggerApp("files")
                        }
                        KeyButton {
                            label: overlay.fnOn ? "F12" : "🔒"
                            secondaryLabel: overlay.fnOn ? "🔒" : "F12"
                            variant: overlay.fnOn ? "arrow" : "func"
                            keyWeight: 1.0; repeatable: false
                            onTriggered: overlay.fnOn ? overlay.keyTap("F12", false) : overlay.triggerApp("lock")
                        }
                        Item { Layout.fillWidth: true; Layout.preferredWidth: 25 }
                        KeyButton { label: "📷 PrtSc"; variant: "shot"; keyWeight: 1.3; repeatable: false; onTriggered: overlay.triggerScreenshot() }
                        KeyButton { label: "Del"; variant: "func"; keyWeight: 1.15; repeatable: true; onTriggered: overlay.keyTap("DELETE", false) }
                    }

                    // Row 1: Number Row (total weight = 15.0)
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredHeight: 100
                        spacing: 5

                        KeyButton { label: overlay.symPrimary("`", "~"); secondaryLabel: overlay.symSecondary("`", "~"); onTriggered: overlay.keyTap("GRAVE", false) }
                        KeyButton { label: overlay.symPrimary("1", "!"); secondaryLabel: overlay.symSecondary("1", "!"); onTriggered: overlay.keyTap("1", false) }
                        KeyButton { label: overlay.symPrimary("2", "@"); secondaryLabel: overlay.symSecondary("2", "@"); onTriggered: overlay.keyTap("2", false) }
                        KeyButton { label: overlay.symPrimary("3", "#"); secondaryLabel: overlay.symSecondary("3", "#"); onTriggered: overlay.keyTap("3", false) }
                        KeyButton { label: overlay.symPrimary("4", "$"); secondaryLabel: overlay.symSecondary("4", "$"); onTriggered: overlay.keyTap("4", false) }
                        KeyButton { label: overlay.symPrimary("5", "%"); secondaryLabel: overlay.symSecondary("5", "%"); onTriggered: overlay.keyTap("5", false) }
                        KeyButton { label: overlay.symPrimary("6", "^"); secondaryLabel: overlay.symSecondary("6", "^"); onTriggered: overlay.keyTap("6", false) }
                        KeyButton { label: overlay.symPrimary("7", "&"); secondaryLabel: overlay.symSecondary("7", "&"); onTriggered: overlay.keyTap("7", false) }
                        KeyButton { label: overlay.symPrimary("8", "*"); secondaryLabel: overlay.symSecondary("8", "*"); onTriggered: overlay.keyTap("8", false) }
                        KeyButton { label: overlay.symPrimary("9", "("); secondaryLabel: overlay.symSecondary("9", "("); onTriggered: overlay.keyTap("9", false) }
                        KeyButton { label: overlay.symPrimary("0", ")"); secondaryLabel: overlay.symSecondary("0", ")"); onTriggered: overlay.keyTap("0", false) }
                        KeyButton { label: overlay.symPrimary("-", "_"); secondaryLabel: overlay.symSecondary("-", "_"); onTriggered: overlay.keyTap("MINUS", false) }
                        KeyButton { label: overlay.symPrimary("=", "+"); secondaryLabel: overlay.symSecondary("=", "+"); onTriggered: overlay.keyTap("EQUAL", false) }
                        KeyButton { label: "⌫ Backspace"; variant: "mod"; keyWeight: 2.0; onTriggered: overlay.keyTap("BACKSPACE", false) }
                    }

                    // Row 2: QWERTY Row (total weight = 15.0)
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredHeight: 100
                        spacing: 5

                        KeyButton { label: "Tab ⇥"; variant: "mod"; keyWeight: 1.5; onTriggered: overlay.keyTap("TAB", false) }
                        KeyButton { label: overlay.letterLabel("q"); onTriggered: overlay.keyTap("Q", true) }
                        KeyButton { label: overlay.letterLabel("w"); onTriggered: overlay.keyTap("W", true) }
                        KeyButton { label: overlay.letterLabel("e"); onTriggered: overlay.keyTap("E", true) }
                        KeyButton { label: overlay.letterLabel("r"); onTriggered: overlay.keyTap("R", true) }
                        KeyButton { label: overlay.letterLabel("t"); onTriggered: overlay.keyTap("T", true) }
                        KeyButton { label: overlay.letterLabel("y"); onTriggered: overlay.keyTap("Y", true) }
                        KeyButton { label: overlay.letterLabel("u"); onTriggered: overlay.keyTap("U", true) }
                        KeyButton { label: overlay.letterLabel("i"); onTriggered: overlay.keyTap("I", true) }
                        KeyButton { label: overlay.letterLabel("o"); onTriggered: overlay.keyTap("O", true) }
                        KeyButton { label: overlay.letterLabel("p"); onTriggered: overlay.keyTap("P", true) }
                        KeyButton { label: overlay.symPrimary("[", "{"); secondaryLabel: overlay.symSecondary("[", "{"); onTriggered: overlay.keyTap("LEFTBRACE", false) }
                        KeyButton { label: overlay.symPrimary("]", "}"); secondaryLabel: overlay.symSecondary("]", "}"); onTriggered: overlay.keyTap("RIGHTBRACE", false) }
                        KeyButton { label: overlay.symPrimary("\\", "|"); secondaryLabel: overlay.symSecondary("\\", "|"); keyWeight: 1.5; onTriggered: overlay.keyTap("BACKSLASH", false) }
                    }

                    // Row 3: ASDF Home Row (total weight = 15.0)
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredHeight: 100
                        spacing: 5

                        KeyButton {
                            label: "Caps"
                            variant: "mod"
                            keyWeight: 1.75
                            repeatable: false
                            showLed: true
                            ledOn: overlay.capsOn
                            active: overlay.capsOn
                            onTriggered: overlay.toggleCaps()
                        }
                        KeyButton { label: overlay.letterLabel("a"); onTriggered: overlay.keyTap("A", true) }
                        KeyButton { label: overlay.letterLabel("s"); onTriggered: overlay.keyTap("S", true) }
                        KeyButton { label: overlay.letterLabel("d"); onTriggered: overlay.keyTap("D", true) }
                        KeyButton { label: overlay.letterLabel("f"); onTriggered: overlay.keyTap("F", true) }
                        KeyButton { label: overlay.letterLabel("g"); onTriggered: overlay.keyTap("G", true) }
                        KeyButton { label: overlay.letterLabel("h"); onTriggered: overlay.keyTap("H", true) }
                        KeyButton { label: overlay.letterLabel("j"); onTriggered: overlay.keyTap("J", true) }
                        KeyButton { label: overlay.letterLabel("k"); onTriggered: overlay.keyTap("K", true) }
                        KeyButton { label: overlay.letterLabel("l"); onTriggered: overlay.keyTap("L", true) }
                        KeyButton { label: overlay.symPrimary(";", ":"); secondaryLabel: overlay.symSecondary(";", ":"); onTriggered: overlay.keyTap("SEMICOLON", false) }
                        KeyButton { label: overlay.symPrimary("'", "\""); secondaryLabel: overlay.symSecondary("'", "\""); onTriggered: overlay.keyTap("APOSTROPHE", false) }
                        KeyButton { label: "↵ Enter"; variant: "accent"; keyWeight: 2.25; onTriggered: overlay.keyTap("ENTER", false) }
                    }

                    // Row 4: ZXCV Shift Row (total weight = 15.0)
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredHeight: 100
                        spacing: 5

                        KeyButton {
                            label: "⇧ Shift"
                            variant: "mod"
                            keyWeight: 2.25
                            repeatable: false
                            active: overlay.shiftState === 1
                            locked: overlay.shiftState === 2
                            onTriggered: overlay.toggleMod("shift")
                        }
                        KeyButton { label: overlay.letterLabel("z"); onTriggered: overlay.keyTap("Z", true) }
                        KeyButton { label: overlay.letterLabel("x"); onTriggered: overlay.keyTap("X", true) }
                        KeyButton { label: overlay.letterLabel("c"); onTriggered: overlay.keyTap("C", true) }
                        KeyButton { label: overlay.letterLabel("v"); onTriggered: overlay.keyTap("V", true) }
                        KeyButton { label: overlay.letterLabel("b"); onTriggered: overlay.keyTap("B", true) }
                        KeyButton { label: overlay.letterLabel("n"); onTriggered: overlay.keyTap("N", true) }
                        KeyButton { label: overlay.letterLabel("m"); onTriggered: overlay.keyTap("M", true) }
                        KeyButton { label: overlay.symPrimary(",", "<"); secondaryLabel: overlay.symSecondary(",", "<"); onTriggered: overlay.keyTap("COMMA", false) }
                        KeyButton { label: overlay.symPrimary(".", ">"); secondaryLabel: overlay.symSecondary(".", ">"); onTriggered: overlay.keyTap("DOT", false) }
                        KeyButton { label: overlay.symPrimary("/", "?"); secondaryLabel: overlay.symSecondary("/", "?"); onTriggered: overlay.keyTap("SLASH", false) }
                        KeyButton {
                            label: "⇧ Shift"
                            variant: "mod"
                            keyWeight: 2.75
                            repeatable: false
                            active: overlay.shiftState === 1
                            locked: overlay.shiftState === 2
                            onTriggered: overlay.toggleMod("shift")
                        }
                    }

                    // Row 5: Bottom Modifiers & Space Row (total weight = 15.0)
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredHeight: 105
                        spacing: 5

                        KeyButton {
                            label: "Ctrl"
                            variant: "mod"
                            keyWeight: 1.4
                            repeatable: false
                            active: overlay.ctrlState === 1
                            locked: overlay.ctrlState === 2
                            onTriggered: overlay.toggleMod("ctrl")
                        }
                        KeyButton {
                            label: "Super"
                            iconSource: Qt.resolvedUrl("../images/super-tux.svg")
                            showLabelWithIcon: true
                            variant: "mod"
                            keyWeight: 1.3
                            repeatable: false
                            active: overlay.metaState === 1
                            locked: overlay.metaState === 2
                            onTriggered: overlay.toggleMod("meta")
                        }
                        KeyButton {
                            label: "Alt"
                            variant: "mod"
                            keyWeight: 1.25
                            repeatable: false
                            active: overlay.altState === 1
                            locked: overlay.altState === 2
                            onTriggered: overlay.toggleMod("alt")
                        }
                        KeyButton {
                            label: "Space"
                            keyWeight: 6.2
                            onTriggered: overlay.keyTap("SPACE", false)
                        }
                        KeyButton {
                            label: "Alt"
                            variant: "mod"
                            keyWeight: 1.25
                            repeatable: false
                            active: overlay.altState === 1
                            locked: overlay.altState === 2
                            onTriggered: overlay.toggleMod("alt")
                        }
                        KeyButton {
                            label: ""
                            iconSource: Qt.resolvedUrl("../images/super-tux.svg")
                            variant: "mod"
                            keyWeight: 1.15
                            repeatable: false
                            active: overlay.metaState === 1
                            locked: overlay.metaState === 2
                            onTriggered: overlay.toggleMod("meta")
                        }
                        KeyButton {
                            label: "Fn"
                            secondaryLabel: overlay.fnOn ? "F1-12" : ""
                            variant: "mod"
                            keyWeight: 1.15
                            repeatable: false
                            showLed: true
                            ledOn: overlay.fnOn
                            ledColor: "#22d3ee"
                            active: overlay.fnOn
                            onTriggered: overlay.toggleFn()
                        }
                        KeyButton {
                            label: "Ctrl"
                            variant: "mod"
                            keyWeight: 1.3
                            repeatable: false
                            active: overlay.ctrlState === 1
                            locked: overlay.ctrlState === 2
                            onTriggered: overlay.toggleMod("ctrl")
                        }
                    }
                }

                // Subtle divider between Main Keyboard and Numpad
                Rectangle {
                    Layout.fillHeight: true
                    Layout.preferredWidth: 1
                    color: "#293548"
                }

                // ---------- RIGHT ZONE: FULL 4-COLUMN NUMPAD + ARROW MODE (25%) ----------
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 250
                    spacing: 5

                    // Row 0 above Numpad (aligns with Function Row): Calc + Home + End
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredHeight: 78
                        spacing: 5

                        KeyButton {
                            label: "🧮 Calc"
                            variant: "accent"
                            keyWeight: 2.0
                            repeatable: false
                            onTriggered: overlay.triggerCalc()
                        }
                        KeyButton {
                            label: "Home"
                            variant: "func"
                            keyWeight: 1.0
                            repeatable: true
                            onTriggered: overlay.keyTap("HOME", false)
                        }
                        KeyButton {
                            label: "End"
                            variant: "func"
                            keyWeight: 1.0
                            repeatable: true
                            onTriggered: overlay.keyTap("END", false)
                        }
                    }

                    // Rows 1-5: Classic 4x5 Numpad Grid (switches cleanly between Numbers & Arrows)
                    GridLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredHeight: 505
                        columns: 4
                        rows: 5
                        columnSpacing: 5
                        rowSpacing: 5
                        uniformCellWidths: true
                        uniformCellHeights: true

                        // --- Numpad Row 1: NumLock, /, *, - ---
                        KeyButton {
                            Layout.row: 0; Layout.column: 0
                            label: overlay.numLockOn ? "Num" : "Nav"
                            secondaryLabel: overlay.numLockOn ? "Lock" : "←↑↓→"
                            variant: "mod"
                            repeatable: false
                            showLed: true
                            ledOn: overlay.numLockOn
                            ledColor: "#10b981"
                            active: overlay.numLockOn
                            onTriggered: overlay.toggleNumLock()
                        }
                        KeyButton {
                            Layout.row: 0; Layout.column: 1
                            label: "/"
                            variant: "mod"
                            onTriggered: overlay.keyTap("KPSLASH", false)
                        }
                        KeyButton {
                            Layout.row: 0; Layout.column: 2
                            label: "*"
                            variant: "mod"
                            onTriggered: overlay.keyTap("KPASTERISK", false)
                        }
                        KeyButton {
                            Layout.row: 0; Layout.column: 3
                            label: "-"
                            variant: "mod"
                            onTriggered: overlay.keyTap("KPMINUS", false)
                        }

                        // --- Numpad Row 2: 7/Home, 8/Up, 9/PgUp, + (tall) ---
                        KeyButton {
                            Layout.row: 1; Layout.column: 0
                            label: overlay.numLockOn ? "7" : "Home"
                            secondaryLabel: overlay.numLockOn ? "Home" : "7"
                            variant: overlay.numLockOn ? "numpad" : "mod"
                            onTriggered: overlay.keyTap(overlay.numLockOn ? "7" : "HOME", false)
                        }
                        KeyButton {
                            Layout.row: 1; Layout.column: 1
                            label: overlay.numLockOn ? "8" : "↑"
                            secondaryLabel: overlay.numLockOn ? "↑" : "8"
                            variant: overlay.numLockOn ? "numpad" : "arrow"
                            fontScale: overlay.numLockOn ? 1.0 : 1.25
                            onTriggered: overlay.keyTap(overlay.numLockOn ? "8" : "UP", false)
                        }
                        KeyButton {
                            Layout.row: 1; Layout.column: 2
                            label: overlay.numLockOn ? "9" : "PgUp"
                            secondaryLabel: overlay.numLockOn ? "PgUp" : "9"
                            variant: overlay.numLockOn ? "numpad" : "mod"
                            onTriggered: overlay.keyTap(overlay.numLockOn ? "9" : "PAGEUP", false)
                        }
                        KeyButton {
                            Layout.row: 1; Layout.column: 3; Layout.rowSpan: 2
                            label: "+"
                            variant: "mod"
                            fontScale: 1.2
                            onTriggered: overlay.keyTap("KPPLUS", false)
                        }

                        // --- Numpad Row 3: 4/Left, 5, 6/Right ---
                        KeyButton {
                            Layout.row: 2; Layout.column: 0
                            label: overlay.numLockOn ? "4" : "←"
                            secondaryLabel: overlay.numLockOn ? "←" : "4"
                            variant: overlay.numLockOn ? "numpad" : "arrow"
                            fontScale: overlay.numLockOn ? 1.0 : 1.25
                            onTriggered: overlay.keyTap(overlay.numLockOn ? "4" : "LEFT", false)
                        }
                        KeyButton {
                            Layout.row: 2; Layout.column: 1
                            label: overlay.numLockOn ? "5" : "·"
                            secondaryLabel: overlay.numLockOn ? "" : "5"
                            variant: overlay.numLockOn ? "numpad" : "func"
                            repeatable: overlay.numLockOn
                            onTriggered: {
                                if (overlay.numLockOn) {
                                    overlay.keyTap("5", false)
                                } else {
                                    overlay.toggleNumLock()
                                }
                            }
                        }
                        KeyButton {
                            Layout.row: 2; Layout.column: 2
                            label: overlay.numLockOn ? "6" : "→"
                            secondaryLabel: overlay.numLockOn ? "→" : "6"
                            variant: overlay.numLockOn ? "numpad" : "arrow"
                            fontScale: overlay.numLockOn ? 1.0 : 1.25
                            onTriggered: overlay.keyTap(overlay.numLockOn ? "6" : "RIGHT", false)
                        }

                        // --- Numpad Row 4: 1/End, 2/Down, 3/PgDn, Enter (tall) ---
                        KeyButton {
                            Layout.row: 3; Layout.column: 0
                            label: overlay.numLockOn ? "1" : "End"
                            secondaryLabel: overlay.numLockOn ? "End" : "1"
                            variant: overlay.numLockOn ? "numpad" : "mod"
                            onTriggered: overlay.keyTap(overlay.numLockOn ? "1" : "END", false)
                        }
                        KeyButton {
                            Layout.row: 3; Layout.column: 1
                            label: overlay.numLockOn ? "2" : "↓"
                            secondaryLabel: overlay.numLockOn ? "↓" : "2"
                            variant: overlay.numLockOn ? "numpad" : "arrow"
                            fontScale: overlay.numLockOn ? 1.0 : 1.25
                            onTriggered: overlay.keyTap(overlay.numLockOn ? "2" : "DOWN", false)
                        }
                        KeyButton {
                            Layout.row: 3; Layout.column: 2
                            label: overlay.numLockOn ? "3" : "PgDn"
                            secondaryLabel: overlay.numLockOn ? "PgDn" : "3"
                            variant: overlay.numLockOn ? "numpad" : "mod"
                            onTriggered: overlay.keyTap(overlay.numLockOn ? "3" : "PAGEDOWN", false)
                        }
                        KeyButton {
                            Layout.row: 3; Layout.column: 3; Layout.rowSpan: 2
                            label: "↵"
                            variant: "accent"
                            fontScale: 1.25
                            onTriggered: overlay.keyTap("KPENTER", false)
                        }

                        // --- Numpad Row 5: 0/Ins (wide), ./Del ---
                        KeyButton {
                            Layout.row: 4; Layout.column: 0; Layout.columnSpan: 2
                            label: overlay.numLockOn ? "0" : "Ins"
                            secondaryLabel: overlay.numLockOn ? "Ins" : "0"
                            variant: overlay.numLockOn ? "numpad" : "mod"
                            onTriggered: overlay.keyTap(overlay.numLockOn ? "0" : "INSERT", false)
                        }
                        KeyButton {
                            Layout.row: 4; Layout.column: 2
                            label: overlay.numLockOn ? "." : "Del"
                            secondaryLabel: overlay.numLockOn ? "Del" : "."
                            variant: overlay.numLockOn ? "numpad" : "mod"
                            onTriggered: overlay.keyTap(overlay.numLockOn ? "DOT" : "DELETE", false)
                        }
                    }
                }
            }
        }
    }
}
