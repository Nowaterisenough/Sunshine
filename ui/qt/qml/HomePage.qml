import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ColumnLayout {
    id: page
    required property var host
    required property var editor
    required property var dialogs
    signal navigate(int page)
    signal showHost()
    readonly property bool compact: Window.height <= 720
    readonly property real gap: Math.max(12, Math.min(20, Window.width * 0.014))
    spacing: compact ? 10 : Math.max(12, Math.min(20, Math.round(Window.height * 0.017)))

    component ShelfHeader: RowLayout {
        id: shelf
        required property string label
        required property string action
        required property int destination
        signal add()
        Layout.fillWidth: true
        Layout.topMargin: (page.compact ? Math.max(16, Math.round(Window.height * 0.03)) : Math.min(40, Math.round(Window.height * 0.035))) - page.spacing
        AbstractButton {
            id: heading
            onClicked: page.navigate(shelf.destination)
            hoverEnabled: true
            Accessible.name: shelf.label
            contentItem: Row {
                spacing: 6
                PanelText { text: shelf.label; color: Theme.text; font.weight: Font.DemiBold; font.letterSpacing: -0.36; bottomPadding: 1; font.pixelSize: page.compact ? 18 : 20 }
                LineIcon {
                    name: "right"; width: 18; height: 18; strokeWidth: 2.4
                    anchors.verticalCenter: parent.verticalCenter; ink: Theme.muted
                    transform: Translate {
                        x: heading.hovered && Theme.motion ? 3 : 0
                        Behavior on x { NumberAnimation { duration: Theme.motion ? 260 : 0; easing.type: Easing.OutCubic } }
                    }
                }
            }
            background: Rectangle { radius: 8; color: parent.visualFocus ? Theme.hover : "transparent" }
        }
        Item { Layout.fillWidth: true }
        PanelButton { Layout.rightMargin: -7; implicitHeight: 33; text: shelf.action; symbol: "add"; subtle: true; enabled: page.host.connected && !page.host.busy; onClicked: shelf.add() }
    }
    StreamHero {
        host: page.host
        onNavigate: function(index) { page.navigate(index) }
        onPair: page.dialogs.startPairing()
        onShowHost: page.showHost()
    }
    ShelfHeader {
        label: qsTr("串流应用"); destination: 1; action: qsTr("添加应用")
        onAdd: page.editor.openEditor(-1)
    }
    Row {
        id: tiles
        Layout.fillWidth: true; spacing: page.gap
        readonly property int columns: width < 720 ? 4 : 5
        Repeater {
            model: page.host.apps.slice(0, tiles.columns)
            delegate: AppTile {
                required property var modelData
                required property int index
                width: (tiles.width - tiles.spacing * (tiles.columns - 1)) / tiles.columns
                application: modelData; host: page.host
                enabled: page.host.connected && !page.host.busy
                onEditRequested: page.editor.openEditor(index)
            }
        }
    }
    PanelText {
        visible: !page.host.apps.length
        color: Theme.muted; text: page.host.connected ? qsTr("暂无串流应用") : qsTr("连接主机后查看应用")
    }
    ShelfHeader {
        label: qsTr("已配对设备"); destination: 2; action: qsTr("配对设备")
        onAdd: page.dialogs.startPairing()
    }
    DeviceGrid { host: page.host; dialogs: page.dialogs; preview: true }
    PanelText { visible: !page.host.clients.length; color: Theme.muted; text: page.host.connected ? qsTr("暂无配对设备") : qsTr("连接主机后查看设备") }
}
