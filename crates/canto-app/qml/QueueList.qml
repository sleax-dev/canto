import QtQuick
import QtQuick.Layouts

// Apple's single scrolling list: history above, the queue below. Used in the side panel and the full player.
Item {
    id: root
    property var queue: []
    property var history: []
    property bool autoplayEnabled: true
    property bool isPlaying: false
    property color textColor: Theme.textPrimary
    property real sidePadding: 16
    signal playIndex(int idx)
    signal removeIndex(int idx)
    signal moveIndex(int from, int to)
    signal playHistory(var track)
    signal clearQueue()
    signal toggleAutoplay()

    readonly property color dim: Theme.alpha(textColor, 0.58)
    readonly property color line: Theme.alpha(textColor, 0.12)
    property var current: ({})
    property string from: "" // album or playlist the queue came from
    property real leftMs: 0 // of the playing song
    // Oldest first, so the newest song sits right above the playing one. Below it three parts:
    // added by hand, the album or list, Autoplay.
    readonly property var rows: {
        if (!visible) return [] // a queue nobody looks at is not laid out again with every song
        var out = [], h = (history || []).slice(0, 30), q = queue || []
        if (h.length) out.push({ header: qsTr("History"), kind: "history" })
        for (var i = h.length - 1; i >= 0; i--) out.push({ track: h[i], kind: "history", idx: i })
        if (current.title) out.push({ header: qsTr("Now Playing"), kind: "now" }, { track: current, kind: "now" })
        var parts = [["user", qsTr("Added by You"), ""], ["", qsTr("Up Next"), from ? qsTr("From “%1”").arg(from) : ""], ["auto", qsTr("Autoplay"), qsTr("Similar songs")]]
        parts.forEach(function(p) {
            var at = []
            for (var k = 0; k < q.length; k++) if ((q[k].queued || "") === p[0]) at.push(k)
            if (!at.length) return
            out.push({ header: p[1], note: p[2], kind: "queue" })
            at.forEach(function(k) { out.push({ track: q[k], kind: "queue", idx: k, low: at[0], high: at[at.length - 1] }) })
        })
        return out
    }
    readonly property int queueStart: (history || []).length ? Math.min(30, history.length) + 1 : 0
    // Without Autoplay, which never ends
    readonly property string summary: {
        var own = (queue || []).filter(function(t) { return t.queued !== "auto" })
        if (!own.length || !current.title) return ""
        var ms = own.reduce(function(sum, t) { return sum + (t.durationMs || 0) }, leftMs)
        return Theme.longTime(ms) + "  ·  " + qsTr("ends at %1").arg(new Date(Date.now() + ms).toLocaleTimeString(Qt.locale(), Locale.ShortFormat))
    }
    function showQueue() { scroll.stop(); list.positionViewAtIndex(queueStart, ListView.Beginning) }
    // Once the user has scrolled, a changed queue leaves the list where it is
    property bool away: false
    onRowsChanged: if (!away) Qt.callLater(showQueue)
    onVisibleChanged: { away = false; if (visible) Qt.callLater(showQueue) }

    Rectangle {
        id: auto
        anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: root.sidePadding; rightMargin: root.sidePadding; topMargin: 14 }
        height: 32
        radius: 16
        color: root.autoplayEnabled ? Theme.alpha(root.textColor, 0.92) : Theme.alpha(root.textColor, 0.10)
        readonly property color fg: root.autoplayEnabled ? (root.textColor.hslLightness > 0.5 ? "#000000" : "#FFFFFF") : root.textColor
        Row {
            anchors.centerIn: parent
            spacing: 6
            SfIcon { anchors.verticalCenter: parent.verticalCenter; width: 17; height: 17; name: "infinity"; color: auto.fg; strokeWidth: 2 }
            Text { anchors.verticalCenter: parent.verticalCenter; text: qsTr("Autoplay"); font.family: Theme.fontFamily; font.pixelSize: 12; font.weight: Font.DemiBold; color: auto.fg }
        }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.toggleAutoplay() }
    }

    Text { visible: text.length > 0; anchors { horizontalCenter: auto.horizontalCenter; top: auto.bottom; topMargin: 9 } text: root.summary; font.family: Theme.fontFamily; font.pixelSize: 12; font.features: ({ "tnum": 1 }); color: root.dim }

    ListView {
        id: list
        SmoothScroll { id: scroll; flick: list; keepPlace: root.away; onWheeled: root.away = true }
        onMovementStarted: root.away = true
        anchors { left: parent.left; right: parent.right; top: auto.bottom; bottom: parent.bottom; topMargin: root.summary ? 30 : 8 }
        clip: true
        model: root.rows
        boundsBehavior: Flickable.StopAtBounds
        DragSort {
            id: order
            view: list
            onMoved: function(a, b) { root.away = true; root.moveIndex(a, b) }
        }
        bottomMargin: 24 + Math.max(0, height - (root.queue || []).length * 56 - 260)

        delegate: Item {
            id: entryRow
            readonly property var entry: modelData.track || ({})
            width: list.width
            height: modelData.header ? (modelData.note ? 60 : 46) : 56
            readonly property bool queued: modelData.kind === "queue" && !modelData.header
            readonly property bool held: queued && order.from === modelData.idx
            z: held ? 2 : 0

            Item {
                visible: !!modelData.header
                anchors { fill: parent; leftMargin: root.sidePadding; rightMargin: root.sidePadding }
                Text {
                    anchors { left: parent.left; bottom: parent.bottom; bottomMargin: modelData.note ? 24 : 8 }
                    text: modelData.header || ""
                    font.family: Theme.fontFamily; font.pixelSize: 15; font.weight: Font.Bold
                    color: root.textColor
                }
                Text { visible: !!modelData.note; anchors { left: parent.left; right: parent.right; bottom: parent.bottom; bottomMargin: 7 } text: modelData.note || ""; font.family: Theme.fontFamily; font.pixelSize: 12; color: root.dim; elide: Text.ElideRight }
                Text {
                    // Once, on the first part
                    visible: modelData.kind === "queue" && root.rows.findIndex(function(x) { return x.kind === "queue" }) === index
                    anchors { right: parent.right; bottom: parent.bottom; bottomMargin: 9 }
                    text: qsTr("Clear")
                    font.family: Theme.fontFamily; font.pixelSize: 13
                    color: Theme.danger
                    MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: root.clearQueue() }
                }
                Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 1; color: root.line }
            }

            Rectangle {
                visible: !modelData.header
                x: root.sidePadding - 8; width: parent.width - 2 * x; height: parent.height
                y: entryRow.queued ? order.shift(modelData.idx) : 0
                Behavior on y { enabled: order.active && !entryRow.held; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                radius: 8
                color: entryRow.held ? Theme.alpha(root.textColor, 0.16) : modelData.kind === "now" ? Theme.alpha(root.textColor, 0.07) : area.containsMouse || remove.containsMouse || grip.containsMouse ? Theme.alpha(root.textColor, 0.08) : "transparent"

                RowLayout {
                    anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                    spacing: 10
                    opacity: modelData.kind === "history" ? 0.7 : 1
                    Item {
                        Layout.preferredWidth: 40; Layout.preferredHeight: 40
                        Rectangle { anchors.fill: parent; radius: 5; color: Theme.alpha(root.textColor, 0.12) }
                        RoundedImage { anchors.fill: parent; radius: 5; source: entryRow.entry.artworkUrl || "" }
                        Rectangle { visible: modelData.kind === "now"; anchors.fill: parent; radius: 5; color: Qt.rgba(0, 0, 0, 0.45); PlayingEqBars { anchors.centerIn: parent; playing: root.isPlaying; barColor: "#FFFFFF" } }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        Text { Layout.fillWidth: true; text: entryRow.entry.title || ""; font.family: Theme.fontFamily; font.pixelSize: 13; color: root.textColor; elide: Text.ElideRight }
                        Text { Layout.fillWidth: true; text: entryRow.entry.artist || ""; font.family: Theme.fontFamily; font.pixelSize: 12; color: root.dim; elide: Text.ElideRight }
                    }
                    IconButton {
                        id: remove
                        visible: modelData.kind === "queue" && !order.active && (area.containsMouse || containsMouse || grip.containsMouse)
                        Layout.preferredWidth: 24; Layout.preferredHeight: 24
                        icon: "close"; iconSize: 12; iconColor: root.dim
                        label: qsTr("Remove from queue")
                        onClicked: root.removeIndex(modelData.idx)
                    }
                    DragHandle {
                        id: grip
                        // Only faded: hiding it, even for a moment, would drop the held mouse
                        visible: entryRow.queued
                        opacity: entryRow.held || (!order.active && (area.containsMouse || containsMouse || remove.containsMouse)) ? 1 : 0
                        sorter: order
                        row: entryRow
                        index: entryRow.queued ? modelData.idx : 0
                        low: modelData.low || 0; high: modelData.high || 0
                        color: root.dim
                    }
                }
                MouseArea {
                    id: area
                    anchors.fill: parent
                    anchors.rightMargin: modelData.kind === "queue" ? 70 : 0
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    enabled: modelData.kind !== "now"
                    onClicked: modelData.kind === "queue" ? root.playIndex(modelData.idx) : root.playHistory(entryRow.entry)
                }
            }
        }

        footer: Text {
            visible: !root.queue.length
            width: list.width
            topPadding: 26
            horizontalAlignment: Text.AlignHCenter
            text: root.autoplayEnabled ? qsTr("Similar songs will keep playing") : qsTr("The queue is empty")
            font.family: Theme.fontFamily; font.pixelSize: 13
            color: root.dim
        }
    }
}
