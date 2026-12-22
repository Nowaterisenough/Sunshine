import QtQuick
import QtQuick.Effects

Item {
    id: art
    required property var host
    required property var application
    property bool banner: false
    readonly property bool desktop: !application.cmd
    readonly property bool steam: String(application.cmd || "").toLowerCase().includes("steam://open/bigpicture")
    readonly property url cover: host.coverUrl(application["image-path"] || "")
    readonly property int radius: banner ? 24 : 16
    Rectangle {
        id: mask
        anchors.fill: parent
        radius: art.radius
        layer.enabled: true
        visible: false
    }
    Item {
        anchors.fill: parent
        layer.enabled: GraphicsInfo.api !== GraphicsInfo.Software
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: mask
        }
        Rectangle {
            anchors.fill: parent
            radius: art.radius
            gradient: Gradient {
                GradientStop { position: 0; color: art.steam ? "#175e96" : "#564b81" }
                GradientStop { position: 1; color: "#102339" }
            }
            LineIcon {
                name: art.steam ? "gamepad" : "apps"; ink: "white"
                width: 36; height: 36; anchors.centerIn: parent; anchors.verticalCenterOffset: -8
            }
        }
        Image {
            visible: image.status !== Image.Ready
            anchors.fill: parent
            fillMode: Image.PreserveAspectCrop
            source: art.banner || art.desktop ? "../assets/sunrise.jpg" : ""
            mirror: true
            asynchronous: true
        }
        Image {
            id: image
            anchors.fill: parent
            source: art.cover
            sourceSize.width: art.banner ? 1920 : 540
            asynchronous: true; fillMode: Image.PreserveAspectCrop
        }
        Rectangle {
            anchors.fill: parent; radius: art.radius
            gradient: Gradient {
                orientation: art.banner ? Gradient.Horizontal : Gradient.Vertical
                GradientStop { position: 0; color: art.banner ? "#f3091624" : "transparent" }
                GradientStop { position: art.banner ? (art.width < 820 ? 0.49 : 0.34) : 0.45; color: art.banner ? "#c80a1928" : "#04081928" }
                GradientStop { position: art.banner ? 0.81 : 1; color: art.banner ? "#06091825" : "#df040b17" }
            }
        }
        Rectangle { anchors.fill: parent; radius: art.radius; color: "transparent"; border.color: "#30ffffff" }
    }
}
