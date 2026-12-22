import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs as Native

ColumnLayout {
    id: page
    required property var host
    property int category: 0
    readonly property string platform: host.config.platform || ""
    property string searchTerm: ""
    readonly property bool showMotion: searchTerm.trim() ? qsTr("动态效果").includes(searchTerm.trim()) : category === 0
    readonly property var displayedOptions: {
        const term = searchTerm.trim().toLowerCase()
        const candidates = term ? groups.reduce(function(all, group) { return all.concat(group) }, []) : groups[category]
        return candidates.filter(function(option) { return !term || (option.title + " " + option.detail + " " + option.key).toLowerCase().includes(term) })
    }
    readonly property bool inputsValid: {
        for (let i = 0; i < settingRows.count; ++i) {
            const row = settingRows.itemAt(i)
            if (row && !row.valid) return false
        }
        return true
    }
    spacing: Theme.cardSpacing
    function current(key, fallback) {
        const values = host.config
        return values[key] === undefined ? String(fallback) : String(values[key])
    }
    function toggleOn(key, fallback) {
        return ["enabled", "enable", "true", "yes", "on", "1"].includes(current(key, fallback).toLowerCase())
    }
    readonly property var groups: [
        [
            {title: qsTr("主机名称"), detail: qsTr("在 Moonlight 的主机列表中显示"), key: "sunshine_name", fallback: "", type: "text"},
            {title: qsTr("日志级别"), detail: qsTr("通常使用“信息”，排查问题时可改为“调试”"), key: "min_log_level", fallback: "2", type: "choice", choices: [{text: qsTr("调试"), value: "1"}, {text: qsTr("信息"), value: "2"}, {text: qsTr("警告"), value: "3"}, {text: qsTr("错误"), value: "4"}]},
            {title: qsTr("最后一台设备断开后结束串流"), detail: qsTr("最后一个视频客户端断开后结束串流"), key: "stop_on_last_video_session", fallback: "disabled", type: "toggle"},
            {title: qsTr("串流结束时关闭应用"), detail: qsTr("自动结束串流时关闭应用，关闭此项可保留应用供重连"), key: "stop_and_terminate_on_last_video_session", fallback: "enabled", type: "toggle", requires: "stop_on_last_video_session"}
        ],
        [
            {title: qsTr("编码器"), detail: qsTr("自动选择适合此主机的编码后端"), key: "encoder", fallback: "", type: "choice", choices: encoderChoices()},
            ...(page.platform === "macos" ? [] : [{
                title: qsTr("NVENC 编码遍数"),
                detail: qsTr("自动模式下，HEVC 和 AV1 从 119.88 FPS 起使用单遍编码"),
                key: "nvenc_twopass", fallback: "quarter_res", type: "choice",
                choices: [
                    {text: qsTr("自动"), value: "auto"},
                    {text: qsTr("单遍"), value: "disabled"},
                    {text: qsTr("双遍（四分之一分辨率）"), value: "quarter_res"},
                    {text: qsTr("双遍（完整分辨率）"), value: "full_res"}
                ]
            }]),
            {title: qsTr("显示器"), detail: qsTr("留空自动选择；可填写主机显示设备 ID"), key: "output_name", fallback: "", type: "text"},
            audioSetting("audio_sink", qsTr("音频输出"), qsTr("默认跟随系统播放设备")),
            audioSetting("virtual_sink", qsTr("虚拟音频输出"), qsTr("关闭主机播放时优先使用此设备")),
            {title: qsTr("最大码率"), detail: qsTr("单位 Kbps；0 表示由客户端决定"), key: "max_bitrate", fallback: "0", type: "number", min: 0, max: 1000000},
            {title: qsTr("HEVC 支持"), detail: qsTr("客户端仍需具备对应的解码能力"), key: "hevc_mode", fallback: "0", type: "choice", choices: codecChoices()},
            {title: qsTr("AV1 支持"), detail: qsTr("需要兼容的主机编码器与客户端"), key: "av1_mode", fallback: "0", type: "choice", choices: codecChoices()},
            {title: qsTr("鼠标光标采集"), detail: qsTr("将主机光标包含在串流画面中"), key: "capture_cursor", fallback: "true", type: "toggle", boolValue: true}
        ],
        [
            {title: qsTr("键盘输入"), detail: qsTr("允许客户端发送键盘事件"), key: "keyboard", fallback: "enabled", type: "toggle"},
            {title: qsTr("鼠标输入"), detail: qsTr("允许客户端发送鼠标事件"), key: "mouse", fallback: "enabled", type: "toggle"},
            {title: qsTr("手柄输入"), detail: qsTr("允许客户端连接手柄"), key: "controller", fallback: "enabled", type: "toggle"},
            {title: qsTr("手柄类型"), detail: qsTr("自动匹配客户端的手柄能力"), key: "gamepad", fallback: "auto", type: "choice", choices: [{text: qsTr("自动"), value: "auto"}, {text: "Xbox 360", value: "x360"}, {text: "DualShock 4", value: "ds4"}, {text: "DualSense", value: "ds5"}]},
            {title: qsTr("高精度滚动"), detail: qsTr("保留触控板和滚轮的细微滚动量"), key: "high_resolution_scrolling", fallback: "enabled", type: "toggle"}
        ],
        [
            {title: qsTr("UPnP 自动映射"), detail: qsTr("请求路由器自动映射串流所需端口"), key: "upnp", fallback: "disabled", type: "toggle"},
            {title: qsTr("串流基础端口"), detail: qsTr("重启生效；管理端口为此值 + 1"), key: "port", fallback: "47989", type: "number", min: 1029, max: 65514},
            {title: qsTr("地址协议"), detail: qsTr("选择监听 IPv4 或 IPv4 + IPv6"), key: "address_family", fallback: "ipv4", type: "choice", choices: [{text: "IPv4", value: "ipv4"}, {text: "IPv4 + IPv6", value: "both"}]},
            {title: qsTr("绑定地址"), detail: qsTr("留空监听所有网卡；可填写指定网卡 IP"), key: "bind_address", fallback: "", type: "text"},
            {title: qsTr("自动发现"), detail: qsTr("允许局域网 Moonlight 通过 mDNS 发现主机"), key: "mdns_broadcast", fallback: "enabled", type: "toggle"},
            {title: qsTr("前向纠错比例"), detail: qsTr("百分比；增大可改善丢包但会占用更多带宽"), key: "fec_percentage", fallback: "20", type: "number", min: 0, max: 100}
        ]
    ]
    function codecChoices() { return [{text: qsTr("自动"), value: "0"}, {text: qsTr("禁用"), value: "1"}, {text: qsTr("8-bit"), value: "2"}, {text: qsTr("8-bit + 10-bit HDR"), value: "3"}] }
    function audioSetting(key, title, detail) {
        const options = [{text: qsTr("自动"), value: ""}]
        for (const d of (host.audioOutputs || [])) {
            if (d.id && d.name && (d.state === "active" || host.value(key, "") === d.id))
                options.push({text: d.name, value: d.id})
        }
        return {title: title, detail: detail, key: key, fallback: "",
                type: options.length > 1 ? "choice" : "text", choices: options}
    }
    function encoderChoices() {
        let choices = [{text: qsTr("自动"), value: ""}]
        if (platform === "macos") choices.push({text: "VideoToolbox", value: "videotoolbox"})
        else {
            choices.push({text: "NVIDIA NVENC", value: "nvenc"})
            if (platform === "windows") choices.push({text: "AMD AMF", value: "amdvce"}, {text: "Intel Quick Sync", value: "quicksync"})
            else choices.push({text: "VA-API", value: "vaapi"})
        }
        choices.push({text: qsTr("软件编码"), value: "software"})
        return choices
    }
    PanelText { visible: !host.connected; text: qsTr("连接主机后即可编辑设置。"); color: Theme.muted; Layout.bottomMargin: 12 }
    SettingGroup {
        visible: page.displayedOptions.length > 0 || page.showMotion
        Repeater {
            id: settingRows
            model: page.displayedOptions
            delegate: SettingCard {
                id: row
                required property var modelData
                required property int index
                grouped: true
                last: index === settingRows.count - 1 && !page.showMotion
                readonly property bool valid: !fieldLoader.item || fieldLoader.item.acceptableInput === undefined || fieldLoader.item.acceptableInput
                title: modelData.title
                description: page.category === 0 && !page.searchTerm.trim() ? "" : modelData.detail
                Accessible.description: modelData.detail
                HoverHandler { id: rowHover }
                ToolTip.visible: rowHover.hovered && !row.description && row.modelData.detail !== ""
                ToolTip.delay: 800
                ToolTip.text: row.modelData.detail
                Loader {
                    id: fieldLoader
                    enabled: host.connected && !host.busy && (!row.modelData.requires ||
                             page.toggleOn(row.modelData.requires, "disabled"))
                    sourceComponent: row.modelData.type === "toggle" ? toggleEditor : row.modelData.type === "choice" ? choiceEditor : textEditor
                }
                Component {
                    id: toggleEditor
                    Toggle {
                        Accessible.name: row.modelData.title
                        checked: page.toggleOn(row.modelData.key, row.modelData.fallback)
                        onClicked: host.setValue(row.modelData.key, row.modelData.boolValue ? String(checked) : checked ? "enabled" : "disabled")
                    }
                }
                Component {
                    id: choiceEditor
                    Choice {
                        implicitWidth: 210
                        model: row.modelData.choices
                        textRole: "text"; valueRole: "value"
                        currentIndex: {
                            const value = page.current(row.modelData.key, row.modelData.fallback)
                            return model.findIndex(function(option) { return option.value === value })
                        }
                        displayText: currentIndex < 0 ? page.current(row.modelData.key, row.modelData.fallback) : currentText
                        onActivated: host.setValue(row.modelData.key, currentValue)
                    }
                }
                Component {
                    id: textEditor
                    Field {
                        implicitWidth: 210
                        text: page.current(row.modelData.key, row.modelData.fallback)
                        placeholderText: qsTr("默认")
                        validator: row.modelData.type === "number" ? numericValidator : null
                        IntValidator { id: numericValidator; bottom: row.modelData.min || 0; top: row.modelData.max || 2147483647 }
                        onTextEdited: if (acceptableInput) host.setValue(row.modelData.key, text)
                        color: acceptableInput ? Theme.text : Theme.danger
                    }
                }
            }
        }
        SettingCard {
            title: qsTr("动态效果")
            grouped: true; last: true
            visible: page.showMotion
            SegmentedControl {
                model: [qsTr("跟随系统"), qsTr("开启"), qsTr("关闭")]
                currentIndex: Theme.preferences.motionMode
                onActivated: function(index) { Theme.preferences.motionMode = index }
            }
        }
    }
    PanelText { visible: !page.showMotion && page.displayedOptions.length === 0; text: qsTr("没有匹配的设置"); color: Theme.muted; font.pixelSize: 13; Layout.topMargin: 20 }
    Rectangle {
        visible: host.dirty || !page.inputsValid
        Layout.alignment: Qt.AlignHCenter; Layout.topMargin: 10
        implicitWidth: actions.implicitWidth + 28; implicitHeight: 54
        radius: 27; color: Theme.popup; border.color: Theme.border
        Row {
            id: actions
            x: 22; anchors.verticalCenter: parent.verticalCenter; spacing: 14
            PanelText {
                anchors.verticalCenter: parent.verticalCenter
                text: !page.inputsValid ? qsTr("请修正标红的数值") : qsTr("有未保存的更改")
                color: page.inputsValid ? Theme.muted : Theme.danger
            }
            PanelButton { anchors.verticalCenter: parent.verticalCenter; text: qsTr("还原"); subtle: true; enabled: host.dirty && !host.busy; onClicked: host.discardChanges() }
            PanelButton { text: qsTr("保存"); primary: true; enabled: page.inputsValid && host.dirty && host.connected && !host.busy; onClicked: host.saveConfig() }
        }
    }
    ColumnLayout {
        Layout.fillWidth: true
        visible: !page.searchTerm.trim() && page.category === 3 && host.connected && page.platform === "windows"
        // refreshShares emits stateChanged, which also drives the visible binding.
        onVisibleChanged: if (visible) Qt.callLater(refreshSharesIfVisible)
        function refreshSharesIfVisible() {
            if (visible && !host.busy) host.refreshShares()
        }
        SectionTitle { title: qsTr("共享文件夹"); description: qsTr("已配对设备可只读访问。旧共享或位置变化后需重新确认。") }
        Repeater {
            model: host.shares || []
            delegate: SettingCard {
                required property var modelData
                title: modelData.name
                description: modelData.path + " · " + ({ready: qsTr("已共享"), needs_confirmation: qsTr("待确认"),
                    missing: qsTr("目录不存在"), not_directory: qsTr("路径不是目录")}[modelData.status] || qsTr("暂时不可用"))
                PanelButton {
                    visible: modelData.status === "needs_confirmation"
                    text: qsTr("重新确认"); enabled: !host.busy
                    onClicked: shareDialog.ask(modelData.path, "")
                }
                PanelButton {
                    text: qsTr("撤销共享"); enabled: !host.busy; subtle: true
                    onClicked: shareDialog.ask(modelData.path, modelData.id)
                }
            }
        }
        RowLayout {
            PanelButton { text: qsTr("添加共享"); enabled: !host.busy; onClicked: folder.open() }
            PanelButton { text: qsTr("刷新"); enabled: !host.busy; subtle: true; onClicked: host.refreshShares() }
        }
    }
    Native.FolderDialog {
        id: folder; title: qsTr("选择要共享的文件夹")
        onAccepted: shareDialog.ask(selectedFolder.toString(), "")
    }
    PanelDialog {
        id: shareDialog
        property string path
        property string removeId
        function ask(directory, id) { path = directory; removeId = id; open() }
        width: Math.min(page.width, 460)
        parent: Overlay.overlay; anchors.centerIn: parent; modal: true
        title: removeId ? qsTr("撤销此共享？") : qsTr("允许已配对设备只读访问？")
        standardButtons: Dialog.Ok | Dialog.Cancel
        contentItem: Label { text: shareDialog.path; textFormat: Text.PlainText; wrapMode: Text.WrapAnywhere }
        onAccepted: removeId ? host.revokeShare(removeId) : host.shareDirectory(path)
    }
    SectionTitle { title: qsTr("服务维护"); description: qsTr("大部分设置在重启主机后完整生效。请先结束正在进行的游戏。") }
    SettingCard {
        title: qsTr("重启 Sunshine"); description: qsTr("所有客户端的当前串流连接都会中断")
        PanelButton { text: qsTr("重启主机"); enabled: host.connected && !host.busy && !host.dirty; onClicked: restartDialog.open() }
    }
    PanelDialog {
        id: restartDialog
        width: 420
        parent: Overlay.overlay; anchors.centerIn: parent; modal: true
        title: qsTr("重启 Sunshine 主机？")
        standardButtons: Dialog.Ok | Dialog.Cancel
        contentItem: Label { text: qsTr("已保存的设置将生效，当前串流会话会被断开。"); wrapMode: Text.Wrap }
        onAccepted: host.restart()
    }
}
