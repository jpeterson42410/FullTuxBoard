pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import org.kde.plasma.plasmoid
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as Plasma5Support

PlasmoidItem {
    id: root

    property bool keyboardOpen: false
    property bool numLockOn: Plasmoid.configuration.defaultNumLock !== undefined ? Plasmoid.configuration.defaultNumLock : true
    property bool fnOn: false
    property bool capsOn: false
    property int shiftState: 0   // 0=off, 1=armed (one-shot), 2=locked
    property int ctrlState: 0
    property int altState: 0
    property int metaState: 0

    property bool backendOnline: false
    property string backendMode: "starting"
    property string backendError: ""
    property string pasteStatus: ""
    property int autoSeq: 0
    property bool autoPollRunning: false

    readonly property string expectedDaemonVersion: "1.1.0"
    readonly property int daemonPort: Plasmoid.configuration.daemonPort || 47291
    readonly property string daemonUrl: "http://127.0.0.1:" + daemonPort
    readonly property string helperScriptPath: decodeURIComponent(String(Qt.resolvedUrl("../scripts/fullboard-uinput.py")).replace(/^file:\/\//, ""))

    // Hidden TextEdit for reliable Wayland QClipboard access inside plasmashell
    TextEdit {
        id: clipBridge
        visible: false
    }

    function readClipboardText() {
        clipBridge.text = ""
        clipBridge.paste()
        return clipBridge.text || ""
    }

    // Clicking the panel icon directly toggles the Wayland overlay instead of opening a Plasma popup
    activationTogglesExpanded: false
    switchWidth: Kirigami.Units.gridUnit * 10
    switchHeight: Kirigami.Units.gridUnit * 8

    Plasma5Support.DataSource {
        id: executable
        engine: "executable"
        connectedSources: []
        onNewData: function(sourceName, data) {
            disconnectSource(sourceName)
        }
    }

    function launchHelperDaemon() {
        var safePath = root.helperScriptPath.replace(/'/g, "'\\''")
        var cmd = "python3 '" + safePath + "' --port " + root.daemonPort + " --daemon"
        executable.connectSource(cmd)
        healthRetryTimer.restart()
    }

    function checkHealth(autoLaunch) {
        var xhr = new XMLHttpRequest()
        xhr.open("GET", root.daemonUrl + "/health")
        xhr.timeout = 800
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE) return
            if (xhr.status === 200) {
                try {
                    const res = JSON.parse(xhr.responseText)
                    if (res.version !== root.expectedDaemonVersion) {
                        // Hot-upgrade an older running daemon automatically
                        postJson("/shutdown", {})
                        upgradeRestartTimer.restart()
                        return
                    }
                    root.backendOnline = !!res.ok
                    root.backendMode = res.backend || "none"
                    root.backendError = res.error || ""
                    return
                } catch (e) {}
            }
            root.backendOnline = false
            root.backendMode = "offline"
            if (autoLaunch) {
                launchHelperDaemon()
            }
        }
        xhr.send()
    }

    function postJson(path, payload) {
        var xhr = new XMLHttpRequest()
        xhr.open("POST", root.daemonUrl + path)
        xhr.setRequestHeader("Content-Type", "application/json")
        xhr.setRequestHeader("X-FullBoard", "1")
        xhr.timeout = 1200
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE) return
            if (xhr.status !== 200) {
                root.backendOnline = false
                root.backendMode = "offline"
                launchHelperDaemon()
            }
        }
        xhr.send(JSON.stringify(payload))
    }

    function clearOneShotModifiers() {
        if (root.shiftState === 1) root.shiftState = 0
        if (root.ctrlState === 1) root.ctrlState = 0
        if (root.altState === 1) root.altState = 0
        if (root.metaState === 1) root.metaState = 0
    }

    function toggleMod(modName) {
        if (modName === "shift") {
            root.shiftState = (root.shiftState + 1) % 3
        } else if (modName === "ctrl") {
            root.ctrlState = (root.ctrlState + 1) % 3
        } else if (modName === "alt") {
            root.altState = (root.altState + 1) % 3
        } else if (modName === "meta") {
            // Super tap when no other key follows? Keep sticky: off -> armed -> locked -> off
            root.metaState = (root.metaState + 1) % 3
        }
    }

    function sendKeyTap(code, isLetter) {
        if (!root.backendOnline) {
            launchHelperDaemon()
        }
        var mods = []
        var effectiveShift = isLetter ? ((root.shiftState > 0) !== root.capsOn) : (root.shiftState > 0)
        if (effectiveShift) mods.push("LEFTSHIFT")
        if (root.ctrlState > 0) mods.push("LEFTCTRL")
        if (root.altState > 0) mods.push("LEFTALT")
        if (root.metaState > 0) mods.push("LEFTMETA")

        postJson("/key", {
            action: "tap",
            code: code,
            mods: mods
        })

        clearOneShotModifiers()
    }

    function sendChord(code, mods) {
        if (!root.backendOnline) {
            launchHelperDaemon()
        }
        postJson("/key", {
            action: "tap",
            code: code,
            mods: mods
        })
        clearOneShotModifiers()
    }

    function showPasteStatus(label) {
        root.pasteStatus = label
        pasteStatusTimer.restart()
    }

    function performCopy() {
        if (root.shiftState > 0) {
            sendChord("C", ["LEFTCTRL", "LEFTSHIFT"])
        } else {
            sendChord("C", ["LEFTCTRL"])
        }
    }

    function performPaste() {
        if (!root.backendOnline) {
            launchHelperDaemon()
        }
        // Holding/arming Shift + Paste sends Ctrl+Shift+V directly (native terminal paste)
        if (root.shiftState > 0) {
            sendChord("V", ["LEFTCTRL", "LEFTSHIFT"])
            showPasteStatus("Pasted")
            return
        }

        const clipText = readClipboardText()
        const xhr = new XMLHttpRequest()
        xhr.open("POST", root.daemonUrl + "/paste")
        xhr.setRequestHeader("Content-Type", "application/json")
        xhr.setRequestHeader("X-FullBoard", "1")
        xhr.timeout = 2000
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE) return
            if (xhr.status === 200) {
                try {
                    const res = JSON.parse(xhr.responseText)
                    if (res.mode === "empty") {
                        showPasteStatus("Empty")
                    } else {
                        showPasteStatus("Pasted")
                    }
                    return
                } catch (e) {}
                showPasteStatus("Pasted")
            } else {
                // Fallback if daemon is still restarting
                sendChord("V", ["LEFTCTRL"])
            }
        }
        xhr.send(JSON.stringify({ text: clipText }))
        clearOneShotModifiers()
    }

    function launchCalc() {
        executable.connectSource("bash -c '(kcalc || qalculate-qt || gnome-calculator || galculator) >/dev/null 2>&1 &'")
    }

    function launchApp(actionName) {
        if (actionName === "search") {
            executable.connectSource("bash -c '(krunner || qdbus6 org.kde.krunner /App display) >/dev/null 2>&1 &'")
        } else if (actionName === "browser") {
            executable.connectSource("bash -c '(firefox || chromium || google-chrome) >/dev/null 2>&1 &'")
        } else if (actionName === "files") {
            executable.connectSource("bash -c '(dolphin || xdg-open \"$HOME\") >/dev/null 2>&1 &'")
        } else if (actionName === "lock") {
            root.keyboardOpen = false
            executable.connectSource("bash -c 'loginctl lock-session >/dev/null 2>&1 &'")
        }
    }

    function setKeyboardVisible(nextOpen) {
        if (root.keyboardOpen === nextOpen) return
        root.keyboardOpen = nextOpen
        if (root.keyboardOpen) {
            checkHealth(true)
        } else {
            root.shiftState = 0
            root.ctrlState = 0
            root.altState = 0
            root.metaState = 0
            if (root.backendOnline) {
                postJson("/key", { action: "release_all" })
            }
        }
    }

    function toggleKeyboard() {
        setKeyboardVisible(!root.keyboardOpen)
    }

    function startAutoPoll() {
        if (root.autoPollRunning) return
        root.autoPollRunning = true
        var xhr = new XMLHttpRequest()
        xhr.open("GET", root.daemonUrl + "/auto?since=" + root.autoSeq)
        xhr.timeout = 24000
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE) return
            root.autoPollRunning = false
            if (xhr.status === 200) {
                try {
                    const res = JSON.parse(xhr.responseText)
                    if (typeof res.seq === "number" && res.seq > root.autoSeq) {
                        root.autoSeq = res.seq
                        root.setKeyboardVisible(!!res.show)
                    }
                } catch (e) {}
                autoPollRetryTimer.interval = 60
                autoPollRetryTimer.restart()
            } else {
                autoPollRetryTimer.interval = 1500
                autoPollRetryTimer.restart()
            }
        }
        xhr.ontimeout = function() {
            root.autoPollRunning = false
            autoPollRetryTimer.interval = 120
            autoPollRetryTimer.restart()
        }
        xhr.onerror = function() {
            root.autoPollRunning = false
            autoPollRetryTimer.interval = 1500
            autoPollRetryTimer.restart()
        }
        xhr.send()
    }

    function triggerScreenshot() {
        // Hide keyboard first so it does not appear in the capture
        root.keyboardOpen = false
        var cmd = (Plasmoid.configuration.screenshotCmd || "spectacle").trim()
        if (cmd.length === 0) cmd = "spectacle"
        if (root.backendOnline) {
            postJson("/action", {
                action: "screenshot",
                cmd: cmd,
                delay_ms: 260
            })
        } else {
            // Fallback directly via Plasma executable datasource
            executable.connectSource("bash -c 'sleep 0.26 && " + cmd + " >/dev/null 2>&1 &'")
        }
    }

    Timer {
        id: healthRetryTimer
        interval: 450
        repeat: false
        onTriggered: root.checkHealth(false)
    }

    Timer {
        id: upgradeRestartTimer
        interval: 350
        repeat: false
        onTriggered: root.launchHelperDaemon()
    }

    Timer {
        id: pasteStatusTimer
        interval: 1200
        repeat: false
        onTriggered: root.pasteStatus = ""
    }

    Timer {
        id: periodicHealthTimer
        interval: root.keyboardOpen ? 5000 : 30000
        running: true
        repeat: true
        onTriggered: root.checkHealth(root.keyboardOpen)
    }

    Timer {
        id: autoPollRetryTimer
        interval: 250
        repeat: false
        onTriggered: root.startAutoPoll()
    }

    Component.onCompleted: {
        checkHealth(true)
        autoPollRetryTimer.restart()
    }

    // ==================== WAYLAND LAYER-SHELL OVERLAY ====================
    KeyboardOverlay {
        id: keyboardWindow
        visible: root.keyboardOpen
        targetHeight: Plasmoid.configuration.keyboardHeight || 360
        opacityPercent: Plasmoid.configuration.opacityPercent || 95
        dockMode: Plasmoid.configuration.dockMode !== undefined ? Plasmoid.configuration.dockMode : true
        numLockOn: root.numLockOn
        fnOn: root.fnOn
        capsOn: root.capsOn
        shiftState: root.shiftState
        ctrlState: root.ctrlState
        altState: root.altState
        metaState: root.metaState
        backendOnline: root.backendOnline
        backendMode: root.backendMode
        backendError: root.backendError
        pasteStatus: root.pasteStatus

        onKeyTap: function(code, isLetter) {
            root.sendKeyTap(code, isLetter)
        }
        onToggleMod: function(modName) {
            root.toggleMod(modName)
        }
        onToggleCaps: {
            root.capsOn = !root.capsOn
        }
        onToggleNumLock: {
            root.numLockOn = !root.numLockOn
        }
        onToggleFn: {
            root.fnOn = !root.fnOn
        }
        onTriggerApp: function(actionName) {
            root.launchApp(actionName)
        }
        onTriggerScreenshot: {
            root.triggerScreenshot()
        }
        onTriggerCopy: {
            root.performCopy()
        }
        onTriggerPaste: {
            root.performPaste()
        }
        onTriggerCalc: {
            root.launchCalc()
        }
        onHideRequested: {
            root.toggleKeyboard()
        }
        onChangeHeight: function(newHeight) {
            Plasmoid.configuration.keyboardHeight = newHeight
        }
        onToggleDockMode: {
            Plasmoid.configuration.dockMode = !Plasmoid.configuration.dockMode
        }
        onRetryBackend: {
            root.launchHelperDaemon()
        }
    }

    // ==================== PANEL ICON (COMPACT) ====================
    compactRepresentation: Item {
        Layout.minimumWidth: Kirigami.Units.iconSizes.smallMedium
        Layout.minimumHeight: Kirigami.Units.iconSizes.smallMedium

        Rectangle {
            anchors.fill: parent
            anchors.margins: 2
            radius: 6
            color: root.keyboardOpen ? Qt.rgba(0.055, 0.647, 0.914, 0.25) : "transparent"
            border.width: root.keyboardOpen ? 2 : 0
            border.color: "#38bdf8"
        }

        Image {
            anchors.centerIn: parent
            width: Math.min(parent.width, parent.height) * 0.84
            height: width
            source: Qt.resolvedUrl("../images/fullboard.svg")
            smooth: true
            mipmap: true
        }

        // Small active indicator bar at bottom
        Rectangle {
            visible: root.keyboardOpen
            width: parent.width * 0.55
            height: 3
            radius: 1.5
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            color: "#10b981"
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            onClicked: root.toggleKeyboard()
        }
    }

    // ==================== DESKTOP TILE (FULL REPRESENTATION) ====================
    fullRepresentation: Item {
        Layout.minimumWidth: Kirigami.Units.gridUnit * 13
        Layout.minimumHeight: Kirigami.Units.gridUnit * 9
        Layout.preferredWidth: Kirigami.Units.gridUnit * 15
        Layout.preferredHeight: Kirigami.Units.gridUnit * 10

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Kirigami.Units.largeSpacing
            spacing: Kirigami.Units.smallSpacing

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Image {
                    source: Qt.resolvedUrl("../images/fullboard.svg")
                    Layout.preferredWidth: 28
                    Layout.preferredHeight: 28
                    smooth: true
                }

                ColumnLayout {
                    spacing: 1
                    Layout.fillWidth: true
                    Controls.Label {
                        text: "FullTuxBoard"
                        font.bold: true
                    }
                    Controls.Label {
                        text: root.backendOnline
                              ? ("Ready (" + root.backendMode + ")")
                              : "Helper offline"
                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                        opacity: 0.75
                    }
                }
            }

            Controls.Button {
                Layout.fillWidth: true
                highlighted: true
                text: root.keyboardOpen ? "Hide FullTuxBoard Keyboard" : "Open FullTuxBoard Keyboard"
                icon.name: "input-keyboard"
                onClicked: root.toggleKeyboard()
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Controls.Button {
                    Layout.fillWidth: true
                    text: root.numLockOn ? "NumLock: ON" : "NumLock: Arrows"
                    onClicked: root.numLockOn = !root.numLockOn
                }

                Controls.Button {
                    Layout.fillWidth: true
                    text: "Screenshot"
                    icon.name: "spectacle"
                    onClicked: root.triggerScreenshot()
                }
            }
        }
    }
}
