import QtQuick
import QtQuick.Layouts

Item {
    id: smartOverlay
    property bool open: false
    property string draftName: ""
    property bool draftMatchAll: true
    property string draftColor: "#FA2D48"
    property var draftRules: [{ field: "genre", op: "contains", value: "" }]

    readonly property bool inputFocused: nameInput.activeFocus

    signal closeRequested()
    signal saveSmartPlaylist(var smartObj)

    onOpenChanged: {
        if (open) {
            draftName = ""
            draftMatchAll = true
            draftColor = "#FA2D48"
            draftRules = [{ field: "artist", op: "contains", value: "" }]
        }
    }

    function updateRule(idx, key, val) {
        var copy = draftRules.map(function(r) { return { field: r.field, op: r.op, value: r.value } })
        if (idx >= 0 && idx < copy.length) {
            copy[idx][key] = val
            draftRules = copy
        }
    }

    function addRule() {
        var copy = draftRules.map(function(r) { return { field: r.field, op: r.op, value: r.value } })
        copy.push({ field: "genre", op: "contains", value: "" })
        draftRules = copy
    }

    function removeRule(idx) {
        if (draftRules.length <= 1) return
        var copy = draftRules.slice()
        copy.splice(idx, 1)
        draftRules = copy
    }

    visible: opacity > 0.01
    enabled: open // no second click while fading out
    opacity: open ? 1.0 : 0.0
    Behavior on opacity { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }

    Rectangle {
        anchors.fill: parent
        color: Theme.scrim
        MouseArea { anchors.fill: parent }
    }

    Rectangle {
        anchors.centerIn: parent
        width: Math.min(580, parent.width - 48)
        height: Math.min(460, parent.height - 64)
        radius: 18
        color: "transparent"
        scale: smartOverlay.open ? 1.0 : 0.96
        Behavior on scale { SpringAnimation { spring: 5.0; damping: 0.85 } }

        DialogSurface {}

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 22
            spacing: 14

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: qsTr("New Smart Playlist")
                    font.family: Theme.fontFamily
                    font.pixelSize: 19
                    font.weight: Font.Bold
                    color: Theme.textPrimary
                }
                Item { Layout.fillWidth: true }
                Rectangle {
                    width: 28; height: 28; radius: 14
                    color: cSmA.containsMouse ? Theme.bgHover : "transparent"
                    Text { anchors.centerIn: parent; text: "×"; font.pixelSize: 16; color: Theme.textSecondary }
                    MouseArea { id: cSmA; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: smartOverlay.closeRequested() }
                }
            }

            // Playlist Name + Color Swatches
            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 36
                    radius: 9
                    color: Theme.fieldBg
                    border.width: 1
                    border.color: nameInput.activeFocus ? Theme.controlTint : Theme.hairline

                    TextInput {
                        id: nameInput
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        verticalAlignment: TextInput.AlignVCenter
                        font.family: Theme.fontFamily
                        font.pixelSize: 13
                        color: Theme.textPrimary
                        text: smartOverlay.draftName
                        onTextChanged: smartOverlay.draftName = text
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: qsTr("Playlist name (for example Night Drive)")
                            font.family: Theme.fontFamily
                            font.pixelSize: 13
                            color: Theme.textTertiary
                            visible: !nameInput.text
                        }
                    }
                }

                Repeater {
                    model: ["#FA2D48", "#F5C556", "#3B82F6", "#10B981", "#A855F7"]
                    delegate: Rectangle {
                        width: 22; height: 22; radius: 11
                        color: modelData
                        border.width: smartOverlay.draftColor === modelData ? 2 : 0
                        border.color: "#FFFFFF"
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: smartOverlay.draftColor = modelData }
                    }
                }
            }

            // Match All / Any
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Text { text: qsTr("Match:"); font.family: Theme.fontFamily; font.pixelSize: 12; color: Theme.textSecondary }

                Rectangle {
                    height: 28; width: mAllT.implicitWidth + 20; radius: 7
                    color: smartOverlay.draftMatchAll ? Theme.bgSurface2 : Theme.bgSurface1
                    border.width: 1; border.color: smartOverlay.draftMatchAll ? Theme.controlTint : Theme.hairline
                    Text { id: mAllT; anchors.centerIn: parent; text: qsTr("All rules"); font.family: Theme.fontFamily; font.pixelSize: 12; color: smartOverlay.draftMatchAll ? Theme.controlTint : Theme.textSecondary }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: smartOverlay.draftMatchAll = true }
                }
                Rectangle {
                    height: 28; width: mAnyT.implicitWidth + 20; radius: 7
                    color: !smartOverlay.draftMatchAll ? Theme.bgSurface2 : Theme.bgSurface1
                    border.width: 1; border.color: !smartOverlay.draftMatchAll ? Theme.controlTint : Theme.hairline
                    Text { id: mAnyT; anchors.centerIn: parent; text: qsTr("Any rule"); font.family: Theme.fontFamily; font.pixelSize: 12; color: !smartOverlay.draftMatchAll ? Theme.controlTint : Theme.textSecondary }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: smartOverlay.draftMatchAll = false }
                }
                Item { Layout.fillWidth: true }
                Rectangle {
                    height: 28; width: addRT.implicitWidth + 18; radius: 7
                    color: Theme.bgSurface2
                    Text { id: addRT; anchors.centerIn: parent; text: qsTr("Add Rule"); font.family: Theme.fontFamily; font.pixelSize: 12; font.weight: Font.Medium; color: Theme.textPrimary }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: smartOverlay.addRule() }
                }
            }

            // Dynamic Rules List
            SmoothFlickable {
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentWidth: width
                contentHeight: rulesCol.implicitHeight + 8
                clip: true

                ColumnLayout {
                    id: rulesCol
                    width: parent.width
                    spacing: 8

                    Repeater {
                        model: smartOverlay.draftRules.length
                        delegate: Rectangle {
                            property var rule: smartOverlay.draftRules[index] || ({ field: "artist", op: "contains", value: "" })
                            Layout.fillWidth: true
                            Layout.preferredHeight: 42
                            radius: 9
                            color: Theme.bgSurface1
                            border.width: 1
                            border.color: Theme.hairline

                            property var fieldOptions: ["artist", "title", "album", "genre", "quality", "year", "favorite"]
                            property var fieldLabels: ({ artist: qsTr("Artist"), title: qsTr("Title"), album: qsTr("Album"), genre: qsTr("Genre"), quality: qsTr("Quality"), year: qsTr("Year"), favorite: qsTr("Favorite") })
                            property var opOptions: ["contains", "equals", "gte", "lte", "is_true"]
                            property var opLabels: ({ contains: qsTr("contains"), equals: qsTr("is"), gte: "≥", lte: "≤", is_true: qsTr("yes") })

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 8
                                spacing: 8

                                // Cycle field chip
                                Rectangle {
                                    Layout.preferredWidth: 94; Layout.preferredHeight: 28; radius: 6
                                    color: Theme.bgSurface2
                                    Text {
                                        anchors.centerIn: parent
                                        text: parent.parent.parent.fieldLabels[smartOverlay.draftRules[index].field] || smartOverlay.draftRules[index].field
                                        font.family: Theme.fontFamily; font.pixelSize: 12; font.weight: Font.Medium; color: Theme.textPrimary
                                    }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            var opts = parent.parent.parent.fieldOptions
                                            var next = opts[(opts.indexOf(smartOverlay.draftRules[index].field) + 1) % opts.length]
                                            smartOverlay.updateRule(index, "field", next)
                                        }
                                    }
                                }

                                // Cycle op chip
                                Rectangle {
                                    Layout.preferredWidth: 74; Layout.preferredHeight: 28; radius: 6
                                    color: Theme.bgSurface2
                                    Text {
                                        anchors.centerIn: parent
                                        text: parent.parent.parent.opLabels[smartOverlay.draftRules[index].op] || smartOverlay.draftRules[index].op
                                        font.family: Theme.fontFamily; font.pixelSize: 12; color: Theme.textSecondary
                                    }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            var opts = parent.parent.parent.opOptions
                                            var next = opts[(opts.indexOf(smartOverlay.draftRules[index].op) + 1) % opts.length]
                                            smartOverlay.updateRule(index, "op", next)
                                        }
                                    }
                                }

                                // Value input
                                Rectangle {
                                    Layout.fillWidth: true; Layout.preferredHeight: 28; radius: 6
                                    color: Theme.fieldBg; border.width: 1; border.color: Theme.hairline
                                    TextInput {
                                        anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8
                                        verticalAlignment: TextInput.AlignVCenter
                                        font.family: Theme.fontFamily; font.pixelSize: 12; color: Theme.textPrimary
                                        text: smartOverlay.draftRules[index].value || ""
                                        onTextEdited: smartOverlay.updateRule(index, "value", text)
                                    }
                                }

                                // Remove rule button
                                Rectangle {
                                    visible: smartOverlay.draftRules.length > 1
                                    width: 24; height: 24; radius: 6
                                    color: Theme.bgHover
                                    Text { anchors.centerIn: parent; text: "−"; font.pixelSize: 14; color: Theme.textSecondary }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: smartOverlay.removeRule(index) }
                                }
                            }
                        }
                    }
                }
            }

            Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }

            RowLayout {
                Layout.fillWidth: true
                Item { Layout.fillWidth: true }
                Rectangle {
                    height: 34; width: 88; radius: 9; color: Theme.bgSurface2
                    Text { anchors.centerIn: parent; text: qsTr("Cancel"); font.family: Theme.fontFamily; font.pixelSize: 13; font.weight: Font.Medium; color: Theme.textSecondary }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: smartOverlay.closeRequested() }
                }
                Rectangle {
                    height: 34; width: 120; radius: 9
                    color: smartOverlay.draftName.trim().length > 0 ? Theme.solidButton : Theme.bgSurface2
                    Text {
                        anchors.centerIn: parent
                        text: qsTr("Create")
                        font.family: Theme.fontFamily; font.pixelSize: 13; font.weight: Font.DemiBold
                        color: smartOverlay.draftName.trim().length > 0 ? Theme.solidButtonText : Theme.textTertiary
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (smartOverlay.draftName.trim().length === 0) return
                            smartOverlay.saveSmartPlaylist({
                                id: "",
                                name: smartOverlay.draftName.trim(),
                                matchAll: smartOverlay.draftMatchAll,
                                rules: smartOverlay.draftRules,
                                accentColor: smartOverlay.draftColor
                            })
                            smartOverlay.closeRequested()
                        }
                    }
                }
            }
        }
    }
}
