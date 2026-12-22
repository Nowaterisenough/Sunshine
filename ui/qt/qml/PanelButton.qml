import QtQuick
import QtQuick.Controls

Button {
    id: control
    property bool primary: false
    property bool destructive: false
    property bool subtle: false
    property bool overImage: false
    property string symbol: ""
    readonly property bool lightButton: Theme.dark || overImage
    readonly property color ink: primary && destructive ? "#220301"
                                        : primary ? (lightButton ? "#131a24" : "white")
                                        : overImage ? "white" : destructive ? Theme.danger
                                        : subtle && !hovered ? Theme.secondary : Theme.text
    implicitHeight: subtle ? 32 : 42
    implicitWidth: text ? contentItem.implicitWidth + (subtle ? 20 : 40) : implicitHeight
    padding: 0
    hoverEnabled: true
    opacity: enabled ? 1 : 0.36
    font.pixelSize: 14
    font.weight: subtle ? (destructive ? Font.Normal : Font.Medium) : Font.DemiBold
    scale: down && Theme.motion ? 0.946 : 1
    Behavior on scale { NumberAnimation { duration: Theme.motion ? (control.down ? 100 : 320) : 0; easing.type: Easing.OutBack; easing.overshoot: 0.85 } }
    contentItem: Item {
        implicitWidth: contents.implicitWidth
        implicitHeight: contents.implicitHeight
        Row {
            id: contents
            anchors.centerIn: parent
            spacing: control.subtle ? 5 : 8
            LineIcon {
                visible: control.symbol !== ""; name: control.symbol
                width: control.subtle ? 16 : 18; height: width
                anchors.verticalCenter: parent.verticalCenter; ink: control.ink
            }
            PanelText { visible: text !== ""; text: control.text; font: control.font; color: control.ink }
        }
    }
    background: Rectangle {
        radius: height / 2
        color: {
            if (control.primary && control.destructive) return control.hovered ? "#ff8984" : "#ff655f"
            if (control.primary) {
                if (control.lightButton) return control.hovered ? "#e3f0ff" : "#f7faff"
                return control.hovered ? "#2e4661" : "#182b42"
            }
            if (control.overImage) return control.hovered ? "#d036495b" : "#dc283b49"
            if (control.hovered || control.down) return Theme.hover
            return control.subtle ? "transparent" : Theme.fill
        }
        border.color: control.visualFocus ? Theme.accent : control.subtle || control.primary ? "transparent"
                                      : control.overImage ? "#36ffffff" : Theme.border
        Behavior on color { enabled: control.visible && Theme.motion; ColorAnimation { duration: 160 } }
    }
}
