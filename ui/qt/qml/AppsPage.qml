import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ColumnLayout {
    id: page
    required property var host
    required property var editor
    property int filterMode: 0
    readonly property var filteredApps: host.apps.map(function(app, index) { return {application: app, originalIndex: index} }).filter(function(entry) {
        const matchesType = page.filterMode === 0 || (page.filterMode === 1 ? !entry.application.cmd : !!entry.application.cmd)
        return matchesType && String(entry.application.name || "").toLowerCase().includes(search.text.toLowerCase())
    })
    spacing: 14
    RowLayout {
        Layout.fillWidth: true
        SegmentedControl { model: [qsTr("全部"), qsTr("桌面"), qsTr("应用")]; currentIndex: page.filterMode; onActivated: function(index) { page.filterMode = index } }
        PanelText { text: qsTr("%1 个应用").arg(page.filteredApps.length); font.pixelSize: 13; color: Theme.muted; Layout.fillWidth: true }
        Field { id: search; searchable: true; Layout.preferredWidth: Math.min(280, page.width * 0.3); placeholderText: qsTr("搜索应用…") }
        PanelButton { text: qsTr("添加应用"); symbol: "add"; primary: true; enabled: host.connected && !host.busy; onClicked: page.editor.openEditor(-1) }
    }
    SettingCard { visible: page.filteredApps.length === 0; title: host.connected ? qsTr("没有匹配的应用") : qsTr("等待主机连接"); description: qsTr("添加一个应用，或更改搜索条件。"); symbol: "apps" }
    Grid {
        id: applicationGrid
        Layout.fillWidth: true
        columns: Math.max(2, Math.min(6, Math.floor((width + spacing) / 186)))
        spacing: 12
        Repeater {
            model: page.filteredApps
            delegate: AppTile {
                required property var modelData
                width: (applicationGrid.width - applicationGrid.spacing * (applicationGrid.columns - 1)) / applicationGrid.columns
                height: implicitHeight
                host: page.host
                application: modelData.application
                enabled: host.connected && !host.busy
                onEditRequested: page.editor.openEditor(modelData.originalIndex)
            }
        }
    }
}
