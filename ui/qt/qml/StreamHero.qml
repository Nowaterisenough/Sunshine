import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: hero
    required property var host
    property bool details: false
    signal navigate(int page)
    signal pair()
    readonly property var sessions: host.connected ? host.sessions : []
    readonly property int count: sessions.length
    readonly property var current: sessions.find(s => s.state === "RUNNING") || sessions[0] || null
    readonly property bool streaming: current?.state === "RUNNING"
    readonly property var application: current ? host.apps.find(app => app.name === current.app_name) || {} : {}
    readonly property string status: {
        if (!host.connected) return qsTr("未连接")
        if (!current) return qsTr("主机在线")
        if (count > 1) return qsTr("%1 个活动会话").arg(count)
        if (streaming) return qsTr("正在串流")
        if (current.state === "STARTING") return qsTr("正在连接")
        if (current.state === "STOPPING") return qsTr("正在断开")
        return qsTr("已停止")
    }
    readonly property string metrics: {
        if (!current) return "127.0.0.1:" + host.port
        const parts = []
        if (current.width && current.height) parts.push(current.width === 3840 && current.height === 2160 ? "4K" : current.width + " × " + current.height)
        if (current.fps) parts.push(current.fps + " FPS")
        if (current.bitrate) parts.push(Number((current.bitrate / 1000).toFixed(1)) + " Mbps")
        if (current.enable_hdr) parts.push("HDR")
        return parts.join("  ·  ")
    }
    property double elapsed: 0
    onCurrentChanged: elapsed = Math.floor((current?.uptime_ms || 0) / 1000)
    Timer { interval: 1000; repeat: true; running: hero.visible && hero.streaming && hero.current?.uptime_ms !== undefined; onTriggered: ++hero.elapsed }
    implicitHeight: Math.max(211, Math.min(325, width * 0.24))
    Layout.fillWidth: true
    CoverArt { anchors.fill: parent; host: hero.host; banner: true; application: hero.application }
    Column {
        anchors.verticalCenter: parent.verticalCenter
        x: 32; width: parent.width - 64; spacing: 10
        Row {
            spacing: 9
            Row {
                spacing: 2; visible: hero.streaming
                anchors.verticalCenter: parent.verticalCenter
                Repeater {
                    model: [11, 17, 13, 9]
                    delegate: Rectangle {
                        required property int modelData
                        required property int index
                        width: 3; height: modelData; y: (18 - height) / 2; radius: 2; color: "#64ecae"
                        SequentialAnimation on scale {
                            running: Theme.motion && hero.visible && hero.streaming
                            loops: Animation.Infinite
                            NumberAnimation { from: 1; to: 0.54; duration: 340 + index * 90; easing.type: Easing.InOutSine }
                            NumberAnimation { from: 0.54; to: 1; duration: 400; easing.type: Easing.InOutSine }
                        }
                    }
                }
            }
            PanelText { text: hero.status; color: hero.host.connected ? "#64ecae" : "#e6eaf0"; font.weight: Font.DemiBold }
            PanelText {
                visible: hero.current?.uptime_ms !== undefined
                text: [Math.floor(hero.elapsed / 3600), Math.floor(hero.elapsed / 60) % 60, hero.elapsed % 60].map(value => String(value).padStart(2, "0")).join(":")
                color: "#eef3ff"; font.letterSpacing: 0.4
            }
        }
        PanelText {
            width: parent.width * 0.78; elide: Text.ElideRight
            text: hero.current ? hero.current.app_name || qsTr("桌面") : hero.host.config.sunshine_name || "Sunshine"
            font.pixelSize: Math.min(42, Math.max(30, hero.width / 30)); font.weight: Font.DemiBold; color: "white"
        }
        Row {
            spacing: 10
            LineIcon { name: "clients"; width: 17; height: 17; ink: "white"; anchors.verticalCenter: parent.verticalCenter }
            PanelText {
                visible: hero.count > 0
                width: Math.min(implicitWidth, hero.width * 0.2)
                text: hero.current?.client_name || qsTr("未命名设备"); font.weight: Font.DemiBold; color: "white"; elide: Text.ElideRight
            }
            PanelText { text: hero.metrics; font.pixelSize: hero.width < 820 ? 13 : 14; color: "#eff6ff" }
        }
        Item { width: 1; height: 1 }
        Row {
            spacing: 12
            PanelButton {
                visible: !hero.details || hero.count === 0
                text: !hero.host.connected ? qsTr("连接设置") : hero.count ? qsTr("会话详情") : qsTr("配对设备")
                symbol: !hero.host.connected ? "network" : hero.count ? "activity" : "add"
                primary: true; overImage: true; height: 40; font.pixelSize: 14
                onClicked: !hero.host.connected ? hero.navigate(6) : hero.count ? hero.navigate(7) : hero.pair()
            }
            PanelButton {
                text: hero.count > 1 ? qsTr("断开全部") : qsTr("断开串流")
                symbol: "sessions"; visible: hero.count > 0; enabled: !hero.host.busy
                overImage: true; height: 40; font.pixelSize: 14
                onClicked: stopDialog.open()
            }
            PanelButton {
                text: hero.host.connected ? qsTr("连接设置") : qsTr("重新连接")
                visible: !hero.count; symbol: hero.host.connected ? "network" : "refresh"; overImage: true; height: 40
                onClicked: hero.host.connected ? hero.navigate(6) : hero.host.refresh()
            }
        }
    }
    PanelDialog {
        id: stopDialog
        parent: Overlay.overlay; anchors.centerIn: parent; modal: true; width: 420
        title: qsTr("断开当前全部串流？")
        standardButtons: Dialog.Ok | Dialog.Cancel
        contentItem: Label { text: qsTr("所有 Moonlight 客户端的当前会话都会结束。"); wrapMode: Text.Wrap }
        onAccepted: if (hero.host.connected && hero.count) hero.host.stopSessions()
    }
}
