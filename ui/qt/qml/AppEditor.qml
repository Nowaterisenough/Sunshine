import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: page
    required property var host
    property int editingIndex: -1
    property int deletingIndex: -1
    function openEditor(index) {
        editingIndex = index
        const app = index >= 0 ? host.apps[index] : {}
        appName.text = app.name || ""
        command.text = app.cmd || ""
        directory.text = app["working-dir"] || ""
        imagePath.text = app["image-path"] || ""
        editor.open()
        appName.forceActiveFocus()
    }
    PanelDialog {
        id: editor
        parent: Overlay.overlay; anchors.centerIn: parent; width: Math.min(540, parent.width - 60)
        modal: true; closePolicy: Popup.NoAutoClose
        title: page.editingIndex < 0 ? qsTr("添加应用") : qsTr("编辑应用")
        contentItem: ColumnLayout {
            spacing: 6
            Label { text: qsTr("应用名称") }
            Field { id: appName; objectName: "appName"; Layout.fillWidth: true; placeholderText: qsTr("例如：桌面 / Steam Big Picture") }
            Label { text: qsTr("启动命令") }
            Field { id: command; Layout.fillWidth: true; placeholderText: qsTr("留空以串流桌面") }
            Label { text: qsTr("工作目录") }
            Field { id: directory; Layout.fillWidth: true; placeholderText: qsTr("可选") }
            Label { text: qsTr("封面文件路径") }
            Field { id: imagePath; Layout.fillWidth: true; placeholderText: qsTr("可选，本机图片路径") }
            Label { visible: host.noticeIsError; text: host.notice; color: Theme.danger; wrapMode: Text.Wrap; Layout.fillWidth: true }
        }
        footer: DialogActions {
            PanelButton {
                visible: page.editingIndex >= 0
                text: qsTr("移除应用"); destructive: true; subtle: true; symbol: "trash"
                enabled: !host.busy
                onClicked: { page.deletingIndex = page.editingIndex; deletion.open() }
            }
            PanelButton { text: qsTr("取消"); enabled: !host.busy; onClicked: editor.close() }
            PanelButton { text: host.busy ? qsTr("保存中…") : qsTr("保存"); primary: true; enabled: host.connected && !host.busy && appName.text.trim() !== ""; onClicked: host.saveApp(page.editingIndex, {"name": appName.text, "cmd": command.text, "working-dir": directory.text, "image-path": imagePath.text}) }
        }
    }
    PanelDialog {
        id: deletion
        width: 420
        parent: Overlay.overlay; anchors.centerIn: parent; modal: true
        title: qsTr("从串流列表移除应用？")
        standardButtons: Dialog.Ok | Dialog.Cancel
        contentItem: Label { text: qsTr("游戏文件不会被删除。"); wrapMode: Text.Wrap }
        onAccepted: host.deleteApp(page.deletingIndex)
    }
    Connections {
        target: host
        function onOperationSucceeded(operation) { if (operation === "apps") editor.close() }
        function onAppListInvalidated() { deletion.close(); editor.close() }
    }
}
