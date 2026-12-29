import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    id: configPage

    property alias cfg_keyboardHeight: heightSpin.value
    property alias cfg_opacityPercent: opacitySpin.value
    property alias cfg_dockMode: dockCheck.checked
    property alias cfg_defaultNumLock: numLockCheck.checked
    property alias cfg_screenshotCmd: screenshotField.text
    property alias cfg_daemonPort: portSpin.value

    Kirigami.FormLayout {
        Controls.SpinBox {
            id: heightSpin
            Kirigami.FormData.label: "Keyboard height (px):"
            from: 240
            to: 560
            stepSize: 10
        }

        Controls.SpinBox {
            id: opacitySpin
            Kirigami.FormData.label: "Background opacity (%):"
            from: 65
            to: 100
            stepSize: 5
        }

        Controls.CheckBox {
            id: dockCheck
            Kirigami.FormData.label: "Window placement:"
            text: "Dock mode (push maximized windows above keyboard)"
        }

        Controls.CheckBox {
            id: numLockCheck
            Kirigami.FormData.label: "Startup Numpad mode:"
            text: "Start with NumLock ON (numbers); uncheck for Arrows/Nav"
        }

        Controls.TextField {
            id: screenshotField
            Kirigami.FormData.label: "Screenshot command:"
            placeholderText: "spectacle"
            Layout.fillWidth: true
        }

        Controls.Label {
            text: "Examples: spectacle (GUI options), spectacle -r (region), spectacle -f (fullscreen)"
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            opacity: 0.7
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }

        Controls.SpinBox {
            id: portSpin
            Kirigami.FormData.label: "Local helper port:"
            from: 1024
            to: 65535
        }
    }
}
