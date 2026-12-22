import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ColumnLayout {
    id: page
    required property var host
    required property var dialogs
    spacing: 24
    RowLayout {
        Layout.fillWidth: true; Layout.topMargin: 14
        PanelText { text: qsTr("已配对设备"); color: Theme.text; font.pixelSize: 20; font.weight: Font.DemiBold; Layout.fillWidth: true }
        PanelButton { text: qsTr("配对设备"); symbol: "add"; primary: true; enabled: host.connected && !host.busy; onClicked: page.dialogs.startPairing() }
    }
    DeviceGrid { host: page.host; dialogs: page.dialogs }
    PanelText {
        visible: !page.host.clients.length
        color: Theme.muted
        text: page.host.connected ? qsTr("暂无配对设备") : qsTr("连接主机后查看设备")
    }
}
