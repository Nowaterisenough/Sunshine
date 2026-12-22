import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ColumnLayout {
    id: page
    required property var host
    required property var editor
    required property var dialogs
    signal navigate(int page)
    spacing: 12

    component ShelfHeader: RowLayout {
        id: shelf
        required property string label
        required property string action
        required property int destination
        signal add()
        Layout.fillWidth: true; Layout.topMargin: 6
        AbstractButton {
            onClicked: page.navigate(shelf.destination)
            hoverEnabled: true
            Accessible.name: shelf.label
            contentItem: Row {
                spacing: 6
                PanelText { text: shelf.label; color: Theme.text; font.weight: Font.DemiBold; font.pixelSize: 18 }
                LineIcon { name: "right"; width: 16; height: 16; anchors.verticalCenter: parent.verticalCenter; ink: Theme.secondary }
            }
            background: Rectangle { radius: 8; color: parent.hovered || parent.visualFocus ? Theme.hover : "transparent" }
        }
        Item { Layout.fillWidth: true }
        PanelButton { text: shelf.action; symbol: "add"; subtle: true; enabled: page.host.connected && !page.host.busy; onClicked: shelf.add() }
    }
    StreamHero {
        host: page.host
        onNavigate: function(index) { page.navigate(index) }
        onPair: page.dialogs.startPairing()
    }
    ShelfHeader {
        label: qsTr("串流应用"); destination: 1; action: qsTr("添加应用")
        onAdd: page.editor.openEditor(-1)
    }
    Row {
        id: tiles
        Layout.fillWidth: true; spacing: 14
        readonly property int columns: width < 780 ? 4 : 5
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
    Row {
        id: devices
        Layout.fillWidth: true; spacing: 14
        Repeater {
            model: page.host.clients.slice(0, 3)
            delegate: AbstractButton {
                id: device
                required property var modelData
                readonly property string name: modelData.name || qsTr("未命名设备")
                readonly property bool live: page.dialogs.isStreaming(modelData)
                width: (devices.width - devices.spacing * 2) / 3; height: 70
                hoverEnabled: true; enabled: page.host.connected && !page.host.busy
                Accessible.name: name + " · " + status.text
                onClicked: page.dialogs.edit(modelData)
                scale: down ? 0.98 : 1
                Behavior on scale { NumberAnimation { duration: Theme.motion ? 170 : 0; easing.type: Easing.OutBack } }
                background: GlassSurface { radius: 16; highlighted: device.hovered || device.visualFocus }
                contentItem: RowLayout {
                    spacing: 13
                    LineIcon {
                        Layout.leftMargin: 18; Layout.preferredWidth: 30; Layout.preferredHeight: 30
                        name: /ipad|平板/i.test(device.name) ? "tablet" : /book|笔记本/i.test(device.name) ? "laptop" : /phone|手机/i.test(device.name) ? "phone" : "clients"
                    }
                    ColumnLayout {
                        Layout.fillWidth: true; spacing: 2
                        PanelText { Layout.fillWidth: true; text: device.name; elide: Text.ElideRight; color: Theme.text; font.weight: Font.DemiBold }
                        PanelText {
                            id: status
                            text: device.live ? qsTr("● 串流中") : device.modelData.enabled === false ? qsTr("已停用") : qsTr("已配对")
                            font.pixelSize: 12; color: device.live ? Theme.success : Theme.muted
                        }
                    }
                    LineIcon { name: "right"; ink: Theme.muted; Layout.rightMargin: 15; Layout.preferredWidth: 15; Layout.preferredHeight: 15 }
                }
            }
        }
    }
    PanelText { visible: !page.host.clients.length; color: Theme.muted; text: page.host.connected ? qsTr("暂无配对设备") : qsTr("连接主机后查看设备") }
}
