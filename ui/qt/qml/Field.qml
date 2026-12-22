import QtQuick
import QtQuick.Controls

TextField {
    id: control
    property bool searchable: false
    property bool inDialog: false
    Shortcut {
        sequences: [StandardKey.Find]
        enabled: control.searchable && control.visible && control.enabled
        onActivated: { control.forceActiveFocus(); control.selectAll() }
    }
    implicitHeight: searchable ? 42 : inDialog ? 44 : Theme.controlHeight
    implicitWidth: 200
    color: Theme.text
    placeholderTextColor: Theme.muted
    font.pixelSize: inDialog || searchable ? 15 : 14
    font.family: inDialog ? Theme.latinFamily : Theme.fontFamily
    selectByMouse: true
    leftPadding: searchable ? 38 : 12
    rightPadding: 10
    background: Rectangle {
        color: control.inDialog ? Theme.fieldFill : Theme.fill
        radius: control.searchable ? height / 2 : 12
        LineIcon {
            visible: control.searchable; name: "search"; ink: Theme.muted
            x: 13; anchors.verticalCenter: parent.verticalCenter; width: 16; height: 16
        }
        border.color: control.activeFocus ? Theme.accent : Theme.border
        Rectangle {
            visible: control.inDialog && control.activeFocus
            anchors.fill: parent; anchors.margins: -5; radius: parent.radius + 5
            color: "transparent"; border.width: 3; border.color: "#75b9ff"
        }
    }
}
