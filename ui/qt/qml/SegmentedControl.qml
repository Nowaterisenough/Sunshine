import QtQuick
import QtQuick.Controls

Rectangle {
    id: control
    property var model: []
    property int currentIndex: 0
    property bool large: false
    readonly property bool spacious: large && Window.width >= 860
    signal activated(int index)
    implicitWidth: items.implicitWidth + 10
    implicitHeight: large ? 42 : 38
    radius: height / 2
    color: Theme.fill
    border.color: Theme.border
    opacity: enabled ? 1 : 0.45
    Row {
        id: items
        anchors.centerIn: parent
        Repeater {
            model: control.model
            delegate: AbstractButton {
                id: segment
                required property string modelData
                required property int index
                width: caption.implicitWidth + (control.spacious ? 40 : 22)
                height: control.large ? 32 : 28
                hoverEnabled: true
                Accessible.name: modelData
                onClicked: control.activated(index)
                contentItem: PanelText {
                    id: caption
                    text: segment.modelData
                    color: control.currentIndex === segment.index || segment.hovered ? Theme.text : Theme.muted
                    font.pixelSize: control.large ? 14 : 13
                    font.weight: control.currentIndex === segment.index ? Font.Medium : Font.Normal
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    scale: segment.down ? 0.96 : 1
                    transformOrigin: Item.Center
                    Behavior on scale {
                        NumberAnimation {
                            duration: Theme.motion ? 140 : 0
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: [0.2, 0.8, 0.2, 1, 1, 1]
                        }
                    }
                }
                background: Rectangle { radius: height / 2; color: control.currentIndex === segment.index ? Theme.selected : "transparent"; border.color: segment.visualFocus ? Theme.accent : "transparent" }
            }
        }
    }
}
