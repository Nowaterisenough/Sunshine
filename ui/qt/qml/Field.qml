import QtQuick
import QtQuick.Controls

TextField {
    id: control
    property bool searchable: false
    Shortcut {
        sequences: [StandardKey.Find]
        enabled: control.searchable && control.visible && control.enabled
        onActivated: { control.forceActiveFocus(); control.selectAll() }
    }
    implicitHeight: Theme.controlHeight
    implicitWidth: 200
    color: Theme.text
    placeholderTextColor: Theme.muted
    font.pixelSize: 13
    selectByMouse: true
    leftPadding: 10
    rightPadding: 10
    background: Rectangle {
        color: Theme.control
        radius: 11
        border.color: control.activeFocus ? Theme.accent : Theme.border
    }
}
