import QtQuick
import QtQuick.Effects

// Time-synced lyrics as Apple shows them: left aligned (second singer on the right), the sung
// line sharp, the others dim and out of focus, each line following the scroll with its own spring.
Item {
    id: view
    property var lyrics: ({ synced: false, lines: [] })
    property real positionMs: 0
    property bool isPlaying: false
    property bool hasTrack: false
    property bool reducedMotion: false
    property bool active: true
    // Preview clips start mid-song, so the timings do not apply to them
    property bool timingValid: true
    property int fontPx: 34
    property color textColor: "#FFFFFF"
    property real sidePadding: 0
    // Where the sung line rests, as a fraction of the height
    property real anchor: 0.30
    signal seekTo(real ms)

    readonly property bool synced: !!lyrics.synced && timingValid
    readonly property bool softFocus: synced && !browsing && GraphicsInfo.api !== GraphicsInfo.Software

    // ---- clock: the player reports ~8x per second, words need every frame
    property real clock: 0
    onPositionMsChanged: {
        var drift = positionMs - clock
        clock = (!isPlaying || Math.abs(drift) > 400) ? positionMs : clock + drift * 0.2
    }
    // 60 steps a second are smooth for the words; a 240 Hz screen would draw everything four times as often
    Timer {
        property real last: 0
        interval: 16
        repeat: true
        running: view.active && view.visible && view.isPlaying && view.synced
        onRunningChanged: last = Date.now()
        onTriggered: { var now = Date.now(); view.clock += Math.min(100, now - last); last = now }
    }

    // ---- rows: lyric lines plus the "• • •" shown during long instrumental gaps
    readonly property var rows: {
        var out = [], lines = lyrics.lines || [], prevEnd = 0
        for (var i = 0; i < lines.length; i++) {
            var l = lines[i]
            if (synced && l.timeMs - prevEnd >= 5000)
                out.push({ dots: true, start: prevEnd, end: l.timeMs })
            out.push({ dots: false, start: l.timeMs, end: l.endMs, line: l })
            prevEnd = Math.max(l.timeMs, l.endMs)
        }
        // A row like the others, so it glides with them instead of jumping under the last lines
        if (out.length && lyrics.songwriters && lyrics.songwriters.length)
            out.push({ dots: false, start: Infinity, end: Infinity, credits: qsTr("Written by %1").arg(lyrics.songwriters.join(", ")) })
        return out
    }
    readonly property int current: {
        if (!synced) return -1
        // Lead a little so the line is in place when the voice starts
        var t = clock + 180, lo = 0, hi = rows.length - 1, found = -1
        while (lo <= hi) {
            var mid = (lo + hi) >> 1
            if (rows[mid].start <= t) { found = mid; lo = mid + 1 } else hi = mid - 1
        }
        return found
    }

    property bool browsing: false
    onCurrentChanged: if (!browsing) follow(true)
    onRowsChanged: { browsing = false; Qt.callLater(follow, false) }
    onHeightChanged: Qt.callLater(follow, false)
    onWidthChanged: Qt.callLater(follow, false)
    onActiveChanged: if (active) { browsing = false; clock = positionMs; Qt.callLater(follow, false) }

    // Move the list at once, then let every visible line glide from where it was (FLIP).
    // Lines further down start later, which gives Apple's cascading scroll.
    function follow(animated) {
        if (!list.count) return
        scroll.stop()
        var kids = list.contentItem.children, before = []
        for (var i = 0; i < kids.length; i++)
            if (kids[i].isLyricRow) before.push([kids[i], kids[i].y - list.contentY + kids[i].shift])
        list.activeRow = current
        list.forceLayout()
        var idx = Math.max(0, current), item = list.itemAtIndex(idx)
        if (!animated || !item) { settle.left = 8; settle.restart() }
        if (!item) {
            list.positionViewAtIndex(idx, ListView.Beginning)
            item = list.itemAtIndex(idx)
        }
        if (!item) return
        list.contentY = synced ? item.y - view.height * view.anchor : -list.topMargin
        for (var k = 0; k < before.length; k++) {
            var row = before[k][0]
            if (!row || !row.glide) continue // recycled by the list meanwhile
            var delta = before[k][1] - (row.y - list.contentY)
            row.glide(animated && !reducedMotion && Math.abs(delta) < view.height ? delta : 0,
                      Math.max(0, Math.min(8, row.rowIndex - idx + 1)) * 32)
        }
    }

    // After a jump into the middle of a song the rows get their real heights over the next frames,
    // which moves the sung line away from its place
    Timer {
        id: settle
        property int left: 0
        interval: 16
        repeat: true
        onTriggered: {
            if (--left <= 0 || view.browsing || !view.synced) { stop(); return }
            var idx = Math.max(0, view.current), item = list.itemAtIndex(idx)
            if (!item) { list.positionViewAtIndex(idx, ListView.Beginning); return }
            var want = item.y - view.height * view.anchor
            if (Math.abs(list.contentY - want) > 0.5) list.contentY = want
        }
    }

    function browse() {
        if (!synced) return
        browsing = true
        resume.restart()
    }
    Timer {
        id: resume
        interval: 3000
        onTriggered: { view.browsing = false; view.follow(true) }
    }

    FontMetrics { id: metrics; font: probe.font }
    FontMetrics { id: bgMetrics; font.family: probe.font.family; font.weight: probe.font.weight; font.pixelSize: view.fontPx * 0.58 }
    Text { id: probe; visible: false; font.family: Theme.fontDisplay; font.pixelSize: view.fontPx; font.weight: Font.Bold; font.letterSpacing: -view.fontPx * 0.012 }

    // Break timed syllables into lines that fit, never inside a word
    function wrapWords(words, fm, width) {
        var lines = [], line = [], used = 0, group = [], groupW = 0
        for (var i = 0; i < words.length; i++) {
            var w = words[i], txt = w.text + (w.trailingSpace ? " " : "")
            group.push({ text: txt, startMs: w.startMs, endMs: w.endMs })
            groupW += fm.advanceWidth(txt) + 1
            if (!w.trailingSpace && i < words.length - 1) continue
            if (line.length && used + groupW > width) { lines.push(line); line = []; used = 0 }
            line = line.concat(group); used += groupW
            group = []; groupW = 0
        }
        if (line.length) lines.push(line)
        // A space at the end would push right-aligned lines off the edge
        lines.forEach(function(l) { l[l.length - 1].text = l[l.length - 1].text.trim() })
        return lines
    }

    // While they load: lines where the lyrics will stand, the first one lit like the one being sung
    Column {
        id: bones
        x: view.sidePadding; y: view.height * view.anchor
        width: parent.width - view.sidePadding * 2
        spacing: view.fontPx * 1.15
        visible: !view.rows.length && !!view.lyrics.loading
        opacity: 0
        onVisibleChanged: if (!visible) opacity = 0
        Accessible.name: qsTr("Loading lyrics…")
        Repeater {
            model: [0.78, 0.56, 0.86, 0.64, 0.44, 0.72, 0.58, 0.8]
            Rectangle {
                width: bones.width * modelData; height: view.fontPx * 0.72; radius: height / 3
                visible: bones.y + y + height < view.height
                color: Theme.alpha(view.textColor, index === 0 ? 0.30 : Math.max(0.05, 0.17 - index * 0.016))
            }
        }
        // Lyrics that are there at once do not flash them
        SequentialAnimation {
            running: bones.visible
            PauseAnimation { duration: 90 }
            NumberAnimation { target: bones; property: "opacity"; to: 1; duration: 180; easing.type: Easing.OutCubic }
            SequentialAnimation {
                loops: view.reducedMotion ? 1 : Animation.Infinite
                NumberAnimation { target: bones; property: "opacity"; to: view.reducedMotion ? 1 : 0.5; duration: 750; easing.type: Easing.InOutSine }
                NumberAnimation { target: bones; property: "opacity"; to: 1; duration: 750; easing.type: Easing.InOutSine }
            }
        }
    }

    Column {
        anchors.centerIn: parent
        width: Math.min(parent.width - 48, 360)
        spacing: 12
        visible: !view.rows.length && !view.lyrics.loading
        SfIcon { anchors.horizontalCenter: parent.horizontalCenter; width: 34; height: 34; name: "lyrics"; color: Theme.alpha(view.textColor, 0.35) }
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: view.hasTrack ? qsTr("No lyrics for this song") : qsTr("Play a song to see its lyrics")
            font.family: Theme.fontFamily
            font.pixelSize: 15
            font.weight: Font.DemiBold
            color: Theme.alpha(view.textColor, 0.6)
        }
    }

    ListView {
        id: list
        property int activeRow: -1
        anchors.fill: parent
        clip: true
        model: view.rows
        topMargin: view.synced ? view.height * view.anchor : 28
        bottomMargin: view.synced ? view.height * 0.6 : 60
        cacheBuffer: 900
        boundsBehavior: Flickable.StopAtBounds
        onMovementStarted: view.browse()
        onMovementEnded: view.browse()
        SmoothScroll { id: scroll; flick: list; bar: false; keepPlace: false; onWheeled: view.browse() }

        delegate: Item {
            id: row
            readonly property bool isLyricRow: true
            readonly property int rowIndex: index
            readonly property var entry: modelData
            readonly property var line: modelData.line || ({ text: "", words: [], bgWords: [] })
            readonly property bool isActive: index === list.activeRow
            readonly property int distance: list.activeRow < 0 ? 0 : Math.abs(index - list.activeRow)
            readonly property bool rightSide: !!line.isDuet
            readonly property bool hovered: area.containsMouse
            readonly property real textWidth: (width - view.sidePadding * 2) * (view.hasDuet ? 0.86 : 1)
            property real shift: 0

            width: list.width
            height: modelData.credits ? credits.height + view.fontPx : modelData.dots ? (isActive ? view.fontPx * 1.9 : 0) : body.height + view.fontPx * (view.synced ? 0.82 : 0.35)
            transform: Translate { y: row.shift }

            function glide(from, delay) {
                glideAnim.stop()
                shift = from
                if (from === 0) return
                glideWait.duration = delay
                glideAnim.start()
            }
            SequentialAnimation {
                id: glideAnim
                PauseAnimation { id: glideWait }
                SpringAnimation { target: row; property: "shift"; to: 0; spring: 2.6; damping: 0.36; mass: 1.0; epsilon: 0.25 }
            }

            // Hover plate, like the row highlight in the Mac app
            Rectangle {
                anchors.fill: body
                anchors.margins: -view.fontPx * 0.28
                radius: 10
                color: Theme.alpha(view.textColor, row.hovered && view.synced ? 0.08 : 0)
            }

            Text {
                id: credits
                visible: !!modelData.credits
                x: view.sidePadding
                width: row.width - view.sidePadding * 2
                topPadding: 18
                text: modelData.credits || ""
                font.family: Theme.fontFamily
                font.pixelSize: Math.max(12, view.fontPx * 0.42)
                font.weight: Font.Medium
                color: Theme.alpha(view.textColor, 0.45)
                wrapMode: Text.WordWrap
            }

            // Instrumental gap
            Row {
                visible: !!modelData.dots && row.isActive
                x: view.sidePadding
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: -view.fontPx * 0.3
                spacing: view.fontPx * 0.24
                readonly property real progress: visible ? (view.clock - modelData.start) / Math.max(1, modelData.end - modelData.start) : 0
                scale: visible ? 1.0 + 0.07 * Math.sin(view.clock / 640) : 1 // only the shown one follows the clock
                transformOrigin: Item.Left
                Repeater {
                    model: 3
                    Rectangle {
                        width: view.fontPx * 0.36; height: width; radius: width / 2
                        color: view.textColor
                        opacity: 0.25 + 0.7 * Math.max(0, Math.min(1, parent.progress * 3 - index))
                    }
                }
            }

            Item {
                id: body
                visible: !modelData.dots && !modelData.credits
                x: row.rightSide ? row.width - view.sidePadding - width : view.sidePadding
                width: row.textWidth
                height: words.visible ? words.height : plain.height
                transformOrigin: row.rightSide ? Item.Right : Item.Left
                scale: !view.synced || row.isActive ? 1.0 : 0.975
                Behavior on scale { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }

                opacity: !view.synced ? 0.92 : row.isActive ? 1.0 : row.hovered || view.browsing ? 0.62 : row.distance === 1 ? 0.40 : 0.30
                Behavior on opacity { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }

                // Neighbouring lines fall out of focus; everything is sharp while browsing
                layer.enabled: view.softFocus && !row.isActive && !row.hovered
                layer.effect: MultiEffect {
                    blurEnabled: true
                    blurMax: 16
                    blur: Math.min(0.62, 0.10 + row.distance * 0.09) * Math.min(1, view.fontPx / 30)
                }

                Text {
                    id: plain
                    visible: !words.visible
                    width: parent.width
                    text: row.line.text
                    font: probe.font
                    color: view.textColor
                    lineHeight: 1.12
                    wrapMode: Text.WordWrap
                    horizontalAlignment: row.rightSide ? Text.AlignRight : Text.AlignLeft
                }

                Column {
                    id: words
                    visible: view.synced && row.line.words.length > 0
                    width: parent.width
                    spacing: view.fontPx * 0.06
                    Repeater {
                        model: words.visible ? view.wrapWords(row.line.words, metrics, row.textWidth) : []
                        WordRow { words: modelData; fontPx: view.fontPx }
                    }
                    Item { visible: bg.count > 0; width: 1; height: view.fontPx * 0.12 }
                    Repeater {
                        id: bg
                        model: words.visible && row.line.bgWords ? view.wrapWords(row.line.bgWords, bgMetrics, row.textWidth) : []
                        WordRow { words: modelData; fontPx: view.fontPx * 0.58; backing: true }
                    }
                }
            }

            MouseArea {
                id: area
                anchors.fill: body
                enabled: view.synced && !modelData.dots && !modelData.credits
                hoverEnabled: true
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: {
                    view.browsing = false
                    view.clock = modelData.start
                    view.seekTo(modelData.start)
                }
            }

            component WordRow: Row {
                id: wordRow
                property var words: []
                property real fontPx: 34
                property bool backing: false
                anchors.right: row.rightSide ? parent.right : undefined
                opacity: backing ? 0.75 : 1.0
                Repeater {
                    model: wordRow.words
                    Text {
                        id: word
                        readonly property real length: Math.max(80, modelData.endMs - modelData.startMs)
                        readonly property real progress: !row.isActive ? 1
                            : Math.max(0, Math.min(1, (view.clock - modelData.startMs) / length))
                        // Long held notes swell a little
                        readonly property real swell: row.isActive && length >= 1000 && progress > 0 && progress < 1
                            ? Math.sin(progress * Math.PI) * 0.02 : 0
                        text: modelData.text
                        textFormat: Text.PlainText
                        font.family: Theme.fontDisplay
                        font.pixelSize: wordRow.fontPx
                        font.weight: Font.Bold
                        font.letterSpacing: -wordRow.fontPx * 0.012
                        color: view.textColor
                        scale: 1 + swell
                        transform: Translate {
                            y: row.isActive ? -wordRow.fontPx * 0.05 * (1 - Math.pow(1 - word.progress, 2)) : 0
                            Behavior on y { enabled: !row.isActive; NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
                        }
                        layer.enabled: row.isActive
                        layer.effect: ShaderEffect {
                            property real u_progress: word.progress
                            property real u_feather: Math.min(0.9, wordRow.fontPx * 0.5 / Math.max(1, word.width))
                            property real u_dim: 0.38
                            fragmentShader: "qrc:/canto/shaders/word_fill.frag.qsb"
                        }
                    }
                }
            }
        }
    }

    readonly property bool hasDuet: (lyrics.lines || []).some(function(l) { return l.isDuet })

    // Lines fade out at both ends instead of being cut
    layer.enabled: list.count > 0 && GraphicsInfo.api !== GraphicsInfo.Software
    layer.effect: MultiEffect {
        autoPaddingEnabled: false
        maskEnabled: true
        maskSource: fade
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1.0
    }
    Item {
        id: fade
        anchors.fill: parent
        visible: false
        layer.enabled: true
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 0.12; color: "#FFFFFF" }
                GradientStop { position: 0.84; color: "#FFFFFF" }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }
    }
}
