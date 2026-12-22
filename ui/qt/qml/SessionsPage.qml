import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ColumnLayout {
    id: page
    required property var host
    spacing: 14
    required property var dialogs
    signal navigate(int page)
    signal videoSettings()
    StreamHero {
        host: page.host; details: true
        onNavigate: function(index) { page.navigate(index) }
        onPair: page.dialogs.startPairing()
    }
    RowLayout {
        Layout.fillWidth: true
        PanelText { text: qsTr("活动会话（%1）").arg(host.sessions.length); color: Theme.text; font.pixelSize: 18; font.weight: Font.DemiBold; Layout.fillWidth: true }
        PanelButton { text: qsTr("音视频设置"); symbol: "settings"; subtle: true; onClicked: page.videoSettings() }
    }
    SettingGroup {
        SettingCard { grouped: true; last: true; visible: host.sessions.length === 0; title: qsTr("暂无活动会话"); description: qsTr("从 Moonlight 连接后，分辨率、帧率与码率会显示在这里。"); symbol: "sessions" }
        Repeater {
            model: host.sessions
            delegate: SettingCard {
                required property var modelData
                required property int index
                grouped: true; last: index === host.sessions.length - 1; symbol: "clients"
                title: (modelData.client_name || qsTr("未命名客户端")) + " · " + (modelData.app_name || qsTr("桌面"))
                description: modelData.width + " × " + modelData.height + " · " + modelData.fps + " FPS · " + (Number(modelData.bitrate) / 1000).toFixed(1) + " Mbps" + (modelData.enable_hdr ? " · HDR" : "")
                PanelText { text: modelData.state === "RUNNING" ? qsTr("● 串流中") : modelData.state; color: modelData.state === "RUNNING" ? Theme.success : Theme.secondary; font.pixelSize: 13 }
            }
        }
    }
}
