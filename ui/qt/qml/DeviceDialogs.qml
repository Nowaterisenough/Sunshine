import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: page
    required property var host
    property string selectedUuid: ""
    property bool removing: false
    readonly property var selectedDevice: host.clients.find(device => device.uuid === selectedUuid)
    property bool savingName: false
    function isStreaming(device) {
        return host.connected && host.sessions.some(session => session.state === "RUNNING" &&
            (session.client_uuid ? session.client_uuid === device.uuid : session.client_name === device.name))
    }
    function edit(device) {
        selectedUuid = device.uuid
        savingName = false
        removing = false
        newName.text = device.name || ""
        rename.open()
        newName.forceActiveFocus()
    }
    function toggleAccess(device) {
        savingName = false
        if (device.enabled === false) {
            removing = false
            host.setClientEnabled(device.uuid, true)
        } else {
            requestConfirmation(device, false)
        }
    }
    function requestConfirmation(device, unpair) {
        selectedUuid = device.uuid
        removing = unpair
        confirm.open()
    }
    function startPairing() {
        deviceName.clear()
        pin.clear()
        pairing.open()
        deviceName.forceActiveFocus()
    }
    PanelDialog {
        id: pairing
        title: qsTr("配对设备")
        parent: Overlay.overlay; anchors.centerIn: parent; modal: true; width: 430
        contentItem: ColumnLayout {
            spacing: 7
            Label { text: qsTr("设备名称") }
            Field {
                id: deviceName; inDialog: true; objectName: "pairName"; Layout.fillWidth: true
                enabled: !host.busy; placeholderText: qsTr("例如 iPhone")
                onAccepted: pin.forceActiveFocus()
            }
            Label { text: qsTr("Moonlight 配对码"); Layout.topMargin: 11 }
            Field {
                id: pin; inDialog: true; objectName: "pairPin"; Layout.fillWidth: true
                enabled: !host.busy; placeholderText: "0000"; maximumLength: 4
                horizontalAlignment: Text.AlignHCenter; implicitHeight: 56
                font.pixelSize: 24; font.letterSpacing: 15; leftPadding: 27
                validator: RegularExpressionValidator { regularExpression: /[0-9]{4}/ }
                inputMethodHints: Qt.ImhDigitsOnly | Qt.ImhSensitiveData
                onAccepted: if (submit.enabled) submit.click()
            }
            PanelText { visible: host.noticeIsError; text: host.notice; color: Theme.danger; Layout.fillWidth: true; wrapMode: Text.Wrap }
        }
        footer: DialogActions {
            PanelButton { text: qsTr("取消"); enabled: !host.busy; onClicked: pairing.close() }
            PanelButton {
                id: submit
                text: qsTr("配对"); primary: true
                enabled: host.connected && !host.busy && pin.acceptableInput && deviceName.text.trim() !== ""
                onClicked: host.pair(pin.text, deviceName.text)
            }
        }
    }
    PanelDialog {
        id: selectPairing
        parent: Overlay.overlay; anchors.centerIn: parent; modal: true
        title: qsTr("选择发起配对的设备")
        width: 420
        contentItem: Choice {
            id: requests
            textRole: "label"
            valueRole: "id"
            displayText: currentIndex < 0 ? qsTr("请选择设备") : currentText
        }
        footer: DialogActions {
            PanelButton { text: qsTr("取消"); onClicked: selectPairing.close() }
            PanelButton {
                text: qsTr("配对"); primary: true
                enabled: requests.currentIndex >= 0 && host.connected && !host.busy
                onClicked: {
                    selectPairing.close()
                    host.pair(pin.text, deviceName.text, requests.currentValue)
                }
            }
        }
    }
    PanelDialog {
        id: confirm
        width: 420
        parent: Overlay.overlay; anchors.centerIn: parent; modal: true
        title: page.removing ? qsTr("取消此设备的配对？") : qsTr("停用此设备？")
        standardButtons: Dialog.Ok | Dialog.Cancel
        destructive: true; confirmText: page.removing ? qsTr("取消配对") : qsTr("停用")
        contentItem: Label { text: page.removing ? qsTr("当前连接将中断，再次连接需要重新配对。") : qsTr("当前连接将中断。重新启用后可再次连接。"); wrapMode: Text.Wrap }
        onAccepted: { if (page.removing) host.unpair(page.selectedUuid); else host.setClientEnabled(page.selectedUuid, false) }
    }
    PanelDialog {
        id: rename
        width: 430
        parent: Overlay.overlay; anchors.centerIn: parent; modal: true
        title: qsTr("设备设置")
        contentItem: ColumnLayout {
            spacing: 7
            Label { text: qsTr("设备名称") }
            Field { id: newName; inDialog: true; Layout.fillWidth: true; enabled: !host.busy }
            RowLayout {
                Layout.fillWidth: true; Layout.topMargin: 22; Layout.bottomMargin: 11
                Label { text: qsTr("允许连接"); Layout.fillWidth: true }
                Toggle {
                    Accessible.name: qsTr("允许连接")
                    enabled: host.connected && !host.busy && !!page.selectedDevice
                    checked: page.selectedDevice?.enabled !== false
                    onClicked: {
                        checked = Qt.binding(() => page.selectedDevice?.enabled !== false)
                        page.toggleAccess(page.selectedDevice)
                    }
                }
            }
            PanelText { visible: host.noticeIsError; text: host.notice; color: Theme.danger; Layout.fillWidth: true; wrapMode: Text.Wrap }
        }
        footer: DialogActions {
            removeText: qsTr("取消配对")
            removeIcon: "unlink"
            removeEnabled: host.connected && !host.busy && !!page.selectedDevice
            onRemoveRequested: page.requestConfirmation(page.selectedDevice, true)
            PanelButton { text: qsTr("取消"); enabled: !host.busy; onClicked: rename.close() }
            PanelButton {
                text: qsTr("保存"); primary: true
                enabled: host.connected && !host.busy && !!page.selectedDevice && newName.text.trim() !== ""
                onClicked: {
                    if (newName.text.trim() === page.selectedDevice.name) return rename.close()
                    page.savingName = true
                    host.renameClient(page.selectedUuid, newName.text)
                }
            }
        }
    }
    Connections {
        target: host
        function onPairingSelectionRequired(pending) {
            requests.model = pending.map(entry => ({
                id: entry.id,
                label: (entry.name || qsTr("未命名设备")) + " · " + entry.address
            }))
            requests.currentIndex = -1
            selectPairing.open()
        }
        function onOperationSucceeded(operation) {
            if (operation === "pair") { pin.clear(); pairing.close() }
            if (operation === "clients" && (page.savingName || page.removing)) rename.close()
        }
    }
}
