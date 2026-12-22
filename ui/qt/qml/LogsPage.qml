import QtQuick
import QtQuick.Controls
import QtQuick.Dialogs
import QtQuick.Layouts
import QtCore

ColumnLayout {
    id: page
    required property var host
    property int level: 0
    property bool raw: false
    readonly property var labels: ({
        verbose: qsTr("详细"), debug: qsTr("调试"), info: qsTr("信息"),
        warning: qsTr("警告"), error: qsTr("错误"), fatal: qsTr("严重")
    })
    readonly property var records: {
        // Accept both Sunshine's timestamped format and short [Info] prefixes.
        const prefix = /^(?:\[(?:(?:\d{4}-\d{2}-\d{2}) )?(\d\d:\d\d:\d\d)(?:\.\d+)?\]:?\s*)?\[?(Verbose|Debug|Info|Warning|Error|Fatal)(?::|\])\s*/i
        const rows = []
        for (const line of host.logs.split("\n")) {
            const match = prefix.exec(line)
            if (match) {
                rows.push({ time: match[1] || "", severity: match[2].toLowerCase(), message: line.slice(match[0].length), original: line })
            } else if (rows.length) {
                const previous = rows[rows.length - 1]
                previous.message += "\n" + line
                previous.original += "\n" + line
            } else if (line.length) {
                rows.push({ time: "", severity: "", message: line, original: line })
            }
        }
        return rows
    }
    readonly property var filtered: {
        const term = filter.text.trim().toLowerCase()
        const severity = ["", "info", "warning", "error"][level]
        if (!severity && !term) return records
        return records.filter(row => {
            if (severity && row.severity !== severity && !(row.severity === "fatal" && severity === "error")) return false
            return !term || row.original.toLowerCase().includes(term)
        })
    }
    readonly property string emptyText: host.logs ? qsTr("没有匹配的日志") : host.connected ? qsTr("暂无日志") : qsTr("连接主机后读取日志")
    spacing: 12
    Component.onCompleted: host.refreshLogs()
    Connections { target: host; function onStateChanged() { if (host.connected) host.refreshLogs() } }
    RowLayout {
        Layout.fillWidth: true; Layout.topMargin: 14; Layout.bottomMargin: 12; spacing: 14
        SegmentedControl {
            large: true
            model: [qsTr("全部"), qsTr("信息"), qsTr("警告"), qsTr("错误")]
            currentIndex: page.level
            onActivated: function(index) { page.level = index }
        }
        Item { Layout.fillWidth: true }
        Field { id: filter; searchable: true; placeholderText: qsTr("搜索日志"); implicitWidth: 242 }
    }
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: page.raw ? 440 : Math.min(Math.max(200, Window.height - 246), Math.max(52, entries.contentHeight + 2))
        color: Theme.fill; radius: 22; border.color: Theme.border
        ListView {
            id: entries
            anchors.fill: parent; anchors.margins: 1
            visible: !page.raw
            clip: true; reuseItems: true
            model: page.filtered.slice().reverse()
            ScrollBar.vertical: ScrollBar {}
            delegate: Item {
                required property var modelData
                required property int index
                width: ListView.view.width
                height: Math.max(50, content.implicitHeight + 22)
                RowLayout {
                    id: content
                    anchors.verticalCenter: parent.verticalCenter
                    x: 22; width: parent.width - 44; spacing: 18
                    PanelText {
                        visible: text.length > 0
                        text: modelData.time; Layout.preferredWidth: 58
                        font.family: Theme.latinFamily; font.pixelSize: 13; color: Theme.muted
                    }
                    PanelText {
                        visible: text.length > 0
                        text: page.labels[modelData.severity] || ""
                        font.pixelSize: 12
                        color: modelData.severity === "warning" ? (Theme.dark ? "#ffbf66" : "#9b5700")
                             : ["error", "fatal"].includes(modelData.severity) ? Theme.danger : Theme.accent
                    }
                    PanelText {
                        Layout.fillWidth: true; wrapMode: Text.WrapAnywhere
                        text: modelData.message.trim(); color: Theme.text
                    }
                }
                Rectangle {
                    visible: index > 0
                    x: 22; width: parent.width - 44; height: 1; color: Theme.divider
                }
            }
        }
        PanelText {
            anchors.centerIn: parent; text: page.emptyText; color: Theme.muted
            visible: !page.raw && !entries.count
        }
        ScrollView {
            anchors.fill: parent; anchors.margins: 16
            visible: page.raw
            TextArea {
                readOnly: true; selectByMouse: true; textFormat: TextEdit.PlainText
                color: Theme.text; font.family: Theme.windows ? "Cascadia Mono" : "Menlo"; font.pixelSize: 12
                wrapMode: TextEdit.WrapAnywhere
                placeholderText: page.emptyText
                text: !page.raw ? "" : page.filtered === page.records ? page.host.logs : page.filtered.map(row => row.original).join("\n")
                background: null
            }
        }
    }
    RowLayout {
        Layout.fillWidth: true
        PanelButton { text: page.raw ? qsTr("返回列表") : qsTr("查看原文"); subtle: true; onClicked: page.raw = !page.raw }
        Item { Layout.fillWidth: true }
        PanelButton { text: qsTr("重新读取"); symbol: "refresh"; subtle: true; enabled: host.connected; onClicked: host.refreshLogs() }
        PanelButton {
            text: qsTr("导出日志"); enabled: host.logs !== ""; onClicked: saveDialog.open()
            ToolTip.visible: hovered
            ToolTip.text: qsTr("导出当前读取的全部日志，最多 1 MiB")
        }
    }
    FileDialog {
        id: saveDialog
        title: qsTr("导出日志")
        fileMode: FileDialog.SaveFile
        nameFilters: [qsTr("日志文件 (*.log *.txt)")]
        Component.onCompleted: selectedFile = StandardPaths.writableLocation(StandardPaths.DocumentsLocation) + "/sunshine.log"
        onAccepted: host.exportLogs(selectedFile)
    }
}
