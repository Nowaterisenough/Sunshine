import QtQuick
import QtQuick.Controls

DialogButtonBox {
    id: buttons
    padding: 18
    spacing: 8
    background: Rectangle { color: Theme.popup; radius: 22 }
    delegate: PanelButton { primary: DialogButtonBox.buttonRole === DialogButtonBox.AcceptRole }
}
