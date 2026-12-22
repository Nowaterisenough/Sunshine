import QtQuick

Rectangle {
    id: glass
    property bool selected: false
    property bool frosted: selected
    property bool highlighted: false
    property bool overImage: false
    readonly property bool dark: Theme.dark || overImage
    radius: height / 2
    color: selected ? (dark ? "#37ffffff" : "#d9ffffff")
                    : frosted ? (dark ? "#10ffffff" : "#66ffffff")
                    : highlighted ? (dark ? "#2bffffff" : "#d0ffffff")
                                  : (dark ? "#12ffffff" : "#80ffffff")
    border.color: dark ? (selected ? "#4bffffff" : "#29ffffff") : "#20051e40"
    Behavior on color { ColorAnimation { duration: Theme.motion ? 150 : 0 } }
    Rectangle {
        anchors.fill: parent
        radius: parent.radius
        gradient: Gradient {
            orientation: glass.selected ? Gradient.Horizontal : Gradient.Vertical
            GradientStop { position: 0; color: glass.frosted ? "#15ffffff" : glass.dark ? "#18ffffff" : "#55ffffff" }
            GradientStop { position: 0.6; color: glass.frosted ? "#09ffffff" : "#00ffffff" }
            GradientStop { position: 1; color: glass.frosted ? "#00ffffff" : "#08ffffff" }
        }
    }
    Rectangle {
        visible: !glass.frosted
        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.max(0, parent.width - parent.radius * 2)
        height: 1
        color: "#30ffffff"
    }
}
