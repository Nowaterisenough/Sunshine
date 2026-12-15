import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

PanelDialog {
    id: sheet
    required property var updates
    required property var host
    parent: Overlay.overlay
    anchors.centerIn: parent
    width: Math.min(660, parent.width - 40)
    height: Math.min(installing ? 560 : 490, parent.height - 40)
    modal: true
    focus: true
    padding: 0
    topPadding: 0
    spacing: 0
    property string mode: "browse"
    property string offeredTag: ""
    property int before: 0
    property bool expanded: false
    property var view: ({})
    readonly property bool automatic: mode === "automatic"
    readonly property bool installing: mode === "install"
    readonly property bool downloading: mode === "download"
    readonly property bool installedOnly: automatic || before > 0
    readonly property bool multi: (view.count || 0) > 1
    readonly property bool canProceed: updates.available && offeredTag === updates.latestVersion &&
        (installing ? updates.state === "ready" && updates.canInstall : downloading && !updates.busy && updates.state !== "ready")
    readonly property string heading: (view.target || updates.currentVersion) + " " + qsTr("更新内容")

    function redraw() {
        const relevant = [Qt.platform.os === "windows" ? "windows" : "macos", "qt-ui"]
        const encoder = String(host.config.active_encoder || host.config.encoder || "").toLowerCase()
        if (encoder && encoder !== "auto") relevant.push(encoder)
        if (encoder === "amdvce" || encoder === "amd") relevant.push("amf")
        view = updates.notesView(before, installedOnly, expanded, relevant)
    }
    function chooseRange(n) {
        before = n
        expanded = false
        updates.loadNotes(installedOnly, false)
        // A cache hit is synchronous, including the first open before visible changes.
        redraw()
        list.positionViewAtBeginning()
    }
    function present(reason, n) {
        if (visible) return
        mode = reason
        offeredTag = updates.latestVersion
        quiet.checked = false
        chooseRange(n || 0)
        open()
        later.forceActiveFocus()
    }
    Connections {
        target: sheet.updates
        function onNotesChanged() { if (sheet.visible) sheet.redraw() }
    }

    header: Item {
        implicitHeight: 54
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 20
            anchors.rightMargin: 20
            spacing: 10
            PanelText {
                Layout.fillWidth: true
                text: sheet.heading
                color: Theme.text
                font.pixelSize: 14
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }
            Choice {
                id: range
                visible: sheet.mode === "browse"
                model: [qsTr("上次更新以来"), qsTr("当前版本及之前 10 个版本"), qsTr("当前版本及之前 20 个版本"),
                        qsTr("当前版本及之前 50 个版本"), qsTr("当前版本及之前 100 个版本")]
                currentIndex: [0, 10, 20, 50, 100].indexOf(sheet.before)
                implicitWidth: sheet.before ? 209 : 126
                font.pixelSize: 12
                Accessible.name: qsTr("显示的更新说明")
                onActivated: function(index) { sheet.chooseRange([0, 10, 20, 50, 100][index]) }
            }
            PanelText {
                visible: sheet.installing || sheet.downloading
                text: qsTr("当前版本 %1").arg(sheet.updates.currentVersion)
                color: Theme.muted
                font.pixelSize: 12
            }
        }
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.divider }
    }
    contentItem: ListView {
        id: list
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: sheet.view.rows || []
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
        header: Column {
            width: list.width - 40
            x: 20
            topPadding: 14
            spacing: 2
            Row {
                visible: !!sheet.view.target && (sheet.view.pending || !sheet.multi)
                spacing: 8
                PanelText {
                    text: sheet.view.target ? (sheet.multi ? sheet.view.from + " – " : "") + sheet.view.target : ""
                    color: Theme.text
                    font.pixelSize: 14
                    font.weight: Font.DemiBold
                }
                Rectangle {
                    visible: !!sheet.view.pending
                    anchors.verticalCenter: parent.verticalCenter
                    width: badge.implicitWidth + 10
                    height: 17
                    radius: 4
                    color: Theme.dark ? "#42351f" : "#fff1d2"
                    PanelText {
                        id: badge
                        anchors.centerIn: parent
                        text: qsTr("尚未安装")
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        color: Theme.dark ? "#f3bd52" : "#875712"
                    }
                }
            }
            PanelText {
                visible: sheet.multi
                text: sheet.multi ? qsTr("%1 个版本 · %2 – %3").arg(sheet.view.count).arg(sheet.view.from).arg(sheet.view.target) : ""
                color: Theme.muted
                font.pixelSize: 13
            }
            Row {
                spacing: 8
                visible: sheet.updates.notesLoading || sheet.updates.notesError !== "" || list.count === 0 || !!sheet.view.unknownBase
                PanelText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: sheet.updates.notesLoading ? qsTr("正在读取更新内容…") :
                          sheet.updates.notesError || (list.count === 0 ? qsTr("此版本没有更新说明，可在发布页查看详情。") :
                          qsTr("历史记录不含本机版本，仅列出目标版本的改动。"))
                    font.pixelSize: 12
                    color: Theme.muted
                }
                PanelButton {
                    visible: !sheet.updates.notesLoading && sheet.updates.notesError !== ""
                    text: qsTr("重试")
                    onClicked: sheet.updates.loadNotes(sheet.installedOnly, true)
                }
            }
        }
        delegate: Item {
            id: line
            required property var modelData
            readonly property bool heading: modelData.heading
            width: list.width
            height: words.implicitHeight + (heading ? 20 : 8)
            PanelText {
                visible: !line.heading
                text: "•"
                x: 24; y: 2
                font.pixelSize: 14
                color: Theme.secondary
            }
            PanelText {
                id: words
                x: line.heading ? 20 : 39
                y: line.heading ? 15 : 2
                width: Math.min(implicitWidth, line.width - x - detail.implicitWidth - 42)
                text: line.modelData.title
                wrapMode: Text.Wrap
                font.pixelSize: 13
                font.weight: line.heading ? Font.DemiBold : Font.Normal
                color: line.heading ? Theme.text : Theme.secondary
            }
            PanelText {
                id: detail
                x: words.x + words.width + (line.heading ? 7 : 12)
                anchors.baseline: words.baseline
                text: line.heading ? (sheet.multi ? String(line.modelData.count) : "") : line.modelData.version
                color: Theme.muted
                font.pixelSize: 12
            }
        }
        footer: Item {
            width: list.width
            height: sheet.view.secondary ? 50 : 14
            PanelButton {
                x: 14; y: 8
                visible: !!sheet.view.secondary
                text: sheet.expanded ? qsTr("收起其他更新") : qsTr("其他更新 (%1)").arg(sheet.view.secondary || 0)
                subtle: true
                onClicked: {
                    const position = list.contentY
                    sheet.expanded = !sheet.expanded
                    sheet.redraw()
                    list.forceLayout()
                    list.contentY = Math.min(position, list.originY + Math.max(0, list.contentHeight - list.height))
                }
            }
        }
    }
    footer: Column {
        Rectangle { width: parent.width; height: 1; color: Theme.divider }
        PanelText {
            visible: sheet.installing || sheet.downloading
            width: parent.width
            padding: 18; topPadding: 10; bottomPadding: 0
            wrapMode: Text.Wrap
            font.pixelSize: 12
            color: sheet.installing ? Theme.danger : Theme.secondary
            text: sheet.installing ? qsTr("已校验安装包。继续安装将退出控制面板，保留配置和配对，正在运行的串流会中断。") +
                (sheet.host.sessions.length ? qsTr("当前有 %1 个活动会话。").arg(sheet.host.sessions.length) : "") :
                sheet.updates.packageDescription
        }
        Item {
            width: parent.width; height: 52
            RowLayout {
                anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 20; spacing: 8
                CheckBox {
                    id: quiet
                    visible: sheet.automatic
                    text: qsTr("今天不再弹出")
                    font.pixelSize: 12
                    onToggled: sheet.updates.quietToday(checked)
                }
                PanelButton {
                    text: qsTr("发布页"); subtle: true
                    onClicked: sheet.updates.openNotesPage(sheet.view.target || "")
                }
                Item { Layout.fillWidth: true }
                PanelButton {
                    id: later
                    text: sheet.installing || sheet.downloading ? qsTr("稍后") : qsTr("关闭")
                    onClicked: sheet.close()
                    leftPadding: 8; rightPadding: 8
                    implicitWidth: contentItem.implicitWidth + 16
                    background: Rectangle {
                        radius: 6
                        color: sheet.installing || sheet.downloading ? Theme.control : Theme.accent
                    }
                    contentItem: PanelText {
                        text: later.text
                        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                        color: sheet.installing || sheet.downloading ? Theme.text : Theme.dark ? "#171722" : "#ffffff"
                        font.pixelSize: 13
                    }
                }
                PanelButton {
                    visible: sheet.installing || sheet.downloading
                    text: sheet.installing ? qsTr("继续安装") : qsTr("下载更新")
                    enabled: sheet.canProceed
                    primary: true
                    onClicked: {
                        sheet.close()
                        if (sheet.installing) sheet.updates.openDownloaded()
                        else sheet.updates.download()
                    }
                }
            }
        }
    }
}
