import QtQuick
import QtQuick.Layouts

// Context menu (right-click and •••)
Item {
    id: ctxRoot
    property Item backdropSource: null
    property bool open: false
    property color tint: Theme.panelTint
    property real menuX: 100
    property real menuY: 100
    property string headerTitle: ""
    property string headerSubtitle: ""
    // items: [{ label, icon, action, danger, separator }]
    property var menuItems: []

    signal actionTriggered(string action)
    signal closeRequested()

    visible: opacity > 0.01
    opacity: open ? 1.0 : 0.0
    Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

    // A click anywhere else closes it
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onPressed: ctxRoot.closeRequested()
    }

    // Below and right of the pointer; flips to the other side where there is no room
    readonly property bool toLeft: menuX + 2 + menuBox.width > width - 8
    readonly property bool upward: menuY + 2 + menuBox.height > height - 8 && menuY - menuBox.height > 8
    readonly property real placeX: Math.max(8, toLeft ? menuX - 2 - menuBox.width : menuX + 2)
    readonly property real placeY: Math.max(8, upward ? menuY - 2 - menuBox.height : Math.min(menuY + 2, height - 8 - menuBox.height))

    Item {
        id: menuBox
        x: ctxRoot.placeX
        y: ctxRoot.placeY
        width: 228
        height: col.implicitHeight + 12
        scale: ctxRoot.open ? 1 : 0.95
        transformOrigin: ctxRoot.toLeft ? (ctxRoot.upward ? Item.BottomRight : Item.TopRight) : (ctxRoot.upward ? Item.BottomLeft : Item.TopLeft)
        Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }

        ShaderEffect {
            x: -28; y: -22
            width: parent.width + 56; height: parent.height + 52
            visible: GraphicsInfo.api !== GraphicsInfo.Software
            property real u_radius: 10
            property real u_sigma: 7
            property real u_opacity: Theme.menuShadow
            property size u_boxSize: Qt.size(Math.max(4, menuBox.width), Math.max(4, menuBox.height))
            property size u_totalSize: Qt.size(Math.max(16, width), Math.max(16, height))
            fragmentShader: "qrc:/canto/shaders/soft_shadow.frag.qsb"
        }

        BlurPanel {
            x: 0; y: 0
            width: parent.width + (menuBox.x + menuBox.y) * 0; height: parent.height
            backdropSource: ctxRoot.backdropSource
            radius: 10
            borderColor: Theme.hairlineStrong
            tintColor: ctxRoot.tint
        }

        MouseArea { anchors.fill: parent }

        ColumnLayout {
            id: col
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 6
            spacing: 2

            ColumnLayout {
                visible: ctxRoot.headerTitle.length > 0
                Layout.fillWidth: true
                Layout.leftMargin: 8
                Layout.rightMargin: 8
                Layout.topMargin: 3
                Layout.bottomMargin: 4
                spacing: 1

                Text {
                    Layout.fillWidth: true
                    text: ctxRoot.headerTitle
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    color: Theme.textPrimary
                    elide: Text.ElideRight
                }
                Text {
                    visible: ctxRoot.headerSubtitle.length > 0
                    Layout.fillWidth: true
                    text: ctxRoot.headerSubtitle
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    color: Theme.textTertiary
                    elide: Text.ElideRight
                }
                Rectangle {
                    Layout.fillWidth: true
                    Layout.topMargin: 4
                    height: 1
                    color: Theme.hairline
                }
            }

            Repeater {
                model: ctxRoot.menuItems
                delegate: Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: modelData.separator ? 9 : 30

                    Rectangle {
                        visible: !!modelData.separator
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        height: 1
                        color: Theme.hairline
                    }

                    Rectangle {
                        visible: !modelData.separator
                        anchors.fill: parent
                        radius: 6
                        color: mArea.containsMouse ? Theme.alpha(Theme.textPrimary, 0.11) : "transparent"

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 9
                            anchors.rightMargin: 9
                            spacing: 9

                            SfIcon {
                                visible: !!(modelData.icon)
                                width: 14; height: 14
                                name: modelData.icon || ""
                                color: modelData.danger ? Theme.danger : mArea.containsMouse ? Theme.textPrimary : Theme.textSecondary
                            }

                            Text {
                                Layout.fillWidth: true
                                text: modelData.label || ""
                                font.family: Theme.fontFamily
                                font.pixelSize: 13
                                font.weight: Font.Medium
                                color: modelData.danger ? Theme.danger : Theme.textPrimary
                                elide: Text.ElideRight
                            }
                        }

                        MouseArea {
                            id: mArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                var act = modelData.action || ""
                                ctxRoot.closeRequested()
                                if (act.length > 0) ctxRoot.actionTriggered(act)
                            }
                        }
                    }
                }
            }
        }
    }
}
