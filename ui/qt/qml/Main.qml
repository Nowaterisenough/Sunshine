import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtCore

ApplicationWindow {
    id: root
    required property var host
    required property var updates
    required property var components
    property bool trayAvailable: false
    property bool quitting: false
    property bool forceDark: false
    property bool forceLight: false
    property int initialPage: 0
    property int settingsCategory: 0
    property int pageIndex: initialPage
    property int previewRange: -1
    onPreviewRangeChanged: if (previewRange >= 0) releaseNotes.present("browse", previewRange)
    function showUpgradeOnce() {
        if (visible && !releaseNotes.visible && updates.takeAutomaticNotes()) releaseNotes.present("automatic", 0)
    }
    onVisibleChanged: if (visible) Qt.callLater(showUpgradeOnce)
    Connections { target: root.updates; function onAutomaticNotesPending() { root.showUpgradeOnce() } }
    ReleaseNotesDialog { id: releaseNotes; host: root.host; updates: root.updates }
    readonly property bool settingsVisible: [3, 5, 6, 8].includes(pageIndex)
    readonly property bool compact: height <= 720
    readonly property int gutter: Math.max(Math.round((width - 1180) / 2), width <= 970 ? 24 : Math.round(width * (compact ? 0.03 : 0.047)))
    width: 1004; height: 631
    minimumWidth: 720; minimumHeight: 480
    visible: true
    title: "Sunshine"
    flags: Qt.Window | Qt.FramelessWindowHint
    color: "transparent"
    font.family: Theme.fontFamily
    font.pixelSize: Theme.bodySize
    palette.window: Theme.background
    palette.base: Theme.popup
    palette.text: Theme.text
    palette.windowText: Theme.text
    palette.buttonText: Theme.text
    palette.button: Theme.control
    palette.highlight: Theme.accentFill
    palette.highlightedText: Theme.text
    Settings { id: preferences; property bool magpieDarkTheme: true }
    Component.onCompleted: Theme.dark = forceLight ? false : forceDark || preferences.magpieDarkTheme
    onClosing: function(close) { if (trayAvailable && !quitting) { close.accepted = false; root.hide() } }
    onPageIndexChanged: {
        if (scroll.contentItem) scroll.contentItem.contentY = 0
    }
    Connections { target: host; function onStateChanged() { if (host.setupRequired || host.loginRequired) root.pageIndex = 6 } }

    function showVideoSettings() {
        search.clear()
        settingsCategory = 1
        pageIndex = 3
    }
    Rectangle {
        anchors.fill: parent; radius: root.visibility === Window.Maximized ? 0 : Theme.windowRadius
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: Theme.dark ? "#29394a" : "#dce8f5" }
            GradientStop { position: 0.34; color: Theme.dark ? "#34414b" : "#e3edf7" }
            GradientStop { position: 0.60; color: Theme.dark ? "#393d43" : "#e7edf3" }
            GradientStop { position: 0.84; color: Theme.dark ? "#302c24" : "#eaedf1" }
            GradientStop { position: 1; color: Theme.dark ? "#24231c" : "#eff0ee" }
        }
        // Diffuse color from the edges of the scene, below the controls.
        Canvas {
            anchors.fill: parent
            visible: Theme.dark
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onVisibleChanged: if (visible) requestPaint()
            onPaint: {
                const ctx = getContext("2d")
                ctx.reset()
                ctx.beginPath()
                ctx.roundedRect(0, 0, width, height, parent.radius, parent.radius)
                ctx.clip()
                ctx.scale(width, height)
                function tint(x, y, radius, color) {
                    const falloff = ctx.createRadialGradient(x, y, 0, x, y, radius)
                    falloff.addColorStop(0, color)
                    falloff.addColorStop(1, "rgba(0,0,0,0)")
                    ctx.fillStyle = falloff
                    ctx.fillRect(0, 0, 1, 1)
                }
                tint(0.19, 0.27, 0.37, "rgba(14,57,55,0.25)")
                tint(0.62, 0.32, 0.28, "rgba(60,21,35,0.41)")
                tint(0.97, 0.15, 0.32, "rgba(76,50,24,0.22)")
            }
        }
        Rectangle {
            anchors.fill: parent; radius: parent.radius
            gradient: Gradient {
                GradientStop { position: 0; color: "transparent" }
                GradientStop { position: 0.2; color: Theme.dark ? "#18181b19" : "#30edf2f8" }
                GradientStop { position: 0.44; color: Theme.dark ? "#75181a18" : "#80edf2f8" }
                GradientStop { position: 0.94; color: Theme.background }
            }
        }
    }
    WindowChrome {
        id: chrome
        width: parent.width
        window: root
        host: root.host
        updates: root.updates
        currentPage: root.pageIndex === 8 ? 3 : root.pageIndex
        onNavigate: function(page) { root.pageIndex = page }
        onShowUpdate: {
            root.pageIndex = 5
            if (root.updates.busy || root.updates.notesWhen !== "before") return
            if (root.updates.state === "ready" && root.updates.canInstall)
                releaseNotes.present("install", 0)
            else releaseNotes.present(root.updates.state === "ready" ? "browse" : "download", 0)
        }
        onRefresh: { host.refresh(); if (root.pageIndex === 4) host.refreshLogs() }
    }
    Shortcut { sequence: "Ctrl+,"; onActivated: root.pageIndex = 3 }
    RowLayout {
        id: settingsBar
        visible: root.settingsVisible
        x: root.gutter; y: chrome.height + 14
        width: root.width - x - root.gutter; height: 42
        spacing: 12
        SegmentedControl {
            large: true
            readonly property var sections: [qsTr("常规"), qsTr("音视频"), qsTr("输入"), qsTr("网络"), qsTr("连接")]
            model: sections.concat(root.components.available ? [qsTr("组件"), qsTr("关于")] : [qsTr("关于")])
            currentIndex: root.pageIndex === 5 ? model.length - 1 : root.pageIndex === 6 ? 4 : root.pageIndex === 8 ? 5 : root.settingsCategory
            onActivated: function(index) {
                search.clear()
                if (index < 4) { root.settingsCategory = index; root.pageIndex = 3 }
                else root.pageIndex = index === 4 ? 6 : index === model.length - 1 ? 5 : 8
            }
        }
        Item { Layout.fillWidth: true }
        Field {
            id: search
            searchable: true
            implicitWidth: root.width < 850 ? 160 : 242
            placeholderText: qsTr("搜索设置")
            onTextChanged: if (text !== "") root.pageIndex = 3
        }
    }
    ScrollView {
        id: scroll
        x: 0; y: root.settingsVisible ? settingsBar.y + settingsBar.height + 24 : chrome.height
        width: root.width; height: root.height - y - 1
        clip: true
        contentWidth: availableWidth
        ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
        ScrollBar.vertical: ScrollBar {
            id: bar
            width: 5; padding: 1; policy: ScrollBar.AsNeeded
            contentItem: Rectangle { implicitWidth: 3; radius: 2; color: Theme.muted; opacity: bar.active ? 0.65 : 0.4 }
            background: Item {}
        }
        Column {
            x: root.gutter
            width: scroll.availableWidth - 2 * root.gutter
            spacing: host.noticeIsError && host.notice !== "" ? 12 : 0
            Rectangle {
                visible: host.noticeIsError && host.notice !== ""
                width: parent.width
                implicitHeight: noticeLabel.implicitHeight + 24
                radius: 10; color: Theme.card; border.color: Theme.border
                RowLayout {
                    anchors.fill: parent; anchors.margins: 12; spacing: 10
                    Rectangle { width: 6; height: 6; radius: 2; color: "#e7b554" }
                    PanelText { id: noticeLabel; text: host.notice; color: Theme.secondary; font.pixelSize: 13; Layout.fillWidth: true; wrapMode: Text.Wrap }
                    PanelButton { subtle: true; symbol: "close"; Accessible.name: qsTr("关闭提示"); onClicked: host.clearNotice() }
                }
            }
            Loader {
                id: pageLoader
                width: parent.width
                sourceComponent: [homePage, appsPage, clientsPage, settingsPage, logsPage, aboutPage, connectionPage, sessionsPage, componentsPage][root.pageIndex]
                onLoaded: reveal.restart()
                transform: Translate { id: pageOffset }
                ParallelAnimation {
                    id: reveal
                    NumberAnimation { target: pageLoader; property: "opacity"; from: 0.45; to: 1; duration: Theme.motion ? 260 : 0; easing.type: Easing.OutCubic }
                    NumberAnimation { target: pageOffset; property: "y"; from: 7; to: 0; duration: Theme.motion ? 260 : 0; easing.type: Easing.OutCubic }
                }
            }
            Item { width: 1; height: 14 }
        }
    }
    Rectangle {
        id: toast
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom; anchors.bottomMargin: 28
        width: Math.min(root.width - 2 * root.gutter, notice.implicitWidth + 72)
        height: notice.implicitHeight + 26
        radius: Math.min(29, height / 2)
        color: Theme.dark ? "#f0222a36" : Theme.popup
        border.color: Theme.border
        opacity: host.notice && !host.noticeIsError ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: Theme.motion ? 180 : 0 } }
        transform: Translate { y: Theme.motion ? (1 - toast.opacity) * 16 : 0 }
        LineIcon {
            x: 22; anchors.verticalCenter: parent.verticalCenter
            name: "success"; ink: Theme.success; width: 18; height: 18
        }
        PanelText {
            id: notice
            x: 50; width: parent.width - 72
            anchors.verticalCenter: parent.verticalCenter
            color: Theme.text; wrapMode: Text.WrapAnywhere
        }
        Timer { id: toastTimer; interval: 3000; onTriggered: root.host.clearNotice() }
        Connections {
            target: root.host
            function onNoticeChanged() {
                toastTimer.stop()
                if (root.host.notice && !root.host.noticeIsError) {
                    notice.text = root.host.notice
                    toastTimer.restart()
                }
            }
        }
    }
    Rectangle {
        z: 9; anchors.fill: parent
        radius: root.visibility === Window.Maximized ? 0 : Theme.windowRadius
        color: "transparent"; border.color: Theme.dark ? "#404047" : "#c7c7ce"
        visible: root.visibility !== Window.Maximized
    }
    Repeater {
        model: [
            {edge: Qt.LeftEdge, x: 0, y: 6, w: 5, h: root.height - 12, cursor: Qt.SizeHorCursor},
            {edge: Qt.RightEdge, x: root.width - 5, y: 6, w: 5, h: root.height - 12, cursor: Qt.SizeHorCursor},
            {edge: Qt.TopEdge, x: 6, y: 0, w: root.width - 12, h: 5, cursor: Qt.SizeVerCursor},
            {edge: Qt.BottomEdge, x: 6, y: root.height - 5, w: root.width - 12, h: 5, cursor: Qt.SizeVerCursor},
            {edge: Qt.LeftEdge | Qt.TopEdge, x: 0, y: 0, w: 6, h: 6, cursor: Qt.SizeFDiagCursor},
            {edge: Qt.RightEdge | Qt.TopEdge, x: root.width - 6, y: 0, w: 6, h: 6, cursor: Qt.SizeBDiagCursor},
            {edge: Qt.LeftEdge | Qt.BottomEdge, x: 0, y: root.height - 6, w: 6, h: 6, cursor: Qt.SizeBDiagCursor},
            {edge: Qt.RightEdge | Qt.BottomEdge, x: root.width - 6, y: root.height - 6, w: 6, h: 6, cursor: Qt.SizeFDiagCursor}
        ]
        delegate: MouseArea {
            required property var modelData
            property point dragOrigin
            property rect startBounds
            property bool systemResize: false
            z: 10; x: modelData.x; y: modelData.y; width: modelData.w; height: modelData.h
            enabled: root.visibility !== Window.Maximized
            cursorShape: modelData.cursor
            onPressed: function(mouse) {
                dragOrigin = mapToGlobal(mouse.x, mouse.y)
                startBounds = Qt.rect(root.x, root.y, root.width, root.height)
                systemResize = Qt.platform.os === "osx" ? false : root.startSystemResize(modelData.edge)
            }
            onPositionChanged: function(mouse) {
                if (!pressed || systemResize) return
                // Some Qt platform plugins do not implement startSystemResize.
                const point = mapToGlobal(mouse.x, mouse.y)
                const dx = point.x - dragOrigin.x
                const dy = point.y - dragOrigin.y
                if (modelData.edge & Qt.RightEdge) root.width = Math.max(root.minimumWidth, startBounds.width + dx)
                if (modelData.edge & Qt.BottomEdge) root.height = Math.max(root.minimumHeight, startBounds.height + dy)
                if (modelData.edge & Qt.LeftEdge) {
                    root.width = Math.max(root.minimumWidth, startBounds.width - dx)
                    root.x = startBounds.x + startBounds.width - root.width
                }
                if (modelData.edge & Qt.TopEdge) {
                    root.height = Math.max(root.minimumHeight, startBounds.height - dy)
                    root.y = startBounds.y + startBounds.height - root.height
                }
            }
        }
    }
    AppEditor { id: appEditor; host: root.host }
    DeviceDialogs { id: deviceDialogs; host: root.host }
    Component {
        id: homePage
        HomePage {
            host: root.host; editor: appEditor; dialogs: deviceDialogs
            onNavigate: function(page) { root.pageIndex = page }
            onShowHost: chrome.showHost()
        }
    }
    Component { id: componentsPage; ComponentsPage { manager: root.components } }
    Component { id: appsPage; AppsPage { host: root.host; editor: appEditor } }
    Component { id: clientsPage; ClientsPage { host: root.host; dialogs: deviceDialogs } }
    Component { id: settingsPage; SettingsPage { host: root.host; category: root.settingsCategory; searchTerm: search.text } }
    Component { id: logsPage; LogsPage { host: root.host } }
    Component {
        id: sessionsPage
        SessionsPage {
            host: root.host; dialogs: deviceDialogs
            onNavigate: function(page) { root.pageIndex = page }
            onShowHost: chrome.showHost()
            onVideoSettings: root.showVideoSettings()
        }
    }
    Component {
        id: connectionPage
        ConnectionPage {
            host: root.host
            onThemeSelected: function(dark) { preferences.magpieDarkTheme = dark; Theme.dark = dark }
        }
    }
    Component {
        id: aboutPage
        AboutPage {
            host: root.host
            updates: root.updates
            onShowNotes: function(mode) { releaseNotes.present(mode, 0) }
            onThemeSelected: function(dark) { preferences.magpieDarkTheme = dark; Theme.dark = dark }
        }
    }
}
