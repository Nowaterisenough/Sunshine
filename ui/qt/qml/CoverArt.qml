import QtQuick
import QtQuick.Effects

Item {
    id: art
    required property var host
    required property var application
    property bool banner: false
    property bool zoom: false
    readonly property string path: application["image-path"] || ""
    readonly property bool steam: path === "steam.png" || String(application.cmd || "").toLowerCase().includes("steam://open/bigpicture")
    readonly property bool desktop: !application.cmd && !steam
    readonly property int radius: banner ? (Window.height <= 720 ? 24 : 30) : (Window.height <= 720 ? 15 : 18)
    readonly property size decodeSize: Qt.size(banner ? 1920 : 540, -1)
    readonly property url cover: steam && path === "steam.png" ? "" : host.coverUrl(path)
    readonly property bool fallback: image.status !== Image.Ready
    readonly property bool useSunrise: fallback && (banner || desktop)

    RectangularShadow {
        anchors.fill: parent
        visible: GraphicsInfo.api !== GraphicsInfo.Software
        radius: art.radius
        offset: Qt.vector2d(0, art.banner ? 12 : art.zoom ? 7 : 3)
        blur: art.banner ? 36 : art.zoom ? 18 : 12
        color: art.zoom ? "#44000000" : "#22000000"
    }
    Image {
        id: image
        visible: false
        asynchronous: true
        source: art.cover
        sourceSize: art.decodeSize
    }
    Image {
        id: sunrise
        visible: false
        asynchronous: true
        source: art.useSunrise ? "../assets/sunrise.jpg" : ""
        sourceSize: art.decodeSize
    }
    // The software renderer used by the Windows build cannot apply shader masks.
    // Clip the artwork before drawing the rounded gradients on top.
    Canvas {
        id: artwork
        transformOrigin: Item.TopLeft
        // Rasterize at twice the logical size to smooth clipped edges and fine artwork.
        width: 2 * art.width; height: 2 * art.height; scale: 0.5
        antialiasing: true
        smooth: true
        property real magnification: art.zoom && Theme.motion ? 1.05 : 1
        Behavior on magnification { NumberAnimation { duration: Theme.motion ? 460 : 0; easing.type: Easing.OutCubic } }
        onMagnificationChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        readonly property Image poster: art.useSunrise ? sunrise : image
        readonly property url texture: poster.status === Image.Ready ? poster.source : ""
        property url loaded
        onTextureChanged: {
            if (loaded.toString()) unloadImage(loaded)
            loaded = texture
            if (loaded.toString()) loadImage(loaded, art.decodeSize)
            requestPaint()
        }
        onImageLoaded: requestPaint()
        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            ctx.beginPath()
            ctx.roundedRect(0, 0, width, height, art.radius * 2, art.radius * 2)
            ctx.clip()
            if (poster.status === Image.Ready && isImageLoaded(texture)) {
                const factor = Math.max(width / poster.implicitWidth, height / poster.implicitHeight) * magnification
                const w = poster.implicitWidth * factor
                const h = poster.implicitHeight * factor
                ctx.save()
                if (art.useSunrise) {
                    ctx.translate(width, 0)
                    ctx.scale(-1, 1)
                }
                const focusX = art.banner && art.width < 860 ? 0.39 : 0.5
                ctx.drawImage(texture.toString(), (width - w) * focusX, (height - h) * (art.banner ? 0.51 : 0.5), w, h)
                ctx.restore()
            } else {
                const base = ctx.createLinearGradient(0, 0, width, height)
                base.addColorStop(0, art.steam ? "#0c1a36" : "#895fc1")
                base.addColorStop(1, art.steam ? "#15528c" : "#404588")
                ctx.fillStyle = base
                ctx.fillRect(0, 0, width, height)
                if (art.steam) {
                    const glow = ctx.createRadialGradient(width * 0.8, height * 1.1, 0, width * 0.8, height * 1.1, width * 0.69)
                    glow.addColorStop(0, "#22aae6")
                    glow.addColorStop(1, "rgba(34,170,230,0)")
                    ctx.fillStyle = glow
                    ctx.fillRect(0, 0, width, height)
                }
            }
        }
    }
    Image {
        visible: art.fallback && art.steam && !art.banner
        source: "../assets/steam-mark.svg"
        width: Math.round(art.width * 0.27); height: width; sourceSize: Qt.size(144, 144)
        anchors.centerIn: parent; anchors.verticalCenterOffset: -height * 0.11
    }
    LineIcon {
        visible: art.fallback && !art.steam && !art.useSunrise
        name: "apps"; ink: "white"
        width: 32; height: 32; anchors.centerIn: parent; anchors.verticalCenterOffset: -8
    }
    Rectangle {
        anchors.fill: parent; radius: art.radius
        gradient: Gradient {
            GradientStop { position: art.banner ? 0.48 : 0.42; color: "#00050813" }
            GradientStop { position: 0.6; color: art.banner ? "#16050c19" : "#33050813" }
            GradientStop { position: 1; color: art.banner ? "#5e050c19" : "#c9040814" }
        }
    }
    Rectangle {
        visible: art.banner
        anchors.fill: parent; radius: art.radius
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: "#f5071421" }
            GradientStop { position: art.width < 820 ? 0.36 : 0.24; color: "#df081829" }
            GradientStop { position: art.width < 820 ? 0.55 : 0.45; color: "#730b1b2c" }
            GradientStop { position: art.width < 820 ? 0.75 : 0.64; color: "#000b1b2c" }
        }
    }
    Rectangle { anchors.fill: parent; radius: art.radius; color: "transparent"; border.color: art.banner ? "#20ffffff" : "#24ffffff" }
}
