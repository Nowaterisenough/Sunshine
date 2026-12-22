import QtQuick
import QtQuick.Controls
import QtQuick.Dialogs
import QtQuick.Layouts
import QtCore

ColumnLayout {
    id: page
    required property var host
    property int level: 0
    readonly property string filteredLogs: {
        const term = filter.text.trim().toLowerCase()
        if (!level && !term) return host.logs
        const severity = [null, "info", "warning", "error"][level]
        // A wrapped log record keeps its severity until the next timestamp.
        const prefix = /^(?:\[[\d:. -]+\]:?\s*)?\[?(Verbose|Debug|Info|Warning|Error|Fatal)(?::|\])/i
        let current = ""
        return host.logs.split("\n").filter(line => {
            if (severity) {
                const match = prefix.exec(line)
                if (match) current = match[1].toLowerCase()
                if (current !== severity && !(current === "fatal" && severity === "error")) return false
            }
            return !term || line.toLowerCase().includes(term)
        }).join("\n")
    }
    spacing: 12
    Component.onCompleted: host.refreshLogs()
    Connections { target: host; function onStateChanged() { if (host.connected) host.refreshLogs() } }
    RowLayout {
        Layout.fillWidth: true
        SegmentedControl {
            model: [qsTr("全部"), qsTr("信息"), qsTr("警告"), qsTr("错误")]
            currentIndex: page.level
            onActivated: function(index) { page.level = index }
        }
        Field { id: filter; searchable: true; placeholderText: qsTr("搜索日志"); Layout.fillWidth: true }
        PanelButton { text: qsTr("重新读取"); enabled: host.connected; onClicked: host.refreshLogs() }
        PanelButton { text: qsTr("导出日志"); enabled: host.logs !== ""; onClicked: saveDialog.open() }
    }
    Rectangle {
        Layout.fillWidth: true; implicitHeight: 440
        color: Theme.card; radius: Theme.controlRadius; border.color: Theme.border
        ScrollView {
            anchors.fill: parent; anchors.margins: 12
            TextArea {
                readOnly: true; selectByMouse: true; textFormat: TextEdit.PlainText
                color: Theme.text; font.family: Qt.platform.os === "windows" ? "Cascadia Mono" : "Menlo"; font.pixelSize: 11
                wrapMode: TextEdit.WrapAnywhere
                placeholderText: host.logs ? qsTr("没有匹配的日志") : host.connected ? qsTr("暂无日志") : qsTr("连接主机后读取日志")
                text: page.filteredLogs
                background: null
            }
        }
    }
    PanelText { text: qsTr("最多显示最近 1 MiB，导出包含当前读取的全部日志。"); color: Theme.muted; font.pixelSize: 12; Layout.fillWidth: true; wrapMode: Text.Wrap }
    FileDialog {
        id: saveDialog
        title: qsTr("导出日志")
        fileMode: FileDialog.SaveFile
        nameFilters: [qsTr("日志文件 (*.log *.txt)")]
        Component.onCompleted: selectedFile = StandardPaths.writableLocation(StandardPaths.DocumentsLocation) + "/sunshine.log"
        onAccepted: host.exportLogs(selectedFile)
    }
}
