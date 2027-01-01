import QtQuick
import QtQuick.Shapes

// Our own line icons on a 24x24 grid, drawn as vectors so they are sharp at any size.
// bounce() is the answer to a click: arrows move their way, wheels turn, the rest hop.
Item {
    id: icon
    property string name: ""
    property color color: Theme.textSecondary
    property real strokeWidth: 1.75

    width: 16
    height: 16

    property real hop: 1
    property real turn: 0
    property real shift: 0
    readonly property int heading: name === "back" || name === "prev" || name === "chevron-left" ? -1 : name === "next" || name === "chevron-right" ? 1 : 0
    function bounce() {
        if (Theme.reducedMotion) return
        if (heading) nudge.restart()
        else if (name === "settings" || name.indexOf("repeat") === 0) spin.restart()
        else jump.restart()
    }
    // Play to pause, star to filled star: the new shape grows in
    onNameChanged: if (!Theme.reducedMotion && visible && width > 0) swap.restart()
    SequentialAnimation { id: jump; NumberAnimation { target: icon; property: "hop"; to: 0.82; duration: 80; easing.type: Easing.OutQuad } NumberAnimation { target: icon; property: "hop"; to: 1; duration: 340; easing.type: Easing.OutBack; easing.overshoot: 3.2 } }
    SequentialAnimation { id: nudge; NumberAnimation { target: icon; property: "shift"; to: icon.heading * icon.width * 0.18; duration: 90; easing.type: Easing.OutQuad } NumberAnimation { target: icon; property: "shift"; to: 0; duration: 300; easing.type: Easing.OutBack; easing.overshoot: 2.4 } }
    NumberAnimation { id: spin; target: icon; property: "turn"; from: 0; to: icon.name === "settings" ? 90 : 180; duration: 460; easing.type: Easing.OutCubic; onFinished: icon.turn = 0 }
    NumberAnimation { id: swap; target: icon; property: "hop"; from: 0.6; to: 1; duration: 260; easing.type: Easing.OutBack; easing.overshoot: 2 }

    readonly property var spec: {
        switch (icon.name) {
        case "search":
            return {
                s: "M 10.75 4.25 A 6.5 6.5 0 1 0 10.75 17.25 A 6.5 6.5 0 1 0 10.75 4.25 Z M 15.5 15.5 L 20.25 20.25",
                f: ""
            }
        case "home":
            return {
                s: "M 3.5 10.6 L 12 3.6 L 20.5 10.6 M 5.75 9.2 L 5.75 19.2 Q 5.75 20.2 6.75 20.2 L 17.25 20.2 Q 18.25 20.2 18.25 19.2 L 18.25 9.2 M 9.8 20.2 L 9.8 14.4 Q 9.8 13.6 10.6 13.6 L 13.4 13.6 Q 14.2 13.6 14.2 14.4 L 14.2 20.2",
                f: ""
            }
        case "grid":
            return {
                s: "M 4.5 5.8 Q 4.5 4.5 5.8 4.5 L 9.2 4.5 Q 10.5 4.5 10.5 5.8 L 10.5 9.2 Q 10.5 10.5 9.2 10.5 L 5.8 10.5 Q 4.5 10.5 4.5 9.2 Z M 13.5 5.8 Q 13.5 4.5 14.8 4.5 L 18.2 4.5 Q 19.5 4.5 19.5 5.8 L 19.5 9.2 Q 19.5 10.5 18.2 10.5 L 14.8 10.5 Q 13.5 10.5 13.5 9.2 Z M 4.5 14.8 Q 4.5 13.5 5.8 13.5 L 9.2 13.5 Q 10.5 13.5 10.5 14.8 L 10.5 18.2 Q 10.5 19.5 9.2 19.5 L 5.8 19.5 Q 4.5 19.5 4.5 18.2 Z M 13.5 14.8 Q 13.5 13.5 14.8 13.5 L 18.2 13.5 Q 19.5 13.5 19.5 14.8 L 19.5 18.2 Q 19.5 19.5 18.2 19.5 L 14.8 19.5 Q 13.5 19.5 13.5 18.2 Z",
                f: ""
            }
        case "radio":
            return {
                s: "M 8.2 8.2 A 5.4 5.4 0 0 0 8.2 15.8 M 15.8 8.2 A 5.4 5.4 0 0 1 15.8 15.8 M 5.2 5.4 A 9.2 9.2 0 0 0 5.2 18.6 M 18.8 5.4 A 9.2 9.2 0 0 1 18.8 18.6",
                f: "M 12 9.9 A 2.1 2.1 0 1 0 12 14.1 A 2.1 2.1 0 1 0 12 9.9 Z"
            }
        case "clock":
            return {
                s: "M 12 3.75 A 8.25 8.25 0 1 0 12 20.25 A 8.25 8.25 0 1 0 12 3.75 Z M 12 7.4 L 12 12.1 L 15.3 13.9",
                f: ""
            }
        case "user":
            return {
                s: "M 12 3.8 Q 9.2 3.8 9.2 6.8 L 9.2 11.4 Q 9.2 14.4 12 14.4 Q 14.8 14.4 14.8 11.4 L 14.8 6.8 Q 14.8 3.8 12 3.8 Z M 6.4 11.2 A 5.6 5.6 0 0 0 17.6 11.2 M 12 16.8 L 12 20.2 M 9 20.2 L 15 20.2",
                f: ""
            }
        case "albums":
            return { s: "M 4.8 10 Q 4.8 8.4 6.4 8.4 L 17.6 8.4 Q 19.2 8.4 19.2 10 L 19.2 18.6 Q 19.2 20.2 17.6 20.2 L 6.4 20.2 Q 4.8 20.2 4.8 18.6 Z M 6.6 5.6 L 17.4 5.6 M 8.6 2.9 L 15.4 2.9", f: "" }
        case "music":
            return {
                s: "M 9.6 17.2 L 9.6 6.2 L 19.2 4.3 L 19.2 15.4 M 9.6 9.6 L 19.2 7.7",
                f: "M 7.4 15.1 A 2.35 2.15 0 1 0 7.4 19.4 A 2.35 2.15 0 1 0 7.4 15.1 Z M 17.0 13.3 A 2.35 2.15 0 1 0 17.0 17.6 A 2.35 2.15 0 1 0 17.0 13.3 Z"
            }
        case "person":
            return { s: "", f: "M 12 4.6 A 3.9 3.9 0 1 0 12 12.4 A 3.9 3.9 0 1 0 12 4.6 Z M 4.6 19.4 C 4.6 15.9 7.9 14 12 14 C 16.1 14 19.4 15.9 19.4 19.4 Z" }
        case "import":
            return { s: "M 12 4 L 12 15 M 7.5 10.8 L 12 15.2 L 16.5 10.8 M 4.5 15.5 L 4.5 18 Q 4.5 19.8 6.3 19.8 L 17.7 19.8 Q 19.5 19.8 19.5 18 L 19.5 15.5", f: "" }
        case "star":
        case "star-fill":
            var star = "M 12 3.6 L 14.5 9.0 L 20.4 9.7 L 16.0 13.7 L 17.2 19.5 L 12 16.6 L 6.8 19.5 L 8.0 13.7 L 3.6 9.7 L 9.5 9.0 Z"
            return { s: star, f: icon.name === "star-fill" ? star : "" }
        case "more":
            return {
                s: "",
                f: "M 5.5 10.3 A 1.7 1.7 0 1 0 5.5 13.7 A 1.7 1.7 0 1 0 5.5 10.3 Z M 12 10.3 A 1.7 1.7 0 1 0 12 13.7 A 1.7 1.7 0 1 0 12 10.3 Z M 18.5 10.3 A 1.7 1.7 0 1 0 18.5 13.7 A 1.7 1.7 0 1 0 18.5 10.3 Z"
            }
        case "close":
            return { s: "M 6 6 L 18 18 M 18 6 L 6 18", f: "" }
        case "minimize":
            return { s: "M 5 12 L 19 12", f: "" }
        case "maximize":
            return { s: "M 5 7 Q 5 5 7 5 L 17 5 Q 19 5 19 7 L 19 17 Q 19 19 17 19 L 7 19 Q 5 19 5 17 Z", f: "" }
        case "playlist":
            return {
                s: "M 4 6.8 L 14.5 6.8 M 4 11.8 L 14.5 11.8 M 4 16.8 L 10.6 16.8 M 18.2 16.8 L 18.2 9.4 L 21 10.3",
                f: "M 16.5 15.2 A 1.9 1.75 0 1 0 16.5 18.7 A 1.9 1.75 0 1 0 16.5 15.2 Z"
            }
        case "folder":
            return {
                s: "M 3.5 7.6 Q 3.5 6.2 4.9 6.2 L 9.2 6.2 L 11.2 8.4 L 19.1 8.4 Q 20.5 8.4 20.5 9.8 L 20.5 17.4 Q 20.5 18.8 19.1 18.8 L 4.9 18.8 Q 3.5 18.8 3.5 17.4 Z",
                f: ""
            }
        case "plus":
            return {
                s: "M 12 5 L 12 19 M 5 12 L 19 12",
                f: ""
            }
        case "play":
            return {
                s: "",
                f: "M 6.8 5.2 Q 6.8 4.0 7.9 4.6 L 19.1 11.3 Q 20.1 12.0 19.1 12.7 L 7.9 19.4 Q 6.8 20.0 6.8 18.8 Z"
            }
        case "pause":
            return {
                s: "",
                f: "M 6.2 5.4 Q 6.2 4.4 7.2 4.4 L 9.4 4.4 Q 10.4 4.4 10.4 5.4 L 10.4 18.6 Q 10.4 19.6 9.4 19.6 L 7.2 19.6 Q 6.2 19.6 6.2 18.6 Z M 13.6 5.4 Q 13.6 4.4 14.6 4.4 L 16.8 4.4 Q 17.8 4.4 17.8 5.4 L 17.8 18.6 Q 17.8 19.6 16.8 19.6 L 14.6 19.6 Q 13.6 19.6 13.6 18.6 Z"
            }
        case "prev":
            return {
                s: "",
                f: "M 19.5 6.4 Q 19.5 5.4 18.6 6.0 L 11.8 11.3 Q 11.0 12.0 11.8 12.7 L 18.6 18.0 Q 19.5 18.6 19.5 17.6 Z M 11.6 6.4 Q 11.6 5.4 10.7 6.0 L 4.3 11.3 Q 3.5 12.0 4.3 12.7 L 10.7 18.0 Q 11.6 18.6 11.6 17.6 Z"
            }
        case "next":
            return {
                s: "",
                f: "M 4.5 6.4 Q 4.5 5.4 5.4 6.0 L 12.2 11.3 Q 13.0 12.0 12.2 12.7 L 5.4 18.0 Q 4.5 18.6 4.5 17.6 Z M 12.4 6.4 Q 12.4 5.4 13.3 6.0 L 19.7 11.3 Q 20.5 12.0 19.7 12.7 L 13.3 18.0 Q 12.4 18.6 12.4 17.6 Z"
            }
        case "shuffle":
            return {
                s: "M 3.8 7.5 L 7.6 7.5 Q 9.2 7.5 10.2 8.8 L 13.8 15.2 Q 14.8 16.5 16.4 16.5 L 19.8 16.5 M 3.8 16.5 L 7.6 16.5 Q 9.2 16.5 10.2 15.2 L 13.8 8.8 Q 14.8 7.5 16.4 7.5 L 19.8 7.5 M 17.3 5.1 L 20.0 7.5 L 17.3 9.9 M 17.3 14.1 L 20.0 16.5 L 17.3 18.9",
                f: ""
            }
        case "repeat":
            return {
                s: "M 17.2 4.6 L 19.8 7.1 L 17.2 9.6 M 4.4 11.4 L 4.4 9.5 Q 4.4 7.1 6.8 7.1 L 19.4 7.1 M 6.8 19.4 L 4.2 16.9 L 6.8 14.4 M 19.6 12.6 L 19.6 14.5 Q 19.6 16.9 17.2 16.9 L 4.6 16.9",
                f: ""
            }
        case "volume":
            return {
                s: "M 15.2 9.0 A 4.2 4.2 0 0 1 15.2 15.0 M 17.8 6.6 A 7.6 7.6 0 0 1 17.8 17.4",
                f: "M 3.6 9.8 Q 3.6 9.0 4.4 9.0 L 7.4 9.0 L 11.8 5.4 Q 12.8 4.6 12.8 5.9 L 12.8 18.1 Q 12.8 19.4 11.8 18.6 L 7.4 15.0 L 4.4 15.0 Q 3.6 15.0 3.6 14.2 Z"
            }
        case "volume-mute":
            return {
                s: "M 16.0 9.4 L 20.4 14.6 M 20.4 9.4 L 16.0 14.6",
                f: "M 3.6 9.8 Q 3.6 9.0 4.4 9.0 L 7.4 9.0 L 11.8 5.4 Q 12.8 4.6 12.8 5.9 L 12.8 18.1 Q 12.8 19.4 11.8 18.6 L 7.4 15.0 L 4.4 15.0 Q 3.6 15.0 3.6 14.2 Z"
            }
        case "lyrics":
            return { s: "M 4 7.6 Q 4 4.4 7.2 4.4 L 16.8 4.4 Q 20 4.4 20 7.6 L 20 13.6 Q 20 16.8 16.8 16.8 L 11.6 16.8 L 7.6 20 L 7.6 16.8 L 7.2 16.8 Q 4 16.8 4 13.6 Z M 10.4 9.8 Q 10.5 11.9 8.8 12.7 M 15.4 9.8 Q 15.5 11.9 13.8 12.7", f: "M 9.4 8.3 A 1.3 1.3 0 1 0 9.4 10.9 A 1.3 1.3 0 1 0 9.4 8.3 Z M 14.4 8.3 A 1.3 1.3 0 1 0 14.4 10.9 A 1.3 1.3 0 1 0 14.4 8.3 Z" }
        case "queue":
            return {
                s: "M 8.4 7.0 L 19.6 7.0 M 8.4 12.0 L 19.6 12.0 M 8.4 17.0 L 19.6 17.0",
                f: "M 5.0 5.9 A 1.1 1.1 0 1 0 5.0 8.1 A 1.1 1.1 0 1 0 5.0 5.9 Z M 5.0 10.9 A 1.1 1.1 0 1 0 5.0 13.1 A 1.1 1.1 0 1 0 5.0 10.9 Z M 5.0 15.9 A 1.1 1.1 0 1 0 5.0 18.1 A 1.1 1.1 0 1 0 5.0 15.9 Z"
            }
        case "eq":
            return {
                s: "M 6.0 17.6 A 7.6 7.6 0 1 1 18.0 17.6 M 8.6 14.8 A 4.2 4.2 0 1 1 15.4 14.8",
                f: "M 12.0 13.8 L 16.0 19.6 L 8.0 19.6 Z"
            }
        case "miniplayer":
            return {
                s: "M 3.6 6.8 Q 3.6 5.2 5.2 5.2 L 18.8 5.2 Q 20.4 5.2 20.4 6.8 L 20.4 17.2 Q 20.4 18.8 18.8 18.8 L 5.2 18.8 Q 3.6 18.8 3.6 17.2 Z",
                f: "M 11.4 11.2 Q 11.4 10.4 12.2 10.4 L 17.4 10.4 Q 18.2 10.4 18.2 11.2 L 18.2 15.6 Q 18.2 16.4 17.4 16.4 L 12.2 16.4 Q 11.4 16.4 11.4 15.6 Z"
            }
        case "sun":
            return {
                s: "M 12 8.2 A 3.8 3.8 0 1 0 12 15.8 A 3.8 3.8 0 1 0 12 8.2 Z M 12 3.2 L 12 5.4 M 12 18.6 L 12 20.8 M 3.2 12 L 5.4 12 M 18.6 12 L 20.8 12 M 5.8 5.8 L 7.4 7.4 M 16.6 16.6 L 18.2 18.2 M 18.2 5.8 L 16.6 7.4 M 7.4 16.6 L 5.8 18.2",
                f: ""
            }
        case "moon":
            return {
                s: "M 19.2 14.4 A 7.6 7.6 0 1 1 9.6 4.8 A 6.0 6.0 0 0 0 19.2 14.4 Z",
                f: ""
            }
        case "settings":
            return { s: "M 10.13 5.25 L 10.64 3.00 L 13.36 3.00 L 13.87 5.25 L 15.45 5.91 L 17.40 4.68 L 19.32 6.60 L 18.09 8.55 L 18.75 10.13 L 21.00 10.64 L 21.00 13.36 L 18.75 13.87 L 18.09 15.45 L 19.32 17.40 L 17.40 19.32 L 15.45 18.09 L 13.87 18.75 L 13.36 21.00 L 10.64 21.00 L 10.13 18.75 L 8.55 18.09 L 6.60 19.32 L 4.68 17.40 L 5.91 15.45 L 5.25 13.87 L 3.00 13.36 L 3.00 10.64 L 5.25 10.13 L 5.91 8.55 L 4.68 6.60 L 6.60 4.68 L 8.55 5.91 Z M 12 9 A 3 3 0 1 0 12 15 A 3 3 0 1 0 12 9 Z", f: "" }
        case "pin":
            return { s: "M 8.2 3.8 L 15.8 3.8 M 9.4 3.8 L 9.8 10 Q 6.6 11.5 6.4 14.6 L 17.6 14.6 Q 17.4 11.5 14.2 10 L 14.6 3.8 M 12 14.6 L 12 20.6", f: "" }
        case "sparkle":
            return {
                s: "M 12 3.6 Q 13.2 10.8 20.4 12 Q 13.2 13.2 12 20.4 Q 10.8 13.2 3.6 12 Q 10.8 10.8 12 3.6 Z",
                f: ""
            }
        case "info":
            return {
                s: "M 12 3.8 A 8.2 8.2 0 1 0 12 20.2 A 8.2 8.2 0 1 0 12 3.8 Z M 12 11.0 L 12 16.2",
                f: "M 12 6.8 A 1.05 1.05 0 1 0 12 8.9 A 1.05 1.05 0 1 0 12 6.8 Z"
            }
        case "camera":
            return { s: "M 3.6 9 Q 3.6 7.4 5.2 7.4 L 7.6 7.4 L 9 5.2 L 15 5.2 L 16.4 7.4 L 18.8 7.4 Q 20.4 7.4 20.4 9 L 20.4 17.2 Q 20.4 18.8 18.8 18.8 L 5.2 18.8 Q 3.6 18.8 3.6 17.2 Z M 12 9.6 A 3.3 3.3 0 1 0 12 16.2 A 3.3 3.3 0 1 0 12 9.6 Z", f: "" }
        case "lock":
            return { s: "M 8 10.6 L 8 7.6 A 4 4 0 0 1 16 7.6 L 16 10.6", f: "M 5.6 12.2 Q 5.6 10.6 7.2 10.6 L 16.8 10.6 Q 18.4 10.6 18.4 12.2 L 18.4 18.4 Q 18.4 20 16.8 20 L 7.2 20 Q 5.6 20 5.6 18.4 Z" }
        case "chevron-updown":
            return { s: "M 6.5 9 L 12 3.5 L 17.5 9 M 6.5 15 L 12 20.5 L 17.5 15", f: "" }
        case "sidebar":
            return { s: "M 3.6 7 Q 3.6 5 5.6 5 L 18.4 5 Q 20.4 5 20.4 7 L 20.4 17 Q 20.4 19 18.4 19 L 5.6 19 Q 3.6 19 3.6 17 Z M 9.4 5 L 9.4 19 M 6 8.4 L 7 8.4 M 6 11.2 L 7 11.2", f: "" }
        case "chart":
            return { s: "M 5.4 19 L 5.4 12.5 M 12 19 L 12 5 M 18.6 19 L 18.6 9.4", f: "" }
        case "disc":
            return { s: "M 12 3.8 A 8.2 8.2 0 1 0 12 20.2 A 8.2 8.2 0 1 0 12 3.8 Z M 12 9 A 3 3 0 1 0 12 15 A 3 3 0 1 0 12 9 Z", f: "M 12 11.2 A 0.8 0.8 0 1 0 12 12.8 A 0.8 0.8 0 1 0 12 11.2 Z" }
        case "picture":
            return { s: "M 4.4 7 Q 4.4 4.4 7 4.4 L 17 4.4 Q 19.6 4.4 19.6 7 L 19.6 17 Q 19.6 19.6 17 19.6 L 7 19.6 Q 4.4 19.6 4.4 17 Z", f: "" }
        case "picture-melt":
            return { s: "M 14 4.4 L 7 4.4 Q 4.4 4.4 4.4 7 L 4.4 17 Q 4.4 19.6 7 19.6 L 11 19.6 M 17.4 4.8 L 17.5 4.8 M 19.4 8.4 L 19.5 8.4 M 19.4 12.4 L 19.5 12.4 M 18 16.4 L 18.1 16.4 M 14.4 19.2 L 14.5 19.2", f: "" }
        case "grip":
            return { s: "M 5 9 L 19 9 M 5 15 L 19 15", f: "" }
        case "trash":
            return { s: "M 4.8 7 L 19.2 7 M 9.4 7 L 9.4 4.8 L 14.6 4.8 L 14.6 7 M 6.6 7 L 7.4 18.4 Q 7.5 19.8 8.9 19.8 L 15.1 19.8 Q 16.5 19.8 16.6 18.4 L 17.4 7 M 10.3 10.6 L 10.5 16.4 M 13.7 10.6 L 13.5 16.4", f: "" }
        case "pencil":
            return { s: "M 5 19 L 5.9 15.2 L 15.8 5.3 Q 16.9 4.2 18 5.3 L 18.7 6 Q 19.8 7.1 18.7 8.2 L 8.8 18.1 Z M 14.2 6.9 L 17.1 9.8", f: "" }
        case "link":
            return { s: "M 9.6 14.4 L 14.4 9.6 M 11 7.6 L 13.2 5.4 A 3.8 3.8 0 0 1 18.6 10.8 L 16.4 13 M 13 16.4 L 10.8 18.6 A 3.8 3.8 0 0 1 5.4 13.2 L 7.6 11", f: "" }
        case "keyboard":
            return { s: "M 3 8 Q 3 6.2 4.8 6.2 L 19.2 6.2 Q 21 6.2 21 8 L 21 16 Q 21 17.8 19.2 17.8 L 4.8 17.8 Q 3 17.8 3 16 Z M 8.4 14.8 L 15.6 14.8 M 6.6 9.5 L 6.7 9.5 M 10.2 9.5 L 10.3 9.5 M 13.8 9.5 L 13.9 9.5 M 17.3 9.5 L 17.4 9.5", f: "" }
        case "restore":
            return { s: "M 5 8.5 L 15.5 8.5 L 15.5 19 L 5 19 Z M 8.5 8.5 L 8.5 5 L 19 5 L 19 15.5 L 15.5 15.5", f: "" }
        case "back":
            return { s: "M 14.8 4.8 L 7.8 12 L 14.8 19.2", f: "" }
        case "chevron-right":
            return { s: "M 9 5.5 L 15.5 12 L 9 18.5", f: "" }
        case "chevron-left":
            return { s: "M 15 5.5 L 8.5 12 L 15 18.5", f: "" }
        case "chevron-down":
            return { s: "M 5.5 9 L 12 15.5 L 18.5 9", f: "" }
        case "expand":
            return { s: "M 13.8 10.2 L 19.5 4.5 M 14.6 4.5 L 19.5 4.5 L 19.5 9.4 M 10.2 13.8 L 4.5 19.5 M 9.4 19.5 L 4.5 19.5 L 4.5 14.6", f: "" }
        case "infinity":
            return { s: "M 12 12 C 10 9.2 8.6 8 6.8 8 A 4 4 0 0 0 6.8 16 C 8.6 16 10 14.8 12 12 C 14 9.2 15.4 8 17.2 8 A 4 4 0 0 1 17.2 16 C 15.4 16 14 14.8 12 12 Z", f: "" }
        case "repeat-one":
            return {
                s: "M 17.2 4.6 L 19.8 7.1 L 17.2 9.6 M 4.4 11.4 L 4.4 9.5 Q 4.4 7.1 6.8 7.1 L 19.4 7.1 M 6.8 19.4 L 4.2 16.9 L 6.8 14.4 M 19.6 12.6 L 19.6 14.5 Q 19.6 16.9 17.2 16.9 L 4.6 16.9 M 11 10.9 L 12.3 10 L 12.3 14",
                f: ""
            }
        case "hires":
            return {
                s: "M 3.8 10.8 L 3.8 13.2 M 7.9 7.8 L 7.9 16.2 M 12 4.6 L 12 19.4 M 16.1 7.8 L 16.1 16.2 M 20.2 10.4 L 20.2 13.6",
                f: ""
            }
        default:
            return { s: "", f: "" }
        }
    }

    Shape {
        anchors.centerIn: parent
        width: 24
        height: 24
        anchors.horizontalCenterOffset: icon.shift
        rotation: icon.turn
        scale: Math.min(icon.width, icon.height) / 24.0 * icon.hop
        preferredRendererType: Shape.CurveRenderer
        antialiasing: true

        ShapePath {
            strokeColor: icon.spec.s.length > 0 ? icon.color : "transparent"
            strokeWidth: icon.strokeWidth
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: icon.spec.s }
        }

        ShapePath {
            // The thin outline rounds the corners of the filled shapes
            strokeColor: icon.spec.f.length > 0 ? icon.color : "transparent"
            strokeWidth: 0.9
            joinStyle: ShapePath.RoundJoin
            fillColor: icon.spec.f.length > 0 ? icon.color : "transparent"
            PathSvg { path: icon.spec.f }
        }
    }
}
