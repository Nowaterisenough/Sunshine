import QtQuick

Rectangle {
    id: glass
    property bool selected: false
    property bool highlighted: false
    radius: height / 2
    color: selected ? (Theme.dark ? "#46e2f2ff" : "#e0ffffff")
                    : highlighted ? (Theme.dark ? "#1cffffff" : "#cfffffff")
                                  : (Theme.dark ? "#0cffffff" : "#70ffffff")
    border.color: Theme.dark ? (selected ? "#62ebf2ff" : "#2affffff") : Theme.border
    Behavior on color { ColorAnimation { duration: Theme.motion ? 180 : 0 } }
    Rectangle {
        anchors.fill: parent
        radius: parent.radius
        gradient: Gradient {
            orientation: glass.selected ? Gradient.Horizontal : Gradient.Vertical
            GradientStop { position: 0; color: glass.selected ? "#1affffff" : "#11ffffff" }
            GradientStop { position: 0.45; color: glass.selected ? "#0affffff" : "#03ffffff" }
            GradientStop { position: 1; color: glass.selected ? "#00ffffff" : "#09ffffff" }
        }
    }
}
