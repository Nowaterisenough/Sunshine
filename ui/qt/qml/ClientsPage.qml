import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ColumnLayout {
    id: page
    required property var host
    required property var dialogs
    spacing: Theme.cardSpacing
    RowLayout {
        Layout.fillWidth: true
        PanelText { text: qsTr("已配对设备（%1）").arg(host.clients.length); color: Theme.text; font.pixelSize: 18; font.weight: Font.DemiBold; Layout.fillWidth: true }
        PanelButton { text: qsTr("配对设备"); symbol: "add"; primary: true; enabled: host.connected && !host.busy; onClicked: page.dialogs.startPairing() }
    }
    SettingGroup {
        SettingCard { grouped: true; last: true; visible: host.clients.length === 0; title: qsTr("暂无已配对设备"); description: qsTr("完成一次 PIN 配对后，设备会出现在这里。") }
        Repeater {
            model: host.clients
            delegate: SettingCard {
                id: row
                required property var modelData
                required property int index
                grouped: true; last: index === host.clients.length - 1; minimumHeight: Theme.cardHeight; prominent: true
                title: modelData.name || qsTr("未命名设备")
                readonly property bool live: page.dialogs.isStreaming(modelData)
                description: live ? qsTr("● 正在串流") : modelData.enabled === false ? qsTr("● 已停用") : qsTr("● 已配对 · 允许连接")
                descriptionColor: live ? Theme.success : Theme.muted
                symbol: "clients"
                PanelButton { text: qsTr("重命名"); subtle: true; enabled: host.connected && !host.busy; onClicked: page.dialogs.edit(modelData) }
                PanelButton { text: qsTr("取消配对"); subtle: true; enabled: host.connected && !host.busy; onClicked: page.dialogs.requestConfirmation(modelData, true) }
                Toggle {
                    checked: row.modelData.enabled !== false
                    enabled: host.connected && !host.busy
                    Accessible.name: qsTr("允许 %1 连接").arg(row.modelData.name)
                    onClicked: {
                        checked = Qt.binding(function() { return row.modelData.enabled !== false })
                        page.dialogs.toggleAccess(row.modelData)
                    }
                }
            }
        }
    }
}
