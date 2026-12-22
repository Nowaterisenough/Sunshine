pragma Singleton
import QtQuick
import QtCore

QtObject {
    property bool dark: true
    readonly property string fontFamily: Qt.application.font.family
    readonly property bool windows: Qt.platform.os === "windows"
    readonly property int windowRadius: windows ? 8 : 18
    readonly property int pagePadding: 26
    readonly property int bodySize: 14
    readonly property int captionSize: 13
    readonly property int cardHeight: windows ? 54 : 57
    readonly property int cardSpacing: 12
    readonly property int groupSpacing: 24
    readonly property int controlHeight: 34
    readonly property int controlRadius: 12
    readonly property color background: dark ? "#0e121a" : "#edf2f8"
    readonly property color card: dark ? "#eb202630" : "#eeffffff"
    readonly property color border: dark ? "#24e3ebff" : "#2016314a"
    readonly property color divider: dark ? "#19e3ebff" : "#1516314a"
    readonly property color control: dark ? "#353e4b" : "#edf1f6"
    readonly property color controlBorder: dark ? "#536071" : "#cbd3de"
    readonly property color text: dark ? "#f9fbff" : "#162334"
    readonly property color muted: dark ? "#adb8c9" : "#53637a"
    readonly property color secondary: dark ? "#ccd5e4" : "#425167"
    readonly property color accent: dark ? "#a5cdff" : "#185fac"
    readonly property color accentFill: dark ? "#304664" : "#e1eeff"
    readonly property color accentText: accent
    readonly property color hover: dark ? "#20ffffff" : "#12203859"
    readonly property color selected: dark ? "#53606e" : "#ffffff"
    readonly property color popup: dark ? "#252d39" : "#ffffff"
    readonly property color success: dark ? "#64ecae" : "#12724a"
    readonly property color danger: dark ? "#ff948e" : "#b23b31"
    property Settings preferences: Settings { property int motionMode: 0 }
    readonly property bool motion: preferences.motionMode === 1 || (preferences.motionMode === 0 &&
                                   Application.styleHints.accessibility.motionPreference !== Qt.ReducedMotion)
}
