import QtQuick
import QtQuick.Layouts

// Docked sidebar: the Windows app's structure (search box, collapsible groups, accent bar) with the
// Mac app's blue icons
Item {
    id: sidebar
    property real cornerRadius: 0
    property string activeRoute: "home"
    property bool canGoBack: false
    property var playlists: []
    property var smartPlaylists: []
    property var pins: []
    property bool appleSignedIn: false
    property var profile: ({})
    property int localCount: 0
    property bool creatingPlaylist: false
    property bool libraryExpanded: true
    property bool pinsExpanded: true
    property bool playlistsExpanded: true

    signal navigate(string route)
    signal goBackRequested()
    signal searchSubmitted(string query)
    signal openAppleSignIn()
    signal toggleTheme()
    signal createPlaylistRequested(string name)
    signal createFolderRequested(string name)
    signal folderMenuRequested(var folder, real gx, real gy)
    property var folders: []
    property var closedFolders: ({})
    property bool creatingFolder: false
    property bool compact: false // only icons
    signal compactToggled()
    signal songDropped(string listId, var song)
    // Folders with their playlists under them, then the playlists outside of any folder
    readonly property var playlistRows: {
        var out = [], known = {}, inside = {}
        playlists.forEach(function(p) { known[p.id] = p })
        folders.forEach(function(f) { f.lists.forEach(function(id) { inside[id] = true }) })
        function add(parent, level) {
            folders.filter(function(f) { return f.parent === parent }).forEach(function(f) {
                var open = !closedFolders[f.id]
                out.push({ folder: f, name: f.name, level: level, open: open })
                if (!open) return
                add(f.id, level + 1)
                f.lists.forEach(function(id) { if (known[id]) out.push({ list: known[id], name: known[id].name, level: level + 1 }) })
            })
        }
        add("", 1)
        playlists.forEach(function(p) { if (!inside[p.id]) out.push({ list: p, name: p.name, level: 1 }) })
        return out
    }
    function toggleFolder(id) {
        var next = Object.assign({}, closedFolders)
        next[id] = !next[id]
        closedFolders = next
    }
    signal openSmartPlaylist(string smartId)
    signal openPinnedItem(var pin)
    signal removePinRequested(string pinId)
    signal actionsRequested(real gx, real gy)
    signal createMenuRequested(real gx, real gy)
    signal windowDragRequested()
    signal windowMaximizeRequested()
    signal playlistMenuRequested(string kind, string id, string name, real gx, real gy)

    // Left behind with the keyboard, the field would swallow the space bar and not open again on a click
    onActiveRouteChanged: if (activeRoute !== "search") searchField.focus = false
    // Escape inside one of our fields: returns true when it consumed the key
    function cancelInput() {
        if (newPlField.activeFocus || creatingPlaylist) {
            creatingPlaylist = false
            newPlField.text = ""
            newPlField.focus = false
            return true
        }
        if (searchField.activeFocus) {
            if (searchField.text.length > 0) { searchField.text = ""; navigate("search") }
            searchField.focus = false
            return true
        }
        return false
    }
    function focusSearch() {
        if (compact) compactToggled()
        searchField.forceActiveFocus()
        searchField.selectAll()
    }
    function setSearch(text) {
        searchField.text = text
        searchField.focus = false
    }
    function startNewPlaylist(folder) {
        creatingFolder = !!folder
        playlistsExpanded = true
        creatingPlaylist = true
        newPlField.forceActiveFocus()
    }

    width: compact ? 64 : 244
    Behavior on width { enabled: !Theme.reducedMotion; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

    Rectangle {
        anchors.fill: parent
        color: Theme.winSidebar
        Behavior on color { ColorAnimation { duration: 260 } }
        topLeftRadius: sidebar.cornerRadius
        bottomLeftRadius: sidebar.cornerRadius
    }
    Rectangle {
        anchors { top: parent.top; bottom: parent.bottom; right: parent.right }
        width: 1
        color: Theme.hairline
    }

    ColumnLayout {
        anchors { fill: parent; topMargin: 10; bottomMargin: 8; leftMargin: 12; rightMargin: 12 }
        spacing: 10

        ColumnLayout {
            visible: sidebar.compact
            Layout.fillWidth: true
            Layout.fillHeight: false
            spacing: 4
            Tipped { icon: "sidebar"; label: qsTr("Show Sidebar"); onClicked: sidebar.compactToggled() }
            Tipped { icon: "back"; label: qsTr("Back"); enabled: sidebar.canGoBack; onClicked: sidebar.goBackRequested() }
            Tipped { icon: "search"; label: qsTr("Search"); onClicked: { sidebar.focusSearch() } }
        }
        RowLayout {
            visible: !sidebar.compact
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: 34
            spacing: 6
            IconButton { Layout.preferredWidth: 28; Layout.preferredHeight: 28; radius: 6; icon: "back"; label: qsTr("Back"); iconSize: 16; enabled: sidebar.canGoBack; onClicked: sidebar.goBackRequested() }
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                MouseArea { anchors.fill: parent; onPressed: sidebar.windowDragRequested(); onDoubleClicked: sidebar.windowMaximizeRequested() }
                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6
                    SfIcon { anchors.verticalCenter: parent.verticalCenter; width: 17; height: 17; name: "music"; color: Theme.textPrimary }
                    Text { id: brand; anchors.verticalCenter: parent.verticalCenter; text: "Canto"; font.family: Theme.fontDisplay; font.pixelSize: 15; font.weight: Font.Bold; color: Theme.textPrimary }
                    Text { anchors { top: brand.top; topMargin: -1 } leftPadding: -3; text: "BETA"; font.family: Theme.fontFamily; font.pixelSize: 8; font.weight: Font.Bold; font.letterSpacing: 0.4; color: Theme.textSecondary }
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: nextGen.implicitWidth + 10; height: 15; radius: 4
                        gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: Theme.dark ? "#FFFFFF" : "#1D1D1F" } GradientStop { position: 1; color: Theme.dark ? "#8E8E93" : "#6E6E73" } }
                        Text { id: nextGen; anchors.centerIn: parent; text: "NEXT-GEN"; font.family: Theme.fontFamily; font.pixelSize: 8; font.weight: Font.Black; font.letterSpacing: 0.3; color: Theme.dark ? "#1C1C1E" : "#FFFFFF" }
                    }
                }
            }
            IconButton { Layout.preferredWidth: 28; Layout.preferredHeight: 28; radius: 6; icon: "more"; label: qsTr("Menu"); iconSize: 17; iconColor: Theme.textSecondary; onClicked: function(gx, gy) { sidebar.actionsRequested(gx, gy) } }
        }

        Rectangle {
            visible: !sidebar.compact
            Layout.fillWidth: true
            Layout.preferredHeight: 34
            radius: 7
            color: Theme.searchBg
            border.width: 1
            border.color: searchField.activeFocus ? Theme.iconTint : Theme.hairlineStrong
            Behavior on border.color { ColorAnimation { duration: 120 } }
            RowLayout {
                anchors { fill: parent; leftMargin: 10; rightMargin: 9 }
                spacing: 6
                TextInput {
                    id: searchField
                    Layout.fillWidth: true
                    font.family: Theme.fontFamily; font.pixelSize: 13
                    color: Theme.textPrimary
                    selectionColor: Theme.accent
                    selectedTextColor: "#FFFFFF"
                    clip: true
                    Accessible.name: qsTr("Search")
                    onTextEdited: {
                        if (text.trim().length > 0) sidebar.searchSubmitted(text)
                        else sidebar.navigate("search")
                    }
                    onAccepted: if (text.trim().length > 0) sidebar.searchSubmitted(text)
                    onActiveFocusChanged: if (activeFocus) sidebar.navigate("search")
                    Text { anchors.verticalCenter: parent.verticalCenter; text: qsTr("Search"); font: searchField.font; color: Theme.textTertiary; visible: !searchField.text }
                }
                IconButton {
                    visible: searchField.text.length > 0
                    Layout.preferredWidth: 18; Layout.preferredHeight: 18
                    icon: "close"; label: qsTr("Clear search"); iconSize: 10; iconColor: Theme.textSecondary; fill: Theme.bgSurface2
                    onClicked: { searchField.text = ""; sidebar.navigate("search") }
                }
                SfIcon { Layout.preferredWidth: 15; Layout.preferredHeight: 15; name: "search"; color: searchField.activeFocus ? Theme.iconTint : Theme.textTertiary }
            }
        }

        SmoothFlickable {
            id: tree
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentHeight: nav.implicitHeight + 12

            // One highlight that glides to the chosen row, instead of one per row blinking on and off
            Rectangle {
                id: pill
                readonly property Item row: Nav.sidebarRow
                function place(animated) {
                    if (!row) { opacity = 0; return }
                    var fold = row.parent && row.parent.parent
                    glide.enabled = animated && opacity > 0.5
                    y = row.mapToItem(nav, 0, 0).y
                    glide.enabled = true
                    opacity = fold && fold.reveal !== undefined ? fold.reveal : 1
                }
                onRowChanged: place(true)
                Connections { target: nav; function onImplicitHeightChanged() { pill.place(false); Qt.callLater(pill.place, false) } }
                Component.onCompleted: Qt.callLater(place, false)
                width: nav.width; height: 32; radius: 6
                opacity: 0
                color: Theme.bgActivePill
                Behavior on y { id: glide; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                Behavior on opacity { NumberAnimation { duration: 160 } }
                Rectangle { anchors { left: parent.left; verticalCenter: parent.verticalCenter } width: 3; height: 16; radius: 1.5; color: Theme.iconTint }
            }

            ColumnLayout {
                id: nav
                width: parent.width
                spacing: 2

                NavRow { icon: "home"; label: qsTr("Home"); active: sidebar.activeRoute === "home"; onSelected: sidebar.navigate("home") }
                NavRow { icon: "grid"; label: qsTr("New"); active: sidebar.activeRoute === "new"; onSelected: sidebar.navigate("new") }
                NavRow { icon: "radio"; label: qsTr("Radio"); active: sidebar.activeRoute === "radio"; onSelected: sidebar.navigate("radio") }

                NavRow { visible: !sidebar.appleSignedIn; Layout.topMargin: 8; icon: "folder"; label: qsTr("Local Music"); active: sidebar.activeRoute === "local" && visible; badge: sidebar.localCount; onSelected: sidebar.navigate("local") }
                NavRow { visible: sidebar.appleSignedIn; Layout.topMargin: 8; icon: "albums"; label: qsTr("Library"); group: true; open: sidebar.libraryExpanded; onSelected: sidebar.libraryExpanded = !sidebar.libraryExpanded }
                Collapsible {
                    visible: sidebar.appleSignedIn
                    open: sidebar.libraryExpanded
                    NavRow { visible: sidebar.pins.length > 0; level: 1; icon: "pin"; label: qsTr("Pinned"); group: true; open: sidebar.pinsExpanded; onSelected: sidebar.pinsExpanded = !sidebar.pinsExpanded }
                    Collapsible {
                        open: sidebar.pinsExpanded
                        visible: sidebar.pins.length > 0
                        Repeater {
                            model: sidebar.pins
                            NavRow { level: 2; artwork: modelData.artworkUrl || ""; icon: "pin"; label: modelData.title || ""; action: "close"; actionLabel: qsTr("Unpin"); onSelected: sidebar.openPinnedItem(modelData); onActionClicked: sidebar.removePinRequested(modelData.id) }
                        }
                    }
                    NavRow { level: 1; icon: "clock"; label: qsTr("Recently Added"); active: sidebar.activeRoute === "recent"; onSelected: sidebar.navigate("recent") }
                    NavRow { level: 1; icon: "user"; label: qsTr("Artists"); active: sidebar.activeRoute === "artists"; onSelected: sidebar.navigate("artists") }
                    NavRow { level: 1; icon: "albums"; label: qsTr("Albums"); active: sidebar.activeRoute === "albums"; onSelected: sidebar.navigate("albums") }
                    NavRow { level: 1; icon: "music"; label: qsTr("Songs"); active: sidebar.activeRoute === "songs"; onSelected: sidebar.navigate("songs") }
                    NavRow { level: 1; icon: "folder"; label: qsTr("Local Music"); active: sidebar.activeRoute === "local" && sidebar.appleSignedIn; badge: sidebar.localCount; onSelected: sidebar.navigate("local") }
                    NavRow { level: 1; icon: "chart"; label: qsTr("Listening Summary"); active: sidebar.activeRoute === "replay"; onSelected: sidebar.navigate("replay") }
                }

                NavRow { visible: sidebar.appleSignedIn; Layout.topMargin: 8; icon: "playlist"; label: qsTr("Playlists"); group: true; open: sidebar.playlistsExpanded; action: "plus"; actionLabel: qsTr("New playlist"); actionAlways: true; onSelected: sidebar.playlistsExpanded = !sidebar.playlistsExpanded; onActionClicked: function(gx, gy) { sidebar.createMenuRequested(gx, gy) } }
                Rectangle {
                    visible: sidebar.creatingPlaylist && sidebar.appleSignedIn
                    Layout.fillWidth: true
                    Layout.leftMargin: 16
                    Layout.preferredHeight: 30
                    radius: 6
                    color: Theme.searchBg
                    border.width: 1
                    border.color: Theme.iconTint
                    TextInput {
                        id: newPlField
                        anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                        verticalAlignment: TextInput.AlignVCenter
                        clip: true
                        font.family: Theme.fontFamily; font.pixelSize: 12; color: Theme.textPrimary
                        onAccepted: {
                            if (!text.trim().length) return
                            if (sidebar.creatingFolder) sidebar.createFolderRequested(text.trim())
                            else sidebar.createPlaylistRequested(text.trim())
                            text = ""
                            sidebar.creatingPlaylist = false
                        }
                        Text { anchors.verticalCenter: parent.verticalCenter; text: sidebar.creatingFolder ? qsTr("Folder name, then Enter") : qsTr("Playlist name, then Enter"); font: newPlField.font; color: Theme.textTertiary; visible: !newPlField.text }
                    }
                }
                Rectangle {
                    visible: !sidebar.appleSignedIn && !sidebar.compact
                    Layout.fillWidth: true
                    Layout.topMargin: 16
                    Layout.preferredHeight: offer.implicitHeight + 28
                    radius: 11
                    color: Theme.bgSurface1
                    border.width: 1; border.color: Theme.hairline
                    Column {
                        id: offer
                        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 14 }
                        spacing: 6
                        Text { width: parent.width; text: qsTr("Your music is waiting"); font.family: Theme.fontFamily; font.pixelSize: 13; font.weight: Font.DemiBold; color: Theme.textPrimary; wrapMode: Text.WordWrap }
                        Text { width: parent.width; bottomPadding: 6; text: qsTr("Sign in for full songs, your library, playlists and lyrics."); font.family: Theme.fontFamily; font.pixelSize: 12; lineHeight: 1.15; color: Theme.textSecondary; wrapMode: Text.WordWrap }
                        PillButton { width: parent.width; height: 32; text: qsTr("Sign in with Apple"); onClicked: sidebar.openAppleSignIn() }
                    }
                }
                Collapsible {
                    visible: sidebar.appleSignedIn
                    open: sidebar.playlistsExpanded
                    NavRow { dropLabel: qsTr("Add to Favorites"); onDropped: function(song) { sidebar.songDropped("favorites", song) } level: 1; icon: "star"; label: qsTr("Favorite Songs"); active: sidebar.activeRoute === "favorites"; onSelected: sidebar.navigate("favorites") }
                    Repeater {
                        model: sidebar.playlistRows
                        NavRow {
                            readonly property var list: modelData.list || null
                            level: modelData.level
                            dropLabel: list && (list.canEdit || list.source === "local") ? qsTr("Add to “%1”").arg(list.name) : ""
                            onDropped: function(song) { sidebar.songDropped(list.id, song) }
                            group: !list; open: !!modelData.open
                            icon: list ? "playlist" : "folder"; iconColor: Theme.textSecondary
                            artwork: list ? list.artworkUrl || "" : ""
                            label: modelData.name || qsTr("Playlist")
                            onHoveredChanged: if (list) Nav.hover(list, hovered)
                            active: !!list && sidebar.activeRoute === "playlist:" + list.id
                            onSelected: list ? sidebar.navigate("playlist:" + list.id) : sidebar.toggleFolder(modelData.folder.id)
                            onMenuRequested: function(gx, gy) {
                                if (!list) sidebar.folderMenuRequested(modelData.folder, gx, gy)
                                else sidebar.playlistMenuRequested(list.source === "local" ? "playlist" : "apple", list.id, list.name, gx, gy)
                            }
                        }
                    }
                    Repeater {
                        model: sidebar.smartPlaylists || []
                        NavRow {
                            level: 1
                            icon: "sparkle"; iconColor: Theme.textSecondary
                            label: modelData.name || qsTr("Smart Playlist")
                            active: sidebar.activeRoute === "smart:" + modelData.id
                            onSelected: sidebar.openSmartPlaylist(modelData.id)
                            onMenuRequested: function(gx, gy) { sidebar.playlistMenuRequested("smart", modelData.id, modelData.name, gx, gy) }
                        }
                    }
                }
            }
        }

        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.hairline }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: 38
            spacing: 2
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 38
                radius: 8
                color: accArea.containsMouse ? Theme.bgHover : "transparent"
                // As in Apple's app: round photo (or initials) and the name, nothing else
                Avatar {
                    id: avatar
                    anchors { left: parent.left; leftMargin: 6; verticalCenter: parent.verticalCenter }
                    width: 28
                    visible: true
                    source: sidebar.appleSignedIn ? sidebar.profile.artworkUrl || "" : ""
                    name: sidebar.appleSignedIn ? sidebar.profile.name || "" : ""
                }
                Text {
                    visible: !sidebar.compact
                    anchors { left: avatar.right; right: parent.right; leftMargin: 9; rightMargin: 4; verticalCenter: parent.verticalCenter }
                    text: !sidebar.appleSignedIn ? qsTr("Sign In") : sidebar.profile.name || qsTr("My Account")
                    font.family: Theme.fontFamily; font.pixelSize: 13; font.weight: Font.Medium
                    color: Theme.textPrimary
                    elide: Text.ElideRight
                }
                MouseArea { id: accArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: sidebar.openAppleSignIn() }
            }
            IconButton { visible: !sidebar.compact; Layout.preferredWidth: 28; Layout.preferredHeight: 28; radius: 6; icon: "sidebar"; label: qsTr("Narrow Sidebar"); iconSize: 16; iconColor: Theme.textSecondary; onClicked: sidebar.compactToggled() }
            IconButton { visible: !sidebar.compact; Layout.preferredWidth: 28; Layout.preferredHeight: 28; radius: 6; icon: Theme.dark ? "sun" : "moon"; label: qsTr("Switch theme"); iconSize: 15; iconColor: Theme.textSecondary; onClicked: sidebar.toggleTheme() }
        }
    }

    // Group body that slides open and shut; `reveal` scales whatever height the rows need
    component Collapsible: Item {
        id: fold
        property bool open: true
        property real reveal: open || sidebar.compact ? 1 : 0
        default property alias rows: body.data
        Behavior on reveal { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        Layout.fillWidth: true
        Layout.preferredHeight: body.implicitHeight * reveal
        clip: reveal < 1
        opacity: reveal
        enabled: open || sidebar.compact
        ColumnLayout { id: body; width: parent.width; spacing: 2 }
    }

    component Tipped: IconButton {
        Layout.alignment: Qt.AlignHCenter
        Layout.preferredWidth: 36; Layout.preferredHeight: 32
        radius: 7; iconSize: 17
        onContainsMouseChanged: if (containsMouse) { Nav.tipAt = mapToItem(null, width + 12, height / 2); Nav.tip = label } else if (Nav.tip === label) Nav.tip = ""
    }

    component NavRow: Rectangle {
        id: navRow
        property string icon: ""
        property string artwork: ""
        property color iconColor: Theme.iconTint
        property string label: ""
        property bool active: false
        property int level: 0
        property int badge: 0
        property bool group: false // shows a disclosure arrow
        property bool open: false
        property string action: ""
        property string actionLabel: ""
        property bool actionAlways: false
        property string dropLabel: "" // what letting go of a song here does
        signal dropped(var song)
        readonly property bool heading: group && sidebar.compact
        signal selected()
        signal actionClicked(real gx, real gy)
        signal menuRequested(real gx, real gy)

        readonly property bool hovered: rowArea.containsMouse || act.containsMouse
        onHoveredChanged: if (sidebar.compact || Nav.tip === label) { Nav.tipAt = mapToItem(null, width + 10, height / 2); Nav.tip = hovered && sidebar.compact ? label : Nav.tip === label ? "" : Nav.tip }
        Layout.fillWidth: true
        Layout.preferredHeight: heading ? 0 : 32
        opacity: heading ? 0 : 1
        enabled: !heading
        radius: 6
        color: !active && hovered ? Theme.bgHover : Theme.alpha(Theme.textPrimary, 0)
        Behavior on color { ColorAnimation { duration: 130 } }
        onActiveChanged: if (active) Nav.sidebarRow = navRow; else if (Nav.sidebarRow === navRow) Nav.sidebarRow = null
        Component.onCompleted: if (active) Nav.sidebarRow = navRow
        Component.onDestruction: if (Nav.sidebarRow === navRow) Nav.sidebarRow = null
        Accessible.role: Accessible.Button
        Accessible.name: label
        Accessible.onPressAction: navRow.selected()

        DropSpot { label: navRow.dropLabel; onDropped: function(song) { navRow.dropped(song) } }
        MouseArea {
            id: rowArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: function(m) {
                if (m.button === Qt.RightButton) {
                    var p = mapToItem(null, m.x, m.y)
                    navRow.menuRequested(p.x, p.y)
                } else { if (!navRow.group) glyph.bounce(); navRow.selected() }
            }
        }
        RowLayout {
            anchors { fill: parent; leftMargin: sidebar.compact ? (navRow.artwork.length ? 10 : 12) : 12 + navRow.level * 15; rightMargin: 8 }
            spacing: 10
            Item {
                Layout.preferredWidth: navRow.artwork.length ? 20 : 16
                Layout.preferredHeight: navRow.artwork.length ? 20 : 16
                SfIcon { id: glyph; anchors.fill: parent; visible: !navRow.artwork.length; name: navRow.icon; color: navRow.iconColor; strokeWidth: 1.7 }
                RoundedImage { anchors.fill: parent; visible: navRow.artwork.length > 0; radius: 4; source: navRow.artwork }
            }
            Text {
                visible: !sidebar.compact
                Layout.fillWidth: true
                text: navRow.label
                font.family: Theme.fontFamily; font.pixelSize: 13
                font.weight: navRow.active ? Font.DemiBold : Font.Normal
                color: Theme.textPrimary
                elide: Text.ElideRight
            }
            Text { visible: navRow.badge > 0 && !sidebar.compact; text: navRow.badge; font.family: Theme.fontFamily; font.pixelSize: 11; font.features: ({ "tnum": 1 }); color: Theme.textTertiary }
            IconButton { id: act; visible: !sidebar.compact && navRow.action.length > 0 && (navRow.actionAlways || rowArea.containsMouse || containsMouse); Layout.preferredWidth: 22; Layout.preferredHeight: 22; radius: 5; icon: navRow.action; label: navRow.actionLabel; iconSize: navRow.action === "close" ? 10 : 13; iconColor: Theme.textSecondary; onClicked: function(gx, gy) { navRow.actionClicked(gx, gy) } }
            SfIcon {
                visible: navRow.group && !sidebar.compact
                Layout.preferredWidth: 11; Layout.preferredHeight: 11
                name: "chevron-down"; strokeWidth: 2.4; color: Theme.textTertiary
                rotation: navRow.open ? 180 : 0
                Behavior on rotation { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            }
        }
    }
}
