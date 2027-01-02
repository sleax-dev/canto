pragma Singleton
import QtQuick

QtObject {
    id: theme
    property bool dark: true

    // Set from the backend: true only when the compositor blurs behind the window
    property bool windowBlur: false
    // Track ids the library marks as favorite (rows read this, their own JSON goes stale)
    property var favorites: ({})
    // A song has one id in the library and another in the catalog
    function isFavorite(t) { return !!t && !!(favorites[t.id] || (t.appleId && favorites["am_" + t.appleId])) }

    // Apple Music Desktop surface ladder
    readonly property color bgCanvas: dark ? "#1C1C1E" : "#FFFFFF"
    // Window surfaces: translucent over the compositor blur, solid without it
    readonly property color winCanvas: alpha(bgCanvas, windowBlur ? (dark ? 0.86 : 0.88) : 1.0)
    readonly property color winSidebar: alpha(page ? pageSide : dark ? "#242426" : "#F3F5F8", windowBlur ? (dark ? 0.74 : 0.80) : 1.0)
    readonly property color winTopBar: alpha(page ? Qt.tint(page.bg, alpha(pageSide, 0.5)) : dark ? "#242428" : "#FBFBFD", windowBlur ? (dark ? 0.80 : 0.84) : 1.0)
    // In-app panels drawn over blurred content (queue drawer, context menu)
    readonly property color panelTint: page ? alpha(pageSide, 0.82) : dark ? Qt.rgba(0.14, 0.14, 0.16, 0.78) : Qt.rgba(0.98, 0.98, 0.99, 0.80)
    readonly property color pillBg: dark ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.06)

    readonly property color lcdBg: page ? alpha(textPrimary, 0.07) : dark ? "#2B2B2E" : "#F6F6F8"
    readonly property color lcdBorder: dark ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.10)
    readonly property color searchBg: page ? alpha(dark ? "#000000" : "#FFFFFF", 0.28) : dark ? "#1B1B1D" : "#FFFFFF"
    // Layers, not fixed greys: they take the color of whatever page or dialog they lie on
    readonly property color bgSurface1: dark ? Qt.rgba(1, 1, 1, 0.055) : Qt.rgba(0, 0, 0, 0.04)
    readonly property color bgSurface2: dark ? Qt.rgba(1, 1, 1, 0.11) : Qt.rgba(0, 0, 0, 0.09)
    readonly property color fieldBg: dark ? Qt.rgba(0, 0, 0, 0.24) : Qt.rgba(1, 1, 1, 0.62)
    // Drop-down lists of the standard controls have nothing behind them to show through
    readonly property color popupBg: page ? pageSide : dark ? "#28282B" : "#F5F5F7"
    readonly property color popupHover: Qt.tint(popupBg, bgSurface2)
    readonly property color bgHover: dark ? Qt.rgba(1, 1, 1, 0.065) : Qt.rgba(0, 0, 0, 0.045)
    readonly property color bgActivePill: dark ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.065)

    function alpha(c, a) {
        var col = Qt.color(c)
        return Qt.rgba(col.r, col.g, col.b, a)
    }

    // Hairlines
    readonly property color hairline: dark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.08)
    readonly property color hairlineStrong: dark ? Qt.rgba(1, 1, 1, 0.15) : Qt.rgba(0, 0, 0, 0.14)

    // Typography colors
    readonly property color textPrimary: dark ? Qt.rgba(1, 1, 1, 0.95) : Qt.rgba(0, 0, 0, 0.89)
    readonly property color textSecondary: dark ? Qt.rgba(1, 1, 1, 0.60) : Qt.rgba(0, 0, 0, 0.56)
    readonly property color textTertiary: dark ? Qt.rgba(1, 1, 1, 0.38) : Qt.rgba(0, 0, 0, 0.36)

    // Apple Music dropped its red in late 2026: system blue for state, black/white for the main buttons
    // The state color can be chosen in the settings: each name with its dark and light shade
    property string accentName: "blue"
    readonly property var accents: ({
        blue: ["#0A84FF", "#007AFF"], teal: ["#40C8E0", "#1A9BB0"], green: ["#30D158", "#28A745"],
        yellow: ["#FFD60A", "#D99E00"], orange: ["#FF9F0A", "#F08300"], red: ["#FF453A", "#F0352B"],
        pink: ["#FF5C8A", "#F0346A"], purple: ["#BF5AF2", "#A347D9"], graphite: ["#A6A6AB", "#6E6E73"]
    })
    readonly property color accent: (accents[accentName] || accents.blue)[dark ? 0 : 1]
    readonly property color accentSoft: alpha(accent, dark ? 0.20 : 0.12)
    readonly property color solidButton: dark ? "#FFFFFF" : "#000000"
    readonly property color solidButtonText: dark ? "#000000" : "#FFFFFF"
    readonly property color danger: "#FF453A"

    // Badge colors
    readonly property color badgeBg: dark ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.06)
    readonly property color badgeFg: dark ? Qt.rgba(1, 1, 1, 0.78) : Qt.rgba(0, 0, 0, 0.66)
    readonly property color hiResBg: dark ? Qt.rgba(0.96, 0.74, 0.24, 0.18) : Qt.rgba(0.85, 0.60, 0.05, 0.14)
    readonly property color hiResFg: dark ? "#F5C556" : "#9E6A00"

    // Picked at the start: SF Pro where it is installed, otherwise the Inter that comes with Canto
    readonly property string fontFamily: Qt.application.font.family
    readonly property string fontDisplay: fontFamily === "SF Pro Text" ? "SF Pro Display" : fontFamily

    // Depth: one light scrim behind dialogs and one light shadow under menus
    readonly property color scrim: dark ? Qt.rgba(0, 0, 0, 0.26) : Qt.rgba(0, 0, 0, 0.14)
    readonly property real menuShadow: dark ? 0.20 : 0.10
    // Menus and dialogs: a surface of the app with just a breath of the page behind it
    readonly property real surfaceAlpha: 0.95
    property bool reducedMotion: false
    // From the settings
    property real scrollSpeed: 1
    // Room at the end of every page for the player when it floats there
    property real bottomInset: 0
    property real lyricsScale: 1

    // What menus and dialogs blur, and the color they take: always that of what lies behind them. Main.qml sets the first three.
    property Item backdrop: null
    property var songPalette: []
    property bool playerOpen: false
    // The song's color only where the song is the background: in the full player
    readonly property color surfaceTint: playerOpen ? menuTint(songPalette) : page ? alpha(pageSide, surfaceAlpha) : menuTint([])

    // How colorless a cover is: 0 for a colorful one, 1 for black and white. Such a cover would leave
    // the player grey; like a toned photograph it takes the hue of the highlight color instead.
    function greyness(pal) {
        var most = 0
        for (var i = 0; i < (pal || []).length; i++) {
            var c = Qt.darker(pal[i], 1.0)
            most = Math.max(most, Math.max(c.r, c.g, c.b) - Math.min(c.r, c.g, c.b))
        }
        return pal && pal.length ? Math.max(0, Math.min(1, 1 - (most - 0.05) / 0.10)) : 0
    }
    readonly property real toneHue: accent.hsvSaturation > 0.2 ? (accent.hsvHue + 0.98) % 1 : 0.97
    readonly property color tone: Qt.hsva(toneHue, 0.66, 0.92, 1)

    // The app's own surface with a hint of the playing song's color
    function menuTint(pal) {
        var base = Qt.color(dark ? "#232326" : "#F7F7F9"), c = Qt.color(pal && pal.length ? pal[0] : base)
        var k = dark ? 0.16 : 0.08
        return Qt.rgba(base.r + (c.r - base.r) * k, base.g + (c.g - base.g) * k, base.b + (c.b - base.b) * k, surfaceAlpha)
    }

    // Scrolling, for the whole app (SmoothScroll and the sideways shelves read these)
    readonly property real scrollNotch: 260 * scrollSpeed      // px per mouse wheel notch
    readonly property real scrollTouchpad: 2.5 * scrollSpeed   // gain on touchpad pixels
    readonly property real scrollGlide: 14       // higher settles sooner
    function glideStep(distance, frameTime) {
        return distance * (1 - Math.exp(-scrollGlide * Math.min(0.05, Math.max(0.001, frameTime))))
    }

    // Page colors from a cover. Text on them is only ever white or black, as in Apple's 2026 design,
    // so the background has to stay dark (dark theme) or light (light theme) enough to read on.
    function pageTint(pal) {
        var bg = Qt.color(pal[0]), vivid = bg.hslHue >= 0 && bg.hslSaturation > 0.15
        var luma = 0.299 * bg.r + 0.587 * bg.g + 0.114 * bg.b
        if (dark) {
            if (luma <= 0.46) return { bg: bg, fg: Qt.color("#FFFFFF"), replaced: false }
            return { bg: vivid ? Qt.hsla(bg.hslHue, Math.min(0.45, bg.hslSaturation), 0.17, 1) : Qt.color("#232325"), fg: Qt.color("#FFFFFF"), replaced: true }
        }
        if (luma >= 0.66) return { bg: bg, fg: Qt.color("#1D1D1F"), replaced: false }
        return { bg: vivid ? Qt.hsla(bg.hslHue, Math.min(0.42, bg.hslSaturation), 0.88, 1) : Qt.color("#ECECEF"), fg: Qt.color("#1D1D1F"), replaced: true }
    }

    // The open album or playlist colors the whole window, as on the Mac. Main.qml sets this; null = neutral
    property var page: null
    property string windowColor: "page" // "page", "song" or "off"
    readonly property color iconTint: page ? page.fg : accent
    // Switches, sliders and focus rings in menus and dialogs, and the knob that stays visible on them
    readonly property color controlTint: page && !playerOpen ? page.fg : solidButton
    readonly property color controlKnob: controlTint.hslLightness > 0.72 ? "#1C1C1E" : "#FFFFFF"
    // Sidebar a step away from the page, top bar level with it
    readonly property color pageSide: page ? (dark ? Qt.lighter(page.bg, page.bg.hslLightness < 0.12 ? 1.45 : 1.18) : Qt.darker(page.bg, 1.035)) : "transparent"

    // Width of one of `count` equal tiles in a page of this width (36px margins)
    function tileWidth(pageWidth, count, gap, min, max) {
        return Math.floor(Math.max(min, Math.min(max, (pageWidth - 72 - (count - 1) * gap) / count)))
    }

    // "1 hr 25 min", for lists
    function longTime(ms) {
        var min = Math.max(1, Math.round(ms / 60000)), h = Math.floor(min / 60)
        return h ? qsTr("%1 hr %2 min").arg(h).arg(min % 60) : qsTr("%n minute(s)", "", min)
    }
    function formatTime(ms) {
        if (!ms || ms < 0) return "0:00"
        var totalSec = Math.floor(ms / 1000)
        var mins = Math.floor(totalSec / 60)
        var secs = totalSec % 60
        return mins + ":" + (secs < 10 ? "0" + secs : secs)
    }

    // Paths of this computer and addresses of files; Windows begins them with a drive
    function fileUrl(path) { return "file://" + (path[0] === "/" ? path : "/" + path.replace(/\\/g, "/")) }
    function filePath(url) { return decodeURIComponent(url.toString().replace(/^file:\/\/(\/(?=[A-Za-z]:))?/, "")) }

    function safeParseJson(str, fallback) {
        try {
            if (!str || str.length === 0) return fallback
            return JSON.parse(str)
        } catch (e) {
            return fallback
        }
    }

    // How icons move, see SfIcon
    readonly property Component iconJump: Component { SequentialAnimation { id: jump; property Item icon; running: true; onStopped: { icon.hop = 1; destroy() } NumberAnimation { target: jump.icon; property: "hop"; to: 0.82; duration: 80; easing.type: Easing.OutQuad } NumberAnimation { target: jump.icon; property: "hop"; to: 1; duration: 340; easing.type: Easing.OutBack; easing.overshoot: 3.2 } } }
    readonly property Component iconNudge: Component { SequentialAnimation { id: nudge; property Item icon; running: true; onStopped: { icon.shift = 0; destroy() } NumberAnimation { target: nudge.icon; property: "shift"; to: nudge.icon ? nudge.icon.heading * nudge.icon.width * 0.18 : 0; duration: 90; easing.type: Easing.OutQuad } NumberAnimation { target: nudge.icon; property: "shift"; to: 0; duration: 300; easing.type: Easing.OutBack; easing.overshoot: 2.4 } } }
    readonly property Component iconSpin: Component { NumberAnimation { property Item icon; target: icon; property: "turn"; from: 0; to: icon && icon.name === "settings" ? 90 : 180; duration: 460; easing.type: Easing.OutCubic; running: true; onStopped: { icon.turn = 0; destroy() } } }
    readonly property Component iconSwap: Component { NumberAnimation { property Item icon; target: icon; property: "hop"; from: 0.6; to: 1; duration: 260; easing.type: Easing.OutBack; easing.overshoot: 2; running: true; onStopped: { icon.hop = 1; destroy() } } }
}
