import QtQuick

// Animated walk-through of Apple's settings page: a drawn miniature with a pointer that goes to the
// right place, and the steps lighting up along with it. Clicking a step shows that step.
Column {
    id: guide
    property bool playing: true
    property bool reducedMotion: false
    readonly property int stepLength: 3600
    readonly property var steps: [
        qsTr("Click the profile button at the bottom left and choose “Settings”. The button below takes you straight there."),
        qsTr("Scroll down to “Parental Controls”. If it asks for a passcode, enter your four digits."),
        qsTr("Turn off “Content Restrictions”. To keep them on, choose “Explicit” for Music.")
    ]
    property real t: 0
    readonly property int step: Math.min(2, Math.floor(t / stepLength))
    readonly property real local: (t - step * stepLength) / stepLength // 0..1 inside the step
    // Eased 0..1 between two moments of the current step
    function seg(a, b) { var x = Math.max(0, Math.min(1, (local - a) / (b - a))); return x * x * (3 - 2 * x) }
    function mix(a, b, f) { return a + (b - a) * f }
    function show(i) { run.stop(); t = (i + (reducedMotion ? 0.95 : 0)) * stepLength; if (!reducedMotion) run.restart() }

    spacing: 14
    Component.onCompleted: if (playing) show(0)
    onPlayingChanged: if (playing) show(0); else run.stop()

    SequentialAnimation {
        id: run
        NumberAnimation { target: guide; property: "t"; to: guide.stepLength * 3 - 1; duration: Math.max(1, guide.stepLength * 3 - guide.t) }
        PauseAnimation { duration: 900 }
        ScriptAction { script: { guide.t = 0; Qt.callLater(run.restart) } }
    }

    Rectangle {
        id: page
        width: guide.width
        height: 176
        radius: 12
        clip: true
        color: Theme.dark ? "#1B1B1D" : "#F4F4F6"
        border.width: 1
        border.color: Theme.hairlineStrong
        readonly property color line: Theme.dark ? Qt.rgba(1, 1, 1, 0.13) : Qt.rgba(0, 0, 0, 0.11)

        Rectangle {
            id: address
            width: parent.width; height: 26
            topLeftRadius: 12; topRightRadius: 12
            color: Theme.dark ? "#2C2C2F" : "#E6E6EA"
            Row { x: 10; anchors.verticalCenter: parent.verticalCenter; spacing: 5; Repeater { model: 3; Rectangle { width: 7; height: 7; radius: 4; color: page.line } } }
            Text { anchors.centerIn: parent; text: guide.step === 0 && guide.local < 0.86 ? "music.apple.com" : "music.apple.com/account/settings"; font.family: Theme.fontFamily; font.pixelSize: 11; color: Theme.textSecondary }
        }

        Item { // ---- step 1: the site, profile button and its menu
            anchors { left: parent.left; right: parent.right; top: address.bottom; bottom: parent.bottom }
            visible: guide.step === 0
            Rectangle { width: 96; height: parent.height; bottomLeftRadius: 12; color: Theme.dark ? "#242427" : "#EBEBEF" }
            Column { x: 12; y: 14; spacing: 10; Repeater { model: 4; Rectangle { width: 52 + index * 5; height: 6; radius: 3; color: page.line } } }
            Grid { x: 114; y: 16; columns: 4; spacing: 10; Repeater { model: 8; Rectangle { width: (page.width - 114 - 16 - 30) / 4; height: 52; radius: 6; color: page.line } } }
            Rectangle {
                x: 10; y: parent.height - 30; width: 78; height: 22; radius: 6
                color: guide.local > 0.26 ? Theme.accentSoft : "transparent"
                border.width: 1.5; border.color: Theme.accent
                Rectangle { x: 5; anchors.verticalCenter: parent.verticalCenter; width: 14; height: 14; radius: 7; color: Theme.accent }
                Text { x: 25; anchors.verticalCenter: parent.verticalCenter; text: qsTr("Profile"); font.family: Theme.fontFamily; font.pixelSize: 10; color: Theme.textPrimary }
            }
            Rectangle {
                x: 12; y: parent.height - 92; width: 104; height: 56; radius: 7
                opacity: guide.seg(0.34, 0.42); scale: 0.94 + 0.06 * opacity; transformOrigin: Item.BottomLeft
                color: Theme.dark ? "#3A3A3E" : "#FFFFFF"; border.width: 1; border.color: Theme.hairlineStrong
                Rectangle { x: 10; y: 12; width: 60; height: 6; radius: 3; color: page.line }
                Rectangle {
                    x: 4; y: 28; width: parent.width - 8; height: 24; radius: 5
                    color: guide.local > 0.62 ? Theme.accent : "transparent"
                    Text { x: 8; anchors.verticalCenter: parent.verticalCenter; text: qsTr("Settings"); font.family: Theme.fontFamily; font.pixelSize: 11; font.weight: Font.DemiBold; color: guide.local > 0.62 ? "#FFFFFF" : Theme.textPrimary }
                }
            }
        }

        Item { // ---- steps 2 and 3: the settings page
            anchors { left: parent.left; right: parent.right; top: address.bottom; bottom: parent.bottom }
            visible: guide.step > 0
            clip: true
            Column {
                x: 24
                width: parent.width - 48
                y: 14 - 150 * (guide.step === 1 ? guide.seg(0.15, 0.6) : 1)
                spacing: 10
                Repeater {
                    model: 2
                    Column {
                        width: parent.width; spacing: 8
                        Rectangle { width: 90; height: 8; radius: 4; color: page.line }
                        Rectangle { width: parent.width; height: 46; radius: 8; color: "transparent"; border.width: 1; border.color: page.line; Rectangle { x: 12; y: 12; width: 120; height: 6; radius: 3; color: page.line } Rectangle { x: 12; y: 27; width: 76; height: 6; radius: 3; color: page.line } }
                    }
                }
                Text { text: qsTr("Parental Controls"); font.family: Theme.fontFamily; font.pixelSize: 14; font.weight: Font.Bold; color: Theme.textPrimary }
                Rectangle {
                    width: parent.width; height: 76; radius: 8
                    readonly property bool found: guide.step === 2 || guide.local > 0.62
                    readonly property bool on: guide.step === 1 || guide.local < 0.48
                    color: found ? Theme.accentSoft : "transparent"
                    border.width: found ? 1.5 : 1; border.color: found ? Theme.accent : page.line
                    Behavior on color { ColorAnimation { duration: 200 } }
                    Text { x: 12; y: 12; text: qsTr("Content Restrictions"); font.family: Theme.fontFamily; font.pixelSize: 12; color: Theme.textPrimary }
                    Rectangle {
                        anchors { right: parent.right; rightMargin: 12 } y: 10; width: 34; height: 20; radius: 10
                        color: parent.on ? "#34C759" : page.line
                        Behavior on color { ColorAnimation { duration: 180 } }
                        Rectangle { y: 2; x: parent.parent.on ? 16 : 2; width: 16; height: 16; radius: 8; color: "#FFFFFF"; Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } } }
                    }
                    Rectangle { x: 12; y: 38; width: parent.width - 24; height: 1; color: page.line }
                    Text { x: 12; y: 49; text: qsTr("Music"); font.family: Theme.fontFamily; font.pixelSize: 12; color: Theme.textSecondary; opacity: parent.on ? 1 : 0.4 }
                    Text { anchors { right: parent.right; rightMargin: 12 } y: 49; text: parent.on ? qsTr("Clean ▾") : qsTr("Off: explicit plays"); font.family: Theme.fontFamily; font.pixelSize: 12; font.weight: parent.on ? Font.Normal : Font.DemiBold; color: parent.on ? Theme.textSecondary : Theme.textPrimary }
                }
            }
        }

        // ---- pointer, with a ring when it clicks
        Item {
            id: pointer
            readonly property var at: {
                var w = page.width, h = page.height
                if (guide.step === 0) return guide.local < 0.45 ? [guide.mix(w * 0.6, 50, guide.seg(0.04, 0.24)), guide.mix(h * 0.5, h - 17, guide.seg(0.04, 0.24))]
                                                                : [guide.mix(50, 60, guide.seg(0.45, 0.6)), guide.mix(h - 17, h - 52, guide.seg(0.45, 0.6))]
                if (guide.step === 1) return [guide.mix(60, w * 0.5, guide.seg(0, 0.14)), guide.mix(h - 52, h * 0.55, guide.seg(0, 0.14))]
                return [guide.mix(w * 0.5, w - 52, guide.seg(0.08, 0.4)), guide.mix(h * 0.55, 90, guide.seg(0.08, 0.4))]
            }
            readonly property real clickAt: guide.step === 0 ? (guide.local < 0.5 ? 0.28 : 0.68) : guide.step === 2 ? 0.45 : 9
            x: at[0]; y: at[1]
            Rectangle {
                readonly property real p: Math.max(0, Math.min(1, (guide.local - pointer.clickAt) / 0.13))
                anchors.centerIn: parent
                width: 8 + 30 * p; height: width; radius: width / 2
                color: "transparent"; border.width: 2; border.color: Theme.accent
                opacity: p > 0 && p < 1 ? 1 - p : 0
            }
            Canvas {
                width: 16; height: 20
                onPaint: {
                    var c = getContext("2d"); c.reset()
                    c.beginPath(); c.moveTo(1, 1); c.lineTo(1, 15.5); c.lineTo(4.9, 12); c.lineTo(7.6, 18); c.lineTo(10.2, 16.8); c.lineTo(7.6, 11); c.lineTo(12.6, 10.6); c.closePath()
                    c.fillStyle = "#FFFFFF"; c.fill(); c.lineWidth = 1.1; c.strokeStyle = "#000000"; c.stroke()
                }
            }
        }
    }

    Column {
        width: parent.width
        spacing: 2
        Repeater {
            model: guide.steps
            Rectangle {
                readonly property bool on: index === guide.step
                width: guide.width
                height: Math.max(34, words.implicitHeight + 12)
                radius: 8
                color: on ? Theme.bgActivePill : tap.containsMouse ? Theme.bgHover : "transparent"
                Behavior on color { ColorAnimation { duration: 180 } }
                Rectangle {
                    x: 8; y: 7; width: 20; height: 20; radius: 10
                    color: parent.on ? Theme.accent : Theme.bgSurface2
                    Text { anchors.centerIn: parent; text: index + 1; font.family: Theme.fontFamily; font.pixelSize: 11; font.weight: Font.Bold; color: parent.parent.on ? "#FFFFFF" : Theme.textSecondary }
                }
                Text { id: words; anchors { left: parent.left; right: parent.right; leftMargin: 38; rightMargin: 10; verticalCenter: parent.verticalCenter } text: modelData; font.family: Theme.fontFamily; font.pixelSize: 12; lineHeight: 1.12; color: parent.on ? Theme.textPrimary : Theme.textSecondary; wrapMode: Text.WordWrap }
                MouseArea { id: tap; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: guide.show(index) }
            }
        }
    }
}
