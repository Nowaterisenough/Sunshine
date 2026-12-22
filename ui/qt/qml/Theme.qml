pragma Singleton
import QtQuick
import QtCore

QtObject {
    property bool dark: true
    readonly property string fontFamily: Qt.application.font.family
    readonly property string latinFamily: Qt.platform.os === "osx" ? ".AppleSystemUIFont" : windows ? "Segoe UI" : fontFamily
    function deviceSymbol(label) {
        if (/ipad|平板/i.test(label)) return "tablet"
        if (/book|笔记本/i.test(label)) return "laptop"
        if (/phone|手机/i.test(label)) return "phone"
        if (/tv|电视/i.test(label)) return "tv"
        return "clients"
    }
    readonly property bool windows: Qt.platform.os === "windows"
    readonly property int windowRadius: windows ? 8 : 18
    readonly property color fill: dark ? "#12d6e4ff" : "#baffffff"
    readonly property color fieldFill: dark ? "#3b020713" : "#f1f4f9"
    readonly property int bodySize: 14
    readonly property int captionSize: 13
    readonly property int cardHeight: 62
    readonly property int cardSpacing: 12
    readonly property int groupSpacing: 24
    readonly property int controlHeight: 38
    readonly property int controlRadius: 12
    readonly property color background: dark ? "#0d1119" : "#edf2f8"
    readonly property color card: dark ? "#eb202630" : "#eeffffff"
    readonly property color border: dark ? "#25e7efff" : "#2016314a"
    readonly property color divider: dark ? "#1de7efff" : "#1516314a"
    readonly property color control: dark ? "#353e4b" : "#edf1f6"
    readonly property color controlBorder: dark ? "#536071" : "#cbd3de"
    readonly property color text: dark ? "#fafbff" : "#162334"
    readonly property color muted: dark ? "#aeb7c5" : "#53637a"
    readonly property color secondary: dark ? "#d5dfec" : "#425167"
    readonly property color accent: dark ? "#a5cdff" : "#185fac"
    readonly property color accentFill: dark ? "#304664" : "#e1eeff"
    readonly property color accentText: accent
    readonly property color hover: dark ? "#1de6eeff" : "#12203859"
    readonly property color selected: dark ? "#22ffffff" : "#ffffff"
    readonly property color popup: dark ? "#252d39" : "#ffffff"
    readonly property color success: dark ? "#64ecae" : "#12724a"
    readonly property color danger: dark ? "#ff948e" : "#b23b31"
    property Settings preferences: Settings { property int motionMode: 0 }
    readonly property bool motion: preferences.motionMode === 1 || (preferences.motionMode === 0 &&
                                   Application.styleHints.accessibility.motionPreference !== Qt.ReducedMotion)
}
