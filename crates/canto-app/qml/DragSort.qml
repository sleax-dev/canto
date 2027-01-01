import QtQuick

// Moves a row of a list by hand. Rows only shift on screen; the list changes once, on release.
// The list asks `shift(i)` for each row and puts a DragHandle on it. All positions are content positions.
Item {
    id: sort
    property Flickable view: null
    property real rowHeight: 56
    property int count: 0
    property real firstY: 0 // where row 0 starts; known from the row that is grabbed
    property int from: -1
    property real pointer: 0
    property real grabbed: 0
    readonly property bool active: from >= 0
    readonly property real dragTop: active && view ? pointer + view.contentY - grabbed : 0
    readonly property int to: active ? Math.max(0, Math.min(count - 1, Math.round((dragTop - firstY) / rowHeight))) : -1
    signal moved(int from, int to)

    property real cached: 0
    function start(index, y, row) {
        // The grabbed row must outlive being scrolled out of sight
        cached = view.cacheBuffer
        view.cacheBuffer = 100000
        firstY = row.y - index * rowHeight
        pointer = y
        grabbed = y + view.contentY - row.y
        from = index
    }
    function finish(keep) {
        var a = from, b = to
        from = -1
        view.cacheBuffer = cached
        if (keep && a !== b && a >= 0) moved(a, b)
    }
    function shift(i) {
        if (!active) return 0
        if (i === from) return Math.max(0, Math.min((count - 1) * rowHeight, dragTop - firstY)) - from * rowHeight
        if (i > from && i <= to) return -rowHeight
        if (i < from && i >= to) return rowHeight
        return 0
    }

    // Near an edge the list moves along
    FrameAnimation {
        running: sort.active
        onTriggered: {
            var v = sort.view, edge = 44
            var push = sort.pointer < edge ? sort.pointer - edge : sort.pointer > v.height - edge ? sort.pointer - v.height + edge : 0
            if (push === 0) return
            var last = Math.max(v.contentY, sort.firstY + sort.count * sort.rowHeight - v.height)
            v.contentY = Math.max(v.originY, Math.min(last, v.contentY + push * 12 * frameTime))
        }
    }
}
