import QtQuick
import QtQuick.Controls

AbstractButton {
    id: tile
    required property var application
    required property var host
    signal editRequested()
    readonly property bool compact: Window.height <= 720
    implicitHeight: Math.floor(Math.min(compact ? 120 : 170, width / (compact ? 1.78 : 1.72)))
    hoverEnabled: true
    text: application.name || qsTr("未命名应用")
    Accessible.name: qsTr("编辑 %1").arg(text)
    ToolTip.visible: hovered
    ToolTip.delay: 650
    ToolTip.text: text + "\n" + (application.cmd || qsTr("桌面串流")) + (application["working-dir"] ? "\n" + application["working-dir"] : "")
    onClicked: editRequested()
    scale: down && Theme.motion ? 0.946 : 1
    transform: Translate {
        y: tile.hovered && Theme.motion ? -3 : 0
        Behavior on y { NumberAnimation { duration: Theme.motion ? 350 : 0; easing.type: Easing.OutCubic } }
    }
    Behavior on scale { NumberAnimation { duration: Theme.motion ? 210 : 0; easing.type: Easing.OutCubic } }
    background: CoverArt { id: cover; host: tile.host; application: tile.application; zoom: tile.hovered }
    contentItem: Item {
        PanelText {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: tile.compact ? 12 : 15; bottomMargin: tile.compact ? 11 : 14; rightMargin: 10 }
            color: "white"; font.family: Theme.latinFamily; font.letterSpacing: -0.28; font.pixelSize: tile.compact ? 14 : 15; font.weight: Font.DemiBold; elide: Text.ElideRight
            text: tile.text
        }
        Rectangle {
            anchors { top: parent.top; right: parent.right; margins: 10 }
            width: 30; height: 30; radius: 15; color: "#ad1a2026"; border.color: "#2effffff"
            opacity: tile.hovered || tile.visualFocus ? 1 : 0
            scale: Theme.motion ? 0.72 + 0.28 * opacity : 1
            Behavior on opacity { NumberAnimation { duration: Theme.motion ? 180 : 0 } }
            LineIcon { anchors.centerIn: parent; width: 15; height: 15; name: "pencil"; ink: "white" }
        }
        Rectangle {
            anchors.fill: parent; radius: cover.radius; color: "transparent"
            border.color: tile.visualFocus ? Theme.accent : "transparent"
        }
    }
}
