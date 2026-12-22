import QtQuick
import QtQuick.Controls
import QtQuick.Window

Item {
    id: chrome
    required property var window
    required property var updates
    required property var host
    property int currentPage: 0
    readonly property bool macControls: Qt.platform.os === "osx"
    readonly property int navigationY: 15
    signal navigate(int page)
    signal refresh()
    signal showUpdate()
    height: navigationY + 58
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
        y: chrome.navigationY + 10
        spacing: 7
        Image {
            source: Theme.dark ? "../assets/sunshine-mark.svg" : "../assets/sunshine-mark-light.svg"
            width: 24; height: 24
            sourceSize: Qt.size(48, 48)
        }
        PanelText {
            visible: chrome.width >= 905
            text: "Sunshine"; color: Theme.text; font.pixelSize: 18; font.weight: Font.DemiBold
            anchors.verticalCenter: parent.verticalCenter
        }
    }
    GlassSurface {
        id: navigation
        frosted: true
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
        readonly property int tabWidth: Math.min(86, Math.floor((utilities.x - leftEdge - 12 - 2 * inset) / tabs.length))
        width: tabWidth * tabs.length + 2 * inset; height: 50
        x: Math.max(leftEdge, Math.min((chrome.width - width) / 2, utilities.x - width - 12))
        y: chrome.navigationY - 3
        GlassSurface {
            selected: true
            x: navigation.inset + Math.max(0, navigation.selectedIndex) * width; y: navigation.inset
            width: navigation.tabWidth; height: navigation.height - 2 * navigation.inset
            opacity: navigation.selectedIndex < 0 ? 0 : 1
            Behavior on opacity { NumberAnimation { duration: Theme.motion ? 130 : 0 } }
            Behavior on x { NumberAnimation { duration: Theme.motion ? 285 : 0; easing.type: Easing.OutBack; easing.overshoot: 0.68 } }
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
                            anchors.centerIn: parent; spacing: 7
                            scale: nav.down ? 0.93 : 1
                            Behavior on scale { NumberAnimation { duration: Theme.motion ? 190 : 0; easing.type: Easing.OutBack } }
                            LineIcon { visible: nav.width >= 65; name: nav.modelData.symbol; width: 17; height: 17; ink: caption.color; anchors.verticalCenter: parent.verticalCenter }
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
        anchors.rightMargin: chrome.macControls ? 16 : 8
        anchors.verticalCenter: navigation.verticalCenter
        spacing: 6
        AbstractButton {
            id: hostButton
            readonly property string hostName: chrome.host.connected ? chrome.host.config.sunshine_name || "Sunshine" : qsTr("未连接")
            width: Math.min(chrome.width < 900 ? 116 : 144, nameLabel.implicitWidth + 52); height: 36
            hoverEnabled: true
            Accessible.name: qsTr("主机信息 · %1").arg(hostName)
            onClicked: hostMenu.open()
            background: GlassSurface { highlighted: hostButton.hovered || hostButton.visualFocus || hostMenu.visible }
            contentItem: Item {
                Rectangle { x: 13; anchors.verticalCenter: parent.verticalCenter; width: 8; height: 8; radius: 4; color: chrome.host.connected ? Theme.success : Theme.muted }
                PanelText { id: nameLabel; x: 27; width: parent.width - 52; anchors.verticalCenter: parent.verticalCenter; text: hostButton.hostName; color: Theme.text; elide: Text.ElideRight; font.pixelSize: 13 }
                LineIcon { anchors.right: parent.right; anchors.rightMargin: 9; anchors.verticalCenter: parent.verticalCenter; width: 12; height: 12; name: "chevron" }
            }
        }
        PanelButton {
            visible: updates.showButton && updates.available
            primary: true; text: updates.state === "downloading" ? Math.round(updates.progress * 100) + "%" : qsTr("更新"); symbol: "update"
            Accessible.name: qsTr("软件更新")
            onClicked: chrome.showUpdate()
        }
        PanelButton { subtle: true; symbol: "refresh"; Accessible.name: qsTr("刷新"); ToolTip.visible: hovered; ToolTip.text: qsTr("刷新"); onClicked: chrome.refresh() }
        PanelButton { primary: [3,5,6].includes(chrome.currentPage); symbol: "connection"; implicitWidth: 36; Accessible.name: qsTr("设置"); ToolTip.visible: hovered; ToolTip.text: qsTr("设置"); onClicked: chrome.navigate(3) }
    }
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
    Popup {
        id: hostMenu
        x: parent.width - width - 18; y: chrome.height - 6
        width: 304; padding: 18
        background: Rectangle { radius: 20; color: Theme.popup; border.color: Theme.controlBorder }
        contentItem: Column {
            spacing: 12
            PanelText { width: parent.width; text: hostButton.hostName; color: Theme.text; font.weight: Font.DemiBold; wrapMode: Text.WrapAnywhere }
            PanelText { text: "127.0.0.1:" + chrome.host.port; color: Theme.secondary }
            PanelText { visible: chrome.host.connected; text: qsTr("已配对 %1 台设备").arg(chrome.host.clients.length); color: Theme.secondary }
            PanelButton {
                visible: chrome.host.connected
                text: qsTr("编码器 · %1").arg(chrome.host.config.active_encoder || qsTr("自动选择")); symbol: "chip"
                onClicked: { hostMenu.close(); chrome.window.showVideoSettings() }
            }
            PanelButton { text: qsTr("连接设置"); symbol: "network"; onClicked: { hostMenu.close(); chrome.navigate(6) } }
        }
    }
    function captionAction(action) {
        if (action === "close") window.close()
        else if (action === "minimize") window.showMinimized()
        else if (window.visibility === Window.Maximized) window.showNormal()
        else window.showMaximized()
    }
}
