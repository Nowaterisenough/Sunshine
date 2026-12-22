import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ColumnLayout {
    id: page
    required property var host
    spacing: Window.height <= 720 ? 10 : Math.min(20, Math.round(Window.height * 0.017))
    required property var dialogs
    signal navigate(int page)
    signal videoSettings()
    signal showHost()
    StreamHero {
        id: hero
        onShowHost: page.showHost()
        host: page.host; details: true
        onNavigate: function(index) { page.navigate(index) }
        onPair: page.dialogs.startPairing()
    }
    RowLayout {
        visible: hero.count > 0
        Layout.fillWidth: true; Layout.topMargin: Window.height <= 720 ? 10 : 15
        PanelText { text: hero.count > 1 ? qsTr("活动会话（%1）").arg(hero.count) : qsTr("串流参数"); color: Theme.text; font.pixelSize: 20; font.weight: Font.DemiBold; Layout.fillWidth: true }
        PanelButton { Layout.rightMargin: -7; text: qsTr("音视频设置"); symbol: "settings"; subtle: true; onClicked: page.videoSettings() }
    }
    SettingGroup {
        visible: hero.count === 1
        Repeater {
            model: hero.count === 1 && hero.current ? [
                [qsTr("分辨率"), hero.current.width + " × " + hero.current.height],
                [qsTr("帧率"), hero.current.fps + " FPS"],
                [qsTr("码率"), Number((hero.current.bitrate / 1000).toFixed(1)) + " Mbps"],
                [qsTr("动态范围"), hero.current.enable_hdr ? "HDR" : "SDR"],
                [qsTr("编码器"), page.host.config.active_encoder || qsTr("自动选择")]
            ] : []
            delegate: SettingCard {
                required property var modelData
                required property int index
                grouped: true; last: index === 4
                title: modelData[0]
                PanelText { text: modelData[1]; font.family: Theme.latinFamily; font.pixelSize: 15; color: Theme.secondary; font.weight: Font.Medium }
            }
        }
    }
    SettingGroup {
        visible: hero.count > 1
        Repeater {
            model: hero.count > 1 ? hero.sessions : []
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
