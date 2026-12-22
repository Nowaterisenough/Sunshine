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
        parent: Overlay.overlay; anchors.centerIn: parent; width: 430
        modal: true; closePolicy: Popup.NoAutoClose
        title: page.editingIndex < 0 ? qsTr("添加应用") : qsTr("编辑应用")
        contentItem: ColumnLayout {
            spacing: 7
            Label { text: qsTr("应用名称") }
            Field { inDialog: true; implicitHeight: Window.height < 560 ? 34 : 44; id: appName; objectName: "appName"; Layout.fillWidth: true; placeholderText: qsTr("例如：桌面 / Steam Big Picture") }
            Label { text: qsTr("启动命令"); Layout.topMargin: Window.height < 560 ? 0 : 11 }
            Field { inDialog: true; implicitHeight: Window.height < 560 ? 34 : 44; id: command; Layout.fillWidth: true; placeholderText: qsTr("留空以串流桌面") }
            Label { text: qsTr("工作目录"); Layout.topMargin: Window.height < 560 ? 0 : 11 }
            Field { inDialog: true; implicitHeight: Window.height < 560 ? 34 : 44; id: directory; Layout.fillWidth: true; placeholderText: qsTr("可选") }
            Label { text: qsTr("封面文件路径"); Layout.topMargin: Window.height < 560 ? 0 : 11 }
            Field { inDialog: true; implicitHeight: Window.height < 560 ? 34 : 44; id: imagePath; Layout.fillWidth: true; placeholderText: qsTr("可选，本机图片路径") }
            Label { visible: host.noticeIsError; text: host.notice; color: Theme.danger; wrapMode: Text.Wrap; Layout.fillWidth: true }
        }
        footer: DialogActions {
            removeText: page.editingIndex >= 0 ? qsTr("移除") : ""
            removeEnabled: !host.busy
            onRemoveRequested: { page.deletingIndex = page.editingIndex; deletion.open() }
            PanelButton { text: qsTr("取消"); enabled: !host.busy; onClicked: editor.close() }
            PanelButton { text: host.busy ? qsTr("保存中…") : page.editingIndex < 0 ? qsTr("添加") : qsTr("保存"); primary: true; enabled: host.connected && !host.busy && appName.text.trim() !== ""; onClicked: host.saveApp(page.editingIndex, {"name": appName.text, "cmd": command.text, "working-dir": directory.text, "image-path": imagePath.text}) }
        }
    }
    PanelDialog {
        id: deletion
        width: 430
        parent: Overlay.overlay; anchors.centerIn: parent; modal: true
        title: qsTr("从串流列表移除应用？")
        standardButtons: Dialog.Ok | Dialog.Cancel
        destructive: true; confirmText: qsTr("移除")
        contentItem: Label { text: qsTr("游戏文件不会被删除。"); wrapMode: Text.Wrap }
        onAccepted: host.deleteApp(page.deletingIndex)
    }
    Connections {
        target: host
        function onOperationSucceeded(operation) { if (operation === "apps") editor.close() }
        function onAppListInvalidated() { deletion.close(); editor.close() }
    }
}
