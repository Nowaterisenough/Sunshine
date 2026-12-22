import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Grid {
    id: devices
    required property var host
    required property var dialogs
    property bool preview: false
    readonly property bool compact: Window.height <= 720
    columns: 3
    Layout.fillWidth: true; spacing: Math.max(12, Math.min(20, Window.width * 0.014))
    Repeater {
        model: devices.preview ? devices.host.clients.slice(0, devices.columns) : devices.host.clients
        delegate: AbstractButton {
            id: device
            required property var modelData
            readonly property string name: modelData.name || qsTr("未命名设备")
            readonly property bool live: devices.dialogs.isStreaming(modelData)
            width: (devices.width - devices.spacing * (devices.columns - 1)) / devices.columns; height: devices.compact ? 68 : 83
            hoverEnabled: true; enabled: devices.host.connected && !devices.host.busy
            Accessible.name: name + " · " + status.text
            onClicked: devices.dialogs.edit(modelData)
            scale: down && Theme.motion ? 0.976 : 1
            Behavior on scale { NumberAnimation { duration: Theme.motion ? 220 : 0; easing.type: Easing.OutBack } }
            transform: Translate {
                y: device.hovered && Theme.motion ? -1 : 0
                Behavior on y { NumberAnimation { duration: Theme.motion ? 260 : 0; easing.type: Easing.OutCubic } }
            }
            background: Rectangle {
                radius: devices.compact ? 16 : 19
                color: device.hovered ? Theme.hover : Theme.fill
                border.color: device.visualFocus ? Theme.accent : Theme.border
                Behavior on color { ColorAnimation { duration: Theme.motion ? 180 : 0 } }
            }
            contentItem: RowLayout {
                spacing: devices.width < 900 ? 11 : 16
                LineIcon {
                    Layout.leftMargin: devices.width < 900 ? 15 : devices.compact ? 19 : 23; Layout.preferredWidth: 32; Layout.preferredHeight: 32
                    scale: device.hovered && Theme.motion ? 1.08 : 1
                    Behavior on scale { NumberAnimation { duration: Theme.motion ? 320 : 0; easing.type: Easing.OutBack } }
                    name: Theme.deviceSymbol(device.name)
                    ink: Theme.dark ? "#e8edf7" : Theme.secondary
                }
                ColumnLayout {
                    Layout.fillWidth: true; spacing: 4
                    PanelText { Layout.fillWidth: true; text: device.name; font.family: Theme.latinFamily; font.letterSpacing: -0.2; font.pixelSize: devices.compact ? 14 : 16; elide: Text.ElideRight; color: Theme.text; font.weight: Font.Bold }
                    Row {
                        spacing: 6
                        Rectangle { visible: device.live; width: 6; height: 6; radius: 3; color: Theme.success; anchors.verticalCenter: parent.verticalCenter }
                        PanelText {
                            id: status
                            text: device.live ? qsTr("串流中") : device.modelData.enabled === false ? qsTr("已停用") : qsTr("已配对")
                            font.pixelSize: 13; color: device.live ? Theme.success : Theme.muted
                        }
                    }
                }
                LineIcon { name: "right"; ink: Theme.dark ? "#8993a4" : Theme.muted; Layout.rightMargin: devices.compact ? 19 : 23; Layout.preferredWidth: 16; Layout.preferredHeight: 16 }
            }
        }
    }
}
