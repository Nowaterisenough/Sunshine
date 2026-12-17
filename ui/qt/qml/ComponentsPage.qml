import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ColumnLayout {
    id: page
    required property var manager
    spacing: Theme.cardSpacing
    Component.onCompleted: manager.refresh()
    readonly property var labels: ({
        ready: qsTr("已安装"), broken: qsTr("需要修复"), restart: qsTr("需要重启"),
        missing: qsTr("未安装"), unsupported: qsTr("系统不支持"),
        unknown: qsTr("检测失败"), update: qsTr("可更新")
    })
    RowLayout {
        Layout.fillWidth: true
        SectionTitle { first: true; title: qsTr("本机组件"); description: page.manager.message || (page.manager.canManage ? "" : qsTr("安装版可管理组件，便携版仅显示状态。")) }
        Item { Layout.fillWidth: true }
        PanelButton { text: page.manager.busy ? qsTr("处理中…") : qsTr("刷新"); enabled: !page.manager.busy; onClicked: page.manager.refresh() }
    }
    Repeater {
        model: [
            { key: "vdd", name: qsTr("Zako 虚拟显示"), detail: qsTr("无显示器串流、自定义分辨率和 HDR") },
            { key: "gamepad", name: qsTr("ViGEmBus 虚拟手柄"), detail: qsTr("模拟 Xbox 360 和 DualShock 4 手柄") },
            { key: "vmouse", name: qsTr("Zako 虚拟鼠标"), detail: qsTr("提供绝对坐标定位，需 Windows 11 或更高版本") },
            { key: "cable", name: qsTr("VB-CABLE 虚拟音频"), detail: qsTr("转发麦克风音频 · 在线安装") },
            { key: "ds5", name: qsTr("DualSense 扩展"), detail: qsTr("PS5 手柄辅助程序 · 在线安装，USB/IP 需单独配置") }
        ]
        delegate: SettingCard {
            id: row
            required property var modelData
            readonly property var info: page.manager.inventory[modelData.key] || ({})
            readonly property string status: info.state || ""
            readonly property bool installed: ["ready", "broken", "update"].includes(status)
            title: modelData.name + (info.version ? "   " + info.version : "")
            description: modelData.detail
            PanelText {
                text: page.labels[row.status] || (page.manager.busy ? qsTr("检测中…") : qsTr("未知"))
                color: row.status === "ready" ? Theme.success : row.status === "broken" ? Theme.danger : Theme.secondary
                font.pixelSize: 13
            }
            PanelButton {
                visible: page.manager.canManage && (row.status === "missing" || row.installed)
                enabled: !page.manager.busy
                primary: row.status !== "ready"
                text: row.status === "missing" ? qsTr("安装") : row.status === "update" ? qsTr("更新") : qsTr("修复")
                onClicked: confirm.request(row.modelData, row.installed ? "Repair" : "Install", text)
            }
            PanelButton {
                visible: page.manager.canManage && row.installed
                enabled: !page.manager.busy
                text: qsTr("卸载"); destructive: true
                onClicked: confirm.request(row.modelData, "Remove", text)
            }
        }
    }
    PanelDialog {
        id: confirm
        parent: Overlay.overlay; anchors.centerIn: parent; modal: true; width: 410
        property string key
        property string action
        function request(item, verb, label) {
            key = item.key
            action = verb
            title = qsTr("%1%2？").arg(label).arg(item.name)
            open()
        }
        standardButtons: Dialog.Ok | Dialog.Cancel
        contentItem: Label {
            text: confirm.action === "Remove" ? qsTr("卸载会影响本机使用该组件的其他软件。请先结束串流。") : qsTr("请先结束串流。Windows 将请求管理员权限，安装后可能需要重启。")
            color: Theme.text; wrapMode: Text.Wrap
        }
        onAccepted: page.manager.apply(key, action)
    }
}
