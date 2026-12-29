import QtQuick
import QtQuick.Layouts

Item {
    id: btn

    property string label: ""
    property string secondaryLabel: ""
    property url iconSource: ""
    property bool showLabelWithIcon: false
    property string variant: "normal" // normal | mod | func | accent | arrow | numpad | shot | danger
    property bool active: false       // armed (one-shot) or toggled ON
    property bool locked: false       // double-tap locked modifier
    property bool showLed: false
    property bool ledOn: false
    property color ledColor: "#10b981"
    property bool repeatable: true
    property real keyWeight: 1.0
    property real fontScale: 1.0

    signal triggered()
    signal pressedDown()

    Layout.fillWidth: true
    Layout.fillHeight: true
    Layout.minimumWidth: 16
    Layout.minimumHeight: 20
    Layout.preferredWidth: Math.round(keyWeight * 100)

    readonly property bool isDown: touchArea.pressed

    readonly property color baseColor: {
        if (locked) return "#0284c7"
        if (active) {
            if (variant === "arrow") return "#0d9488"
            return "#0369a1"
        }
        switch (variant) {
        case "accent": return "#0284c7"
        case "shot":   return "#0f766e"
        case "arrow":  return "#164e63"
        case "mod":    return "#1f2633"
        case "func":   return "#1b212d"
        case "numpad": return "#252e3d"
        case "danger": return "#7f1d1d"
        default:       return "#293242"
        }
    }

    readonly property color hoverColor: {
        if (locked) return "#0ea5e9"
        if (active) return "#0284c7"
        switch (variant) {
        case "accent": return "#0ea5e9"
        case "shot":   return "#14b8a6"
        case "arrow":  return "#0e7490"
        case "danger": return "#991b1b"
        default:       return "#344054"
        }
    }

    readonly property color borderColor: {
        if (isDown) return "#38bdf8"
        if (locked) return "#7dd3fc"
        if (active) return "#38bdf8"
        if (variant === "arrow") return "#22d3ee"
        if (variant === "shot") return "#2dd4bf"
        if (variant === "accent") return "#38bdf8"
        return "#3b475c"
    }

    Rectangle {
        id: cap
        anchors.fill: parent
        radius: Math.min(8, Math.max(5, height * 0.16))
        color: btn.isDown ? "#38bdf8" : (touchArea.containsMouse ? btn.hoverColor : btn.baseColor)
        border.width: (btn.isDown || btn.active || btn.locked || btn.variant === "arrow") ? 2 : 1
        border.color: btn.borderColor
        scale: btn.isDown ? 0.96 : 1.0

        Behavior on scale {
            NumberAnimation { duration: 45; easing.type: Easing.OutQuad }
        }

        // Subtle top bevel highlight for tactile depth
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.leftMargin: 3
            anchors.rightMargin: 3
            anchors.topMargin: 1
            height: 1
            color: "#ffffff"
            opacity: btn.isDown ? 0.0 : 0.10
        }

        // Optional LED status indicator (CapsLock, NumLock, Locked modifiers)
        Rectangle {
            visible: btn.showLed || btn.locked
            width: 7
            height: 7
            radius: 3.5
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.topMargin: 5
            anchors.leftMargin: 6
            color: (btn.ledOn || btn.locked) ? btn.ledColor : "#475569"
            border.width: (btn.ledOn || btn.locked) ? 1 : 0
            border.color: "#ffffff"
        }

        // Secondary corner legend (shifted symbol or alternate numpad/arrow legend)
        Text {
            visible: btn.secondaryLabel.length > 0 && parent.height >= 34
            text: btn.secondaryLabel
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.topMargin: 3
            anchors.rightMargin: 6
            color: btn.isDown ? "#0f172a" : "#94a3b8"
            font.pixelSize: Math.max(9, Math.min(12, Math.round(parent.height * 0.22)))
            font.weight: Font.Medium
        }

        // Primary keycap label (text-only OR icon + optional label)
        Row {
            visible: btn.iconSource.toString().length > 0
            anchors.centerIn: parent
            spacing: 4

            Image {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(18, Math.min(30, Math.round(cap.height * 0.62)))
                height: width
                source: btn.iconSource
                smooth: true
                mipmap: true
            }

            Text {
                visible: btn.showLabelWithIcon && btn.label.length > 0 && cap.width >= 66
                anchors.verticalCenter: parent.verticalCenter
                text: btn.label
                color: btn.isDown ? "#0b1120" : "#f1f5f9"
                font.pixelSize: Math.max(10, Math.min(14, Math.round(cap.height * 0.27)))
                font.weight: Font.Medium
            }
        }

        Text {
            visible: btn.iconSource.toString().length === 0
            anchors.centerIn: parent
            anchors.verticalCenterOffset: (btn.secondaryLabel.length > 0 && parent.height >= 40) ? 4 : 0
            width: parent.width - 8
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            text: btn.label
            color: btn.isDown ? "#0b1120" : "#f1f5f9"
            font.pixelSize: {
                var base = Math.max(11, Math.min(20, Math.round(parent.height * 0.36)))
                if (btn.label.length >= 4) base = Math.min(base, Math.max(10, Math.round(parent.height * 0.27)))
                if (btn.label.length >= 7) base = Math.min(base, Math.max(10, Math.round(parent.height * 0.24)))
                return Math.round(base * btn.fontScale)
            }
            font.weight: (btn.variant === "arrow" || btn.variant === "accent" || btn.variant === "shot" || btn.label.length === 1)
                         ? Font.DemiBold : Font.Medium
        }
    }

    Timer {
        id: repeatDelay
        interval: 400
        repeat: false
        onTriggered: repeatTick.start()
    }

    Timer {
        id: repeatTick
        interval: 58
        repeat: true
        onTriggered: btn.triggered()
    }

    MouseArea {
        id: touchArea
        anchors.fill: parent
        hoverEnabled: true
        preventStealing: true

        onPressed: function(mouse) {
            mouse.accepted = true
            btn.pressedDown()
            btn.triggered()
            if (btn.repeatable) {
                repeatDelay.restart()
            }
        }

        onReleased: {
            repeatDelay.stop()
            repeatTick.stop()
        }

        onCanceled: {
            repeatDelay.stop()
            repeatTick.stop()
        }
    }
}
