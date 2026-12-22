import QtQuick
import QtQuick.Controls

Button {
    id: control
    property bool primary: false
    property bool destructive: false
    property bool subtle: false
    property bool overImage: false
    property string symbol: ""
    readonly property color ink: primary ? (Theme.dark || overImage ? "#131d2b" : "white")
                                        : overImage ? "white" : destructive ? Theme.danger : subtle ? Theme.secondary : Theme.text
    implicitHeight: Theme.controlHeight
    implicitWidth: Math.max(text ? 48 : height, contentItem.implicitWidth + (subtle ? 16 : 28))
    padding: 0
    hoverEnabled: true
    opacity: enabled ? 1 : 0.4
    font.pixelSize: 13
    font.weight: primary ? Font.DemiBold : Font.Medium
    scale: down ? 0.95 : 1
    Behavior on scale { NumberAnimation { duration: Theme.motion ? 200 : 0; easing.type: Easing.OutBack } }
    contentItem: Item {
        implicitWidth: contents.implicitWidth
        implicitHeight: contents.implicitHeight
        Row {
            id: contents
            anchors.centerIn: parent
            spacing: 7
            LineIcon { visible: control.symbol !== ""; name: control.symbol; width: 16; height: 16; anchors.verticalCenter: parent.verticalCenter; ink: control.ink }
            PanelText { visible: text !== ""; text: control.text; font: control.font; color: control.ink }
        }
    }
    background: GlassSurface {
        overImage: control.overImage
        color: control.primary ? (Theme.dark || control.overImage ? "#f8fbff" : "#182b42")
                               : control.subtle ? "transparent" : control.overImage ? "#88435463" : Theme.control
        border.color: control.visualFocus ? Theme.accent : control.subtle ? "transparent" : control.overImage ? "#55ffffff" : Theme.border
        visible: !control.subtle || control.hovered || control.visualFocus
        Rectangle { anchors.fill: parent; radius: parent.radius; color: control.down ? "#25000000" : control.hovered ? Theme.hover : "transparent" }
    }
}
