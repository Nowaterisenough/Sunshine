import QtQuick
import QtQuick.Controls

AbstractButton {
    id: tile
    required property var application
    required property var host
    signal editRequested()
    implicitHeight: Math.min(170, Math.round(width / 1.78))
    hoverEnabled: true
    text: application.name || qsTr("未命名应用")
    Accessible.name: qsTr("编辑 %1").arg(text)
    ToolTip.visible: hovered
    ToolTip.delay: 650
    ToolTip.text: text + "\n" + (application.cmd || qsTr("桌面串流")) + (application["working-dir"] ? "\n" + application["working-dir"] : "")
    onClicked: editRequested()
    scale: down ? 0.97 : hovered && Theme.motion ? 1.025 : 1
    Behavior on scale { NumberAnimation { duration: Theme.motion ? 210 : 0; easing.type: Easing.OutCubic } }
    background: CoverArt { host: tile.host; application: tile.application }
    contentItem: Item {
        PanelText {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 12 }
            color: "white"; font.weight: Font.DemiBold; elide: Text.ElideRight
            text: tile.text
        }
        Rectangle {
            anchors.fill: parent; radius: 16; color: "transparent"
            border.color: tile.visualFocus ? Theme.accent : tile.hovered ? "#77ffffff" : "transparent"
        }
    }
}
