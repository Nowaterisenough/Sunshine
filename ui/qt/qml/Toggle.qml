import QtQuick
import QtQuick.Controls

Switch {
    id: control
    implicitWidth: 46
    implicitHeight: 27
    opacity: enabled ? 1 : 0.45
    indicator: Rectangle {
        anchors.fill: parent; radius: height / 2
        color: control.checked ? "#29c86b" : Theme.dark ? "#30ffffff" : Theme.controlBorder
        border.color: control.activeFocus ? Theme.accent : "transparent"
        Rectangle {
            x: control.checked ? 22 : 3; y: 3; width: 21; height: 21; radius: height / 2
            color: "white"
            Behavior on x { NumberAnimation { duration: Theme.motion ? 200 : 0; easing.type: Easing.OutBack } }
        }
    }
}
