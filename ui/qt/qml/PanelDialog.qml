import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts

Dialog {
    id: dialog
    property string confirmText: qsTr("确认")
    property bool destructive: false
    focus: true
    padding: 26
    topPadding: 20
    spacing: 0
    font.pixelSize: Theme.bodySize
    enter: Transition {
        NumberAnimation { property: "scale"; from: 0.945; to: 1; duration: Theme.motion ? 380 : 0; easing.type: Easing.OutBack; easing.overshoot: 0.85 }
        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Theme.motion ? 180 : 0 }
    }
    onAboutToShow: {
        const confirm = standardButton(Dialog.Ok)
        const cancel = standardButton(Dialog.Cancel)
        if (confirm) {
            confirm.text = dialog.confirmText
            confirm.destructive = dialog.destructive
        }
        if (cancel) cancel.text = qsTr("取消")
    }
    background: Rectangle {
        radius: 30; border.color: Theme.dark ? "#3effffff" : Theme.border
        RectangularShadow {
            anchors.fill: parent; z: -1
            visible: GraphicsInfo.api !== GraphicsInfo.Software
            radius: parent.radius; blur: 80; offset: Qt.vector2d(0, 26); color: "#55000000"
        }
        gradient: Gradient {
            GradientStop { position: 0; color: Theme.dark ? "#313b49" : "#ffffff" }
            GradientStop { position: 1; color: Theme.dark ? "#1d222a" : "#f2f5fa" }
        }
    }
    header: RowLayout {
        visible: dialog.title !== ""
        spacing: 10
        Label {
            Layout.topMargin: 26; Layout.leftMargin: 26; Layout.fillWidth: true
            text: dialog.title; textFormat: Text.PlainText
            color: Theme.text; font.pixelSize: Window.height <= 720 ? 18 : 20; font.weight: Font.DemiBold
            wrapMode: Text.Wrap
        }
        PanelButton {
            Layout.topMargin: 26; Layout.rightMargin: 26
            implicitHeight: 32; implicitWidth: 32
            symbol: "dismiss"; Accessible.name: qsTr("关闭")
            onClicked: dialog.reject()
        }
    }
    footer: DialogActions {
        visible: dialog.standardButtons !== Dialog.NoButton
        standardButtons: dialog.standardButtons
        buttonLayout: DialogButtonBox.GnomeLayout
        onAccepted: dialog.accept()
        onRejected: dialog.reject()
    }
    Overlay.modal: Item {
        MultiEffect {
            anchors.fill: parent
            visible: GraphicsInfo.api !== GraphicsInfo.Software
            source: visible ? ApplicationWindow.contentItem : null
            autoPaddingEnabled: false
            blurEnabled: true; blur: 1; blurMax: 16
        }
        Rectangle { anchors.fill: parent; color: Theme.dark ? "#7a080d17" : "#33000000" }
    }
}
