import QtQuick
import QtQuick.Controls
import QtQuick.Window
import QtQuick.Layouts

Item {
    id: chrome
    required property var window
    required property var updates
    required property var host
    property int currentPage: 0
    readonly property bool macControls: Qt.platform.os === "osx"
    readonly property int navigationY: Math.round((height - 44) / 2)
    signal navigate(int page)
    signal refresh()
    signal showUpdate()
    height: window.height <= 720 ? 78 : Math.max(86, Math.min(116, Math.round(window.height * 0.116)))
    MouseArea {
        property point dragOrigin
        property point startPosition
        property bool systemMove: false
        anchors.fill: parent
        onPressed: function(mouse) {
            dragOrigin = mapToGlobal(mouse.x, mouse.y)
            startPosition = Qt.point(chrome.window.x, chrome.window.y)
            systemMove = chrome.window.startSystemMove()
        }
        onPositionChanged: function(mouse) {
            if (!pressed || systemMove || chrome.window.visibility === Window.Maximized) return
            const point = mapToGlobal(mouse.x, mouse.y)
            chrome.window.x = startPosition.x + point.x - dragOrigin.x
            chrome.window.y = startPosition.y + point.y - dragOrigin.y
        }
        onDoubleClicked: chrome.window.visibility === Window.Maximized ? chrome.window.showNormal() : chrome.window.showMaximized()
    }
    Row {
        visible: chrome.macControls
        x: 16; y: chrome.navigationY + 15; spacing: 7
        Repeater {
            model: chrome.macControls ? ["close", "minimize", "maximize"] : []
            delegate: AbstractButton {
                id: traffic
                required property string modelData
                width: 14; height: 14
                hoverEnabled: true
                Accessible.name: modelData === "close" ? qsTr("关闭") : modelData === "minimize" ? qsTr("最小化") : qsTr("最大化或还原")
                background: Rectangle { radius: 7; color: traffic.modelData === "close" ? "#ff6057" : traffic.modelData === "minimize" ? "#ffbd2e" : "#28c840" }
                contentItem: Item { LineIcon { visible: traffic.hovered; anchors.centerIn: parent; width: 8; height: 8; name: traffic.modelData; ink: "#a0000000" } }
                onClicked: chrome.captionAction(modelData)
            }
        }
    }
    Row {
        id: brand
        x: chrome.macControls ? 90 : 19
        y: chrome.navigationY + 7
        spacing: 10
        Image {
            source: Theme.dark ? "../assets/sunshine-mark.svg" : "../assets/sunshine-mark-light.svg"
            width: 30; height: 30
            sourceSize: Qt.size(60, 60)
        }
        PanelText {
            visible: chrome.width >= 905
            text: "Sunshine"; color: Theme.text; font.family: Theme.latinFamily; font.pixelSize: 22; font.weight: 670; font.letterSpacing: -0.34
            anchors.verticalCenter: parent.verticalCenter
        }
    }
    GlassSurface {
        id: navigation
        readonly property int inset: 5
        readonly property var tabs: [
            {label: qsTr("主机"), page: 0, symbol: "clients"},
            {label: qsTr("会话"), page: 7, symbol: "radio"},
            {label: qsTr("应用"), page: 1, symbol: "apps"},
            {label: qsTr("设备"), page: 2, symbol: "devices"},
            {label: qsTr("日志"), page: 4, symbol: "logs"}
        ]
        readonly property int selectedIndex: tabs.findIndex(tab => tab.page === chrome.currentPage)
        readonly property int leftEdge: brand.x + brand.width + 12
        readonly property int idealTabWidth: Math.max(76, Math.min(100, Math.round(54 + chrome.width * 0.032)))
        readonly property int tabWidth: Math.min(idealTabWidth, Math.floor((utilities.x - leftEdge - 12 - 2 * inset) / tabs.length))
        width: tabWidth * tabs.length + 2 * inset; height: 50
        x: Math.max(leftEdge, Math.min((chrome.width - width) / 2, utilities.x - width - 12))
        y: chrome.navigationY - 3
        GlassSurface {
            selected: true
            x: navigation.inset + Math.max(0, navigation.selectedIndex) * width; y: navigation.inset
            width: navigation.tabWidth; height: navigation.height - 2 * navigation.inset
            opacity: navigation.selectedIndex < 0 ? 0 : 1
            Behavior on opacity { NumberAnimation { duration: Theme.motion ? 130 : 0 } }
            Behavior on x { NumberAnimation { duration: Theme.motion ? 450 : 0; easing.type: Easing.OutBack; easing.overshoot: 0.68 } }
        }
        Row {
            x: navigation.inset; y: navigation.inset
            Repeater {
                model: navigation.tabs
                delegate: AbstractButton {
                    id: nav
                    required property var modelData
                    readonly property bool active: chrome.currentPage === modelData.page
                    width: navigation.tabWidth; height: navigation.height - 2 * navigation.inset
                    hoverEnabled: true
                    Accessible.name: modelData.label
                    Accessible.selected: active
                    onClicked: chrome.navigate(modelData.page)
                    contentItem: Item {
                        Row {
                            anchors.centerIn: parent; spacing: 8
                            scale: nav.down ? 0.93 : 1
                            Behavior on scale { NumberAnimation { duration: Theme.motion ? 190 : 0; easing.type: Easing.OutBack } }
                            LineIcon { visible: nav.width >= 65; name: nav.modelData.symbol; width: 18; height: 18; ink: caption.color; anchors.verticalCenter: parent.verticalCenter }
                            PanelText {
                                id: caption
                                text: nav.modelData.label
                                color: nav.active || nav.hovered ? Theme.text : Theme.secondary
                                font.pixelSize: 14; font.weight: nav.active ? Font.DemiBold : Font.Medium
                            }
                        }
                    }
                    background: Rectangle {
                        radius: height / 2
                        color: nav.hovered && !nav.active ? (Theme.dark ? "#10ffffff" : "#0c203859") : "transparent"
                        Behavior on color { ColorAnimation { duration: Theme.motion ? 120 : 0 } }
                        border.color: nav.visualFocus ? Theme.accent : "transparent"
                    }
                }
            }
        }
    }
    Row {
        id: utilities
        anchors.right: chrome.macControls ? parent.right : captionBar.left
        anchors.rightMargin: chrome.macControls ? chrome.window.gutter : 8
        anchors.verticalCenter: navigation.verticalCenter
        spacing: chrome.width < 900 ? 6 : 10
        AbstractButton {
            id: hostButton
            readonly property string hostName: chrome.host.connected ? chrome.host.config.sunshine_name || "Sunshine" : qsTr("未连接")
            width: Math.min(chrome.width < 900 ? 116 : 160, nameLabel.implicitWidth + 68); height: 42
            hoverEnabled: true
            scale: down && Theme.motion ? 0.946 : 1
            Behavior on scale { NumberAnimation { duration: Theme.motion ? 250 : 0; easing.type: Easing.OutBack } }
            Accessible.name: qsTr("主机信息 · %1").arg(hostName)
            onClicked: hostMenu.open()
            background: GlassSurface { highlighted: hostButton.hovered || hostButton.visualFocus || hostMenu.visible }
            contentItem: Item {
                Rectangle { x: 15; anchors.verticalCenter: parent.verticalCenter; width: 8; height: 8; radius: 4; color: chrome.host.connected ? Theme.success : Theme.muted }
                PanelText { id: nameLabel; x: 32; width: parent.width - 68; anchors.verticalCenter: parent.verticalCenter; text: hostButton.hostName; font.family: Theme.latinFamily; color: Theme.text; elide: Text.ElideRight; font.pixelSize: 14; font.weight: Font.DemiBold }
                LineIcon { anchors.right: parent.right; anchors.rightMargin: 15; anchors.verticalCenter: parent.verticalCenter; width: 14; height: 14; name: "chevron" }
            }
        }
        PanelButton {
            visible: updates.showButton && updates.available
            primary: true; text: updates.state === "downloading" ? Math.round(updates.progress * 100) + "%" : qsTr("更新"); symbol: "update"
            Accessible.name: qsTr("软件更新")
            onClicked: chrome.showUpdate()
        }
        AbstractButton {
            id: settingsButton
            width: 42; height: 42
            hoverEnabled: true
            scale: down && Theme.motion ? 0.946 : 1
            Behavior on scale { NumberAnimation { duration: Theme.motion ? 250 : 0; easing.type: Easing.OutBack } }
            Accessible.name: qsTr("设置")
            ToolTip.visible: hovered; ToolTip.text: qsTr("设置")
            background: GlassSurface { highlighted: settingsButton.hovered || settingsButton.visualFocus || [3,5,6].includes(chrome.currentPage) }
            contentItem: Item { LineIcon { anchors.centerIn: parent; width: 20; height: 20; name: "connection" } }
            onClicked: chrome.navigate(3)
        }
    }
    Shortcut { sequences: [StandardKey.Refresh]; onActivated: chrome.refresh() }
    Row {
        id: captionBar
        visible: !chrome.macControls
        anchors.verticalCenter: navigation.verticalCenter
        anchors.right: parent.right
        height: 36
        layoutDirection: Qt.LeftToRight
        Repeater {
            model: chrome.macControls ? [] : ["minimize", "maximize", "close"]
            delegate: AbstractButton {
                id: captionButton
                required property string modelData
                readonly property bool closing: modelData === "close"
                readonly property bool restore: modelData === "maximize" && chrome.window.visibility === Window.Maximized
                width: 46; height: captionBar.height
                padding: 0
                hoverEnabled: true
                text: closing ? qsTr("关闭") : modelData === "minimize" ? qsTr("最小化") : restore ? qsTr("还原") : qsTr("最大化")
                Accessible.name: text
                ToolTip.visible: hovered && !down
                ToolTip.delay: 600
                ToolTip.text: text
                background: Rectangle {
                    color: {
                        if (captionButton.down) return captionButton.closing ? "#a32418" : Theme.controlBorder
                        if (captionButton.hovered) return captionButton.closing ? "#c42b1c" : Theme.hover
                        return "transparent"
                    }
                    border.color: captionButton.visualFocus ? Theme.accent : "transparent"
                    Behavior on color { ColorAnimation { duration: Theme.motion ? 85 : 0 } }
                }
                contentItem: Item {
                    LineIcon {
                        anchors.centerIn: parent
                        width: 14; height: 14
                        name: captionButton.restore ? "restore" : captionButton.modelData
                        ink: captionButton.closing && (captionButton.hovered || captionButton.down) ? "white" : Theme.text
                    }
                }
                onClicked: chrome.captionAction(modelData)
            }
        }
    }
    function showHost() { hostMenu.open() }
    PanelDialog {
        id: hostMenu
        parent: Overlay.overlay; anchors.centerIn: parent
        title: qsTr("主机信息")
        width: 430; modal: true
        contentItem: ColumnLayout {
            spacing: 16
            SettingGroup {
                SettingCard {
                    grouped: true; title: qsTr("主机名称"); minimumHeight: 48
                    PanelText { text: hostButton.hostName; font.family: Theme.latinFamily; color: Theme.secondary; Layout.maximumWidth: 215; elide: Text.ElideRight }
                }
                SettingCard {
                    grouped: true; title: qsTr("管理地址"); minimumHeight: 48
                    PanelText { text: "127.0.0.1:" + chrome.host.port; color: Theme.secondary }
                }
                SettingCard {
                    visible: chrome.host.connected; grouped: true; title: qsTr("编码器"); minimumHeight: 48
                    PanelButton {
                        text: chrome.host.config.active_encoder || qsTr("自动选择"); subtle: true; symbol: "chip"
                        onClicked: { hostMenu.close(); chrome.window.showVideoSettings() }
                    }
                }
                SettingCard {
                    grouped: true; last: true; title: qsTr("已配对设备"); minimumHeight: 48
                    PanelText { text: qsTr("%1 台").arg(chrome.host.clients.length); color: Theme.secondary }
                }
            }
            RowLayout {
                spacing: 10
                PanelButton { text: qsTr("刷新"); symbol: "refresh"; onClicked: { hostMenu.close(); chrome.refresh() } }
                PanelButton { Layout.fillWidth: true; text: qsTr("连接设置"); symbol: "network"; onClicked: { hostMenu.close(); chrome.navigate(6) } }
            }
        }
    }
    function captionAction(action) {
        if (action === "close") window.close()
        else if (action === "minimize") window.showMinimized()
        else if (window.visibility === Window.Maximized) window.showNormal()
        else window.showMaximized()
    }
}
