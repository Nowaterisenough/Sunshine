import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: hero
    required property var host
    property bool details: false
    signal navigate(int page)
    signal pair()
    signal showHost()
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
    readonly property bool compact: Window.height <= 720
    readonly property var metrics: {
        if (!current) return [host.connected ? qsTr("从 Moonlight 选择应用即可串流") : "127.0.0.1:" + host.port]
        const parts = []
        if (current.width && current.height) parts.push(current.width === 3840 && current.height === 2160 ? "4K" : current.width + " × " + current.height)
        if (current.fps) parts.push(current.fps + " FPS")
        if (current.bitrate) parts.push(Number((current.bitrate / 1000).toFixed(1)) + " Mbps")
        return parts
    }
    property double elapsed: 0
    onCurrentChanged: elapsed = Math.floor((current?.uptime_ms || 0) / 1000)
    Timer { interval: 1000; repeat: true; running: hero.visible && hero.streaming && hero.current?.uptime_ms !== undefined; onTriggered: ++hero.elapsed }
    implicitHeight: compact ? Math.max(214, Math.min(260, Math.round(Window.height * 0.37)))
                            : Math.max(265, Math.min(376, Window.width * 0.29, Window.height * 0.38))
    Layout.fillWidth: true
    CoverArt { anchors.fill: parent; host: hero.host; banner: true; application: hero.application }
    Column {
        anchors.verticalCenter: parent.verticalCenter
        x: hero.compact ? 32 : Math.min(48, Math.round(Window.width * 0.035)); width: parent.width - 2 * x; spacing: 0
        Row {
            spacing: 10; height: 20
            Row {
                spacing: 2.5; visible: hero.streaming
                anchors.verticalCenter: parent.verticalCenter
                Repeater {
                    model: [15, 19, 15, 11]
                    delegate: Rectangle {
                        required property int modelData
                        required property int index
                        width: 2.5; height: modelData; y: (18 - height) / 2; radius: 1.25; color: "#64ecae"
                        transform: Scale { id: pulse; origin.y: modelData / 2 }
                        SequentialAnimation {
                            running: Theme.motion && hero.visible && hero.streaming
                            loops: Animation.Infinite
                            NumberAnimation { target: pulse; property: "yScale"; from: 1; to: 0.32; duration: 580 + index * 90; easing.type: Easing.InOutSine }
                            NumberAnimation { target: pulse; property: "yScale"; from: 0.32; to: 1; duration: 750; easing.type: Easing.InOutSine }
                        }
                    }
                }
            }
            Rectangle {
                visible: !hero.current && hero.host.connected
                width: 8; height: 8; radius: 4; color: "#64ecae"; anchors.verticalCenter: parent.verticalCenter
            }
            PanelText { text: hero.status; color: hero.host.connected ? "#64ecae" : "#e6eaf0"; font.weight: Font.DemiBold }
            Rectangle {
                visible: hero.current?.uptime_ms !== undefined
                width: 7; height: 12; color: "transparent"; anchors.verticalCenter: parent.verticalCenter
                Rectangle { width: 1; height: 12; color: "#50ffffff"; anchors.centerIn: parent }
            }
            PanelText {
                visible: hero.current?.uptime_ms !== undefined
                text: [Math.floor(hero.elapsed / 3600), Math.floor(hero.elapsed / 60) % 60, hero.elapsed % 60].map(value => String(value).padStart(2, "0")).join(":")
                color: "#e6ffffff"; font.family: Theme.latinFamily; font.weight: Font.Medium; font.letterSpacing: 0.3
            }
        }
        PanelText {
            width: parent.width * 0.78; elide: Text.ElideRight
            text: hero.current ? hero.current.app_name || qsTr("桌面") : hero.host.config.sunshine_name || "Sunshine"
            readonly property int titleSize: hero.compact ? 31 : Math.max(30, Math.min(46, Window.width * 0.0325))
            font.pixelSize: titleSize
            font.family: Theme.latinFamily
            font.letterSpacing: -titleSize * (hero.compact ? 0.027 : 0.04)
            font.weight: 650; color: "white"
            topPadding: hero.compact ? 2 : 4
            height: Math.round(titleSize * 1.18) + (hero.compact ? 18 : 23)
            verticalAlignment: Text.AlignVCenter
        }
        Row {
            id: metadata
            readonly property bool narrow: Window.width <= 880
            readonly property int textSize: narrow ? 13 : 15
            spacing: narrow ? 5 : 8; height: 22
            LineIcon {
                visible: hero.count > 0
                name: Theme.deviceSymbol(hero.current?.client_name || "")
                width: 17; height: 17; ink: "#def3f7ff"; anchors.verticalCenter: parent.verticalCenter
            }
            PanelText {
                visible: hero.count > 0
                width: Math.min(implicitWidth, hero.width * 0.2)
                text: hero.current?.client_name || qsTr("未命名设备")
                font.family: Theme.latinFamily; font.weight: Font.Medium; font.pixelSize: metadata.textSize
                color: "#def3f7ff"; elide: Text.ElideRight
                anchors.verticalCenter: parent.verticalCenter
            }
            Repeater {
                model: hero.metrics
                delegate: Row {
                    required property string modelData
                    spacing: metadata.spacing
                    anchors.verticalCenter: parent.verticalCenter
                    Item {
                        visible: hero.count > 0
                        width: metadata.narrow ? 3 : 9; height: 3; anchors.verticalCenter: parent.verticalCenter
                        Rectangle { anchors.centerIn: parent; width: 3; height: 3; radius: 1.5; color: "#99ffffff" }
                    }
                    PanelText {
                        text: modelData; font.family: Theme.latinFamily; font.pixelSize: metadata.textSize
                        font.weight: Font.Medium; color: "#def3f7ff"
                    }
                }
            }
            Rectangle {
                visible: hero.current?.enable_hdr === true
                width: 32; height: 16; radius: 4; color: "transparent"; border.color: "#9cffffff"
                anchors.verticalCenter: parent.verticalCenter
                PanelText {
                    anchors.centerIn: parent; text: "HDR"; font.family: Theme.latinFamily
                    font.pixelSize: 10; font.weight: Font.Bold; font.letterSpacing: 0.5; color: "#def3f7ff"
                }
            }
        }
        Item { width: 1; height: hero.compact ? 20 : Math.max(20, Math.min(38, Window.height * 0.035)) }
        Row {
            spacing: 12
            PanelButton {
                visible: !hero.details || hero.count === 0
                text: !hero.host.connected ? qsTr("连接设置") : hero.count ? qsTr("会话详情") : qsTr("配对设备")
                symbol: !hero.host.connected ? "network" : hero.count ? "activity" : "add"
                primary: true; overImage: true
                onClicked: !hero.host.connected ? hero.navigate(6) : hero.count ? hero.navigate(7) : hero.pair()
            }
            PanelButton {
                text: hero.count > 1 ? qsTr("断开全部") : qsTr("断开串流")
                symbol: "sessions"; visible: hero.count > 0; enabled: !hero.host.busy
                overImage: true
                onClicked: stopDialog.open()
            }
            PanelButton {
                text: hero.host.connected ? qsTr("主机信息") : qsTr("重新连接")
                visible: !hero.count; symbol: hero.host.connected ? "" : "refresh"; overImage: true
                onClicked: hero.host.connected ? hero.showHost() : hero.host.refresh()
            }
        }
    }
    PanelDialog {
        id: stopDialog
        parent: Overlay.overlay; anchors.centerIn: parent; modal: true; width: 430
        title: hero.count > 1 ? qsTr("断开全部串流？") : qsTr("断开串流？")
        standardButtons: Dialog.Ok | Dialog.Cancel
        destructive: true; confirmText: hero.count > 1 ? qsTr("断开全部") : qsTr("断开串流")
        contentItem: PanelText {
            color: Theme.secondary; wrapMode: Text.Wrap; font.pixelSize: 15
            text: hero.count === 1 && hero.current
                  ? qsTr("%1 上的 %2 串流将结束。").arg(hero.current.client_name || qsTr("此设备")).arg(hero.current.app_name || qsTr("桌面"))
                  : qsTr("所有 Moonlight 客户端的当前会话都会结束。")
        }
        onAccepted: if (hero.host.connected && hero.count) hero.host.stopSessions()
    }
}
