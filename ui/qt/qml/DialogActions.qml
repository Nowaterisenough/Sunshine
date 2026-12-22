import QtQuick
import QtQuick.Controls

DialogButtonBox {
    id: buttons
    property string removeText: ""
    property string removeIcon: "trash"
    property bool removeEnabled: true
    signal removeRequested()
    padding: 26; topPadding: 0
    spacing: 10
    alignment: Qt.AlignRight
    background: Item {
        PanelButton {
            visible: buttons.removeText !== ""
            enabled: buttons.removeEnabled
            text: buttons.removeText
            symbol: buttons.removeIcon
            destructive: true; subtle: true
            x: buttons.leftPadding - 10; y: 5
            onClicked: buttons.removeRequested()
        }
    }
    delegate: PanelButton { primary: DialogButtonBox.buttonRole === DialogButtonBox.AcceptRole }
}
