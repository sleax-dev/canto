import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Dialogs
import QtQuick.Layouts

// Everything that can be set, in one window: sections on the left, the chosen one on the right.
// Changes apply at once; there is nothing to save.
Item {
    id: dlg
    property bool open: false
    property string section: "account"
    property var backend: null
    property var settings: ({})
    property var profile: ({})
    property var eq: ({ enabled: false, preset: "Flat", bands: [] })
    property var update: ({ status: "idle" })
    property var folders: []
    signal closeRequested()
    signal importRequested()
    signal signInRequested()
    signal folderRequested()
    signal signOutRequested()
    signal offlineFolderRequested()
    signal filesRequested()
    property var actions: [] // [{id, label, keys}] what has a keyboard shortcut
    property string capturing: "" // the one that waits for new keys
    onSectionChanged: capturing = ""

    readonly property var sections: [
        { id: "general", icon: "settings", label: qsTr("General") },
        { id: "playback", icon: "volume", label: qsTr("Playback") },
        { id: "connections", icon: "link", label: qsTr("Connections") },
        { id: "shortcuts", icon: "keyboard", label: qsTr("Shortcuts") },
        { id: "about", icon: "info", label: qsTr("About") }
    ]
    function set(key, value) {
        var patch = {}
        patch[key] = value
        backend.saveSettings(JSON.stringify(Object.assign({}, settings, patch)))
    }
    onOpenChanged: { capturing = ""; if (open) account.reset() }
    function keysOf(a) { return (settings.shortcuts || {})[a.id] || a.keys }
    function pretty(keys) {
        return keys.split("+").map(function(k) { return ({ Left: "←", Right: "→", Up: "↑", Down: "↓", Space: qsTr("Space") })[k] || k }).join(" + ")
    }
    function setKeys(id, keys) {
        var next = Object.assign({}, settings.shortcuts || {})
        if (keys) next[id] = keys; else delete next[id]
        set("shortcuts", next)
    }
    // "Ctrl+Shift+F" for a pressed key; empty while only Ctrl, Alt or Shift are down
    function keyName(ev) {
        var named = {}
        named[Qt.Key_Space] = "Space"; named[Qt.Key_Left] = "Left"; named[Qt.Key_Right] = "Right"; named[Qt.Key_Up] = "Up"; named[Qt.Key_Down] = "Down"
        named[Qt.Key_Return] = "Return"; named[Qt.Key_Home] = "Home"; named[Qt.Key_End] = "End"; named[Qt.Key_PageUp] = "PgUp"; named[Qt.Key_PageDown] = "PgDown"
        named[Qt.Key_Comma] = ","; named[Qt.Key_Period] = "."; named[Qt.Key_Minus] = "-"; named[Qt.Key_Slash] = "/"; named[Qt.Key_Delete] = "Del"
        var k = named[ev.key]
        if (!k && ((ev.key >= Qt.Key_A && ev.key <= Qt.Key_Z) || (ev.key >= Qt.Key_0 && ev.key <= Qt.Key_9))) k = String.fromCharCode(ev.key)
        if (!k && ev.key >= Qt.Key_F1 && ev.key <= Qt.Key_F12) k = "F" + (ev.key - Qt.Key_F1 + 1)
        if (!k) return ""
        return (ev.modifiers & Qt.ControlModifier ? "Ctrl+" : "") + (ev.modifiers & Qt.AltModifier ? "Alt+" : "") + (ev.modifiers & Qt.ShiftModifier ? "Shift+" : "") + (ev.modifiers & Qt.MetaModifier ? "Meta+" : "") + k
    }

    visible: opacity > 0.01
    enabled: open // no second click while fading out
    opacity: open ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

    Rectangle { anchors.fill: parent; color: Theme.scrim; MouseArea { anchors.fill: parent } }

    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.min(800, parent.width - 48)
        height: Math.min(580, parent.height - 48)
        radius: 14
        color: "transparent"
        scale: dlg.open ? 1 : 0.97
        Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        DialogSurface {}

        // ---- left: who is signed in, then the sections
        Rectangle {
            id: side
            width: card.width < 660 ? 168 : 208
            height: parent.height
            topLeftRadius: 14; bottomLeftRadius: 14
            color: Theme.bgSurface1
            Rectangle { anchors { right: parent.right; top: parent.top; bottom: parent.bottom } width: 1; color: Theme.hairline }

            Column {
                anchors { fill: parent; margins: 12 }
                spacing: 2
                NavItem {
                    height: 52
                    current: dlg.section === "account"
                    onClicked: dlg.section = "account"
                    Avatar { id: small; anchors { left: parent.left; leftMargin: 8; verticalCenter: parent.verticalCenter } width: 34; source: dlg.profile.artworkUrl || ""; name: dlg.profile.name || "" }
                    Column {
                        anchors { left: small.right; right: parent.right; leftMargin: 10; rightMargin: 6; verticalCenter: parent.verticalCenter }
                        Words { width: parent.width; text: dlg.backend && dlg.backend.appleSignedIn ? dlg.profile.name || qsTr("My Account") : qsTr("Sign In"); font.weight: Font.DemiBold; elide: Text.ElideRight }
                        Words { width: parent.width; text: qsTr("Account"); font.pixelSize: 11; color: Theme.textSecondary; elide: Text.ElideRight }
                    }
                }
                Item { width: 1; height: 8 }
                Repeater {
                    model: dlg.sections
                    NavItem {
                        height: 34
                        current: dlg.section === modelData.id
                        onClicked: dlg.section = modelData.id
                        SfIcon { id: glyph; anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter } width: 17; height: 17; name: modelData.icon; color: Theme.textPrimary }
                        Words { anchors { left: glyph.right; leftMargin: 10; verticalCenter: parent.verticalCenter } text: modelData.label; font.weight: parent.current ? Font.DemiBold : Font.Normal }
                        Rectangle { visible: modelData.id === "about" && dlg.update.status === "available"; anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter } width: 7; height: 7; radius: 3.5; color: Theme.controlTint }
                    }
                }
            }
            Words { anchors { left: parent.left; bottom: parent.bottom; margins: 20 } text: "Canto " + Qt.application.version + " beta"; font.pixelSize: 11; color: Theme.textTertiary }
        }

        // Title and close button stay put; only what is below them scrolls
        Words { id: heading; anchors { left: side.right; leftMargin: 26; top: parent.top; topMargin: 20 } text: dlg.section === "account" ? qsTr("Account") : dlg.sections.find(function(s) { return s.id === dlg.section }).label; font.family: Theme.fontDisplay; font.pixelSize: 22; font.weight: Font.Bold }
        IconButton { anchors { top: parent.top; right: parent.right; margins: 16 } width: 28; height: 28; icon: "close"; label: qsTr("Close"); iconSize: 12; iconColor: Theme.textSecondary; onClicked: dlg.closeRequested() }

        // ---- right: the chosen section
        SmoothFlickable {
            id: page
            anchors { left: side.right; right: parent.right; top: parent.top; topMargin: 64; bottom: parent.bottom }
            contentHeight: body.implicitHeight + 28
            Connections { target: dlg; function onSectionChanged() { page.contentY = 0; fadeIn.restart() } }
            NumberAnimation { id: fadeIn; target: body; property: "opacity"; from: 0; to: 1; duration: 160; easing.type: Easing.OutCubic }

            ColumnLayout {
                id: body
                x: 26; y: 2
                width: page.width - 52
                spacing: 16

                // ======== account
                ColumnLayout {
                    id: account
                    visible: dlg.section === "account"
                    Layout.fillWidth: true
                    spacing: 16
                    property string photo: ""
                    readonly property bool signedIn: !!dlg.backend && dlg.backend.appleSignedIn
                    readonly property bool changed: nameField.text.trim() !== (dlg.profile.ownName || dlg.profile.appleName || "") || photo !== (dlg.profile.ownPhoto || "")
                    function reset() { nameField.text = dlg.profile.ownName || dlg.profile.appleName || ""; photo = dlg.profile.ownPhoto || "" }
                    function save() {
                        var name = nameField.text.trim()
                        if (name === (dlg.profile.appleName || "")) name = "" // nothing of our own: follow Apple
                        if (!photo || photo === dlg.profile.ownPhoto) { dlg.backend.saveProfile(name, photo); return }
                        // Stored small and square, so a huge picture costs nothing later
                        crop.grabToImage(function(shot) {
                            var path = dlg.backend.newProfilePhotoPath()
                            if (path && shot.saveToFile(path)) { dlg.backend.saveProfile(name, "file://" + path); account.photo = "file://" + path }
                        }, Qt.size(256, 256))
                    }

                    Group {
                        visible: !account.signedIn
                        Line { title: qsTr("Apple Account"); note: qsTr("Your library, playlists and full songs. You enter your password on Apple's own page; Canto never sees it."); PillButton { text: qsTr("Sign in with Apple"); onClicked: { dlg.closeRequested(); dlg.signInRequested() } } }
                    }
                    Group {
                        visible: account.signedIn
                        Item {
                            Layout.fillWidth: true
                            implicitHeight: 104
                            // Never seen: only there to be captured as a square
                            Item { width: 1; height: 1; clip: true; opacity: 0; Image { id: crop; width: 256; height: 256; source: account.photo; sourceSize: Qt.size(512, 512); fillMode: Image.PreserveAspectCrop; clip: true } }
                            Item { width: 76; height: 76; anchors { left: parent.left; leftMargin: 16; verticalCenter: parent.verticalCenter }
                                Avatar { anchors.fill: parent; source: account.photo || (dlg.profile.ownPhoto ? "" : dlg.profile.artworkUrl) || ""; name: nameField.text }
                                Rectangle {
                                    anchors.fill: parent; radius: 38; color: Qt.rgba(0, 0, 0, 0.5); opacity: face.containsMouse ? 1 : 0
                                    Behavior on opacity { NumberAnimation { duration: 120 } }
                                    SfIcon { anchors.centerIn: parent; width: 24; height: 24; name: "camera"; color: "#FFFFFF" }
                                }
                                MouseArea { id: face; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: picker.open() }
                            }
                            ColumnLayout {
                                anchors { left: parent.left; right: parent.right; leftMargin: 110; rightMargin: 16; verticalCenter: parent.verticalCenter }
                                spacing: 8
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8
                                    Field { id: nameField; Layout.fillWidth: true; hint: qsTr("Name"); onDone: if (account.changed) account.save() }
                                    PillButton { visible: account.changed; text: qsTr("Save"); onClicked: account.save() }
                                }
                                RowLayout {
                                    Layout.fillWidth: true
                                    Words { Layout.fillWidth: true; text: qsTr("Name and photo are only shown in Canto."); font.pixelSize: 12; color: Theme.textSecondary; elide: Text.ElideRight }
                                    Words {
                                        visible: account.photo.length > 0
                                        text: qsTr("Remove photo"); font.pixelSize: 12; font.underline: drop.containsMouse
                                        MouseArea { id: drop; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: account.photo = "" }
                                    }
                                }
                            }
                        }
                    }
                    Group {
                        visible: account.signedIn
                        Line { title: qsTr("Library"); note: qsTr("Songs, playlists and favorites follow your Apple Music account."); PillButton { text: qsTr("Sync Now"); plain: true; onClicked: dlg.backend.syncAppleLibrary() } }
                        Line { title: qsTr("Import from Spotify or YouTube"); note: qsTr("Through Apple's own transfer page."); PillButton { text: qsTr("Import…"); plain: true; onClicked: { dlg.closeRequested(); dlg.importRequested() } } }
                        Line { title: qsTr("Apple Account"); note: qsTr("Signing out removes your Apple library from this computer."); PillButton { text: qsTr("Sign Out"); plain: true; onClicked: dlg.signOutRequested() } }
                    }
                }

                // ======== general
                ColumnLayout {
                    visible: dlg.section === "general"
                    Layout.fillWidth: true
                    spacing: 16
                    Group {
                        Line { title: qsTr("Language"); Segments { options: [["system", qsTr("System")], ["en", "English"], ["tr", "Türkçe"]]; value: dlg.settings.language || "system"; onPicked: function(v) { dlg.set("language", v) } } }
                        Line { title: qsTr("Appearance"); Segments { options: [["system", qsTr("System")], ["dark", qsTr("Dark")], ["light", qsTr("Light")]]; value: dlg.settings.appearance || "system"; onPicked: function(v) { dlg.set("appearance", v) } } }
                        Line {
                            title: qsTr("Highlight color")
                            Repeater {
                                model: Object.keys(Theme.accents)
                                Rectangle {
                                    readonly property bool on: Theme.accentName === modelData
                                    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
                                    width: 20; height: 20; radius: 10
                                    color: Theme.accents[modelData][Theme.dark ? 0 : 1]
                                    Accessible.role: Accessible.RadioButton
                                    Accessible.name: modelData
                                    Accessible.checked: on
                                    Rectangle { anchors.centerIn: parent; width: 28; height: 28; radius: 14; color: "transparent"; border.width: 2; border.color: parent.on ? parent.color : Theme.textTertiary; visible: parent.on || dot.containsMouse }
                                    MouseArea { id: dot; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: dlg.set("accent", modelData) }
                                }
                            }
                        }
                        Line { title: qsTr("Player position"); Segments { options: [["top", qsTr("Top")], ["bottom", qsTr("Bottom")]]; value: dlg.settings.playerPosition || "top"; onPicked: function(v) { dlg.set("playerPosition", v) } } }
                        Line { title: qsTr("Window blur"); note: qsTr("Lets the desktop show softly through the window. KDE Plasma only."); visible: dlg.backend && dlg.backend.windowBlur; Toggle { checked: dlg.settings.windowBlur !== false; onToggled: dlg.set("windowBlur", !checked) } }
                        Line { title: qsTr("Reduce motion"); note: qsTr("Fewer animations and a still lyrics background."); Toggle { checked: !!dlg.backend && dlg.backend.reducedMotion; onToggled: dlg.backend.toggleReducedMotion() } }
                        Line { title: qsTr("Scrolling speed"); Segments { options: [["slow", qsTr("Slow")], ["normal", qsTr("Normal")], ["fast", qsTr("Fast")]]; value: dlg.settings.scrollSpeed || "normal"; onPicked: function(v) { dlg.set("scrollSpeed", v) } } }
                    }
                    Group {
                        Line { title: qsTr("Open Canto at login"); note: qsTr("Starts together with your computer."); Toggle { checked: !!dlg.backend && dlg.backend.autostart; onToggled: dlg.backend.changeAutostart(!checked) } }
                        Line { title: qsTr("Keep playing when the window is closed"); note: qsTr("Canto stays in the system tray. Quit it from there."); Toggle { checked: dlg.settings.closeToTray !== false; onToggled: dlg.set("closeToTray", !checked) } }
                        Line { title: qsTr("Open Apple Music links in Canto"); note: qsTr("All other links keep opening in your browser."); visible: !!dlg.backend && dlg.backend.linksAvailable; Toggle { checked: !!dlg.backend && dlg.backend.openLinks; onToggled: dlg.backend.changeOpenLinks(!checked) } }
                    }
                    Group {
                        title: qsTr("Offline music")
                        Line { title: dlg.backend ? dlg.backend.offlineFolder : ""; note: qsTr("Files you add are copied here and play without internet or an account. You can also drop them onto the window."); PillButton { text: qsTr("Change…"); plain: true; onClicked: dlg.offlineFolderRequested() } PillButton { text: qsTr("Add Files…"); plain: true; onClicked: dlg.filesRequested() } }
                    }
                    Group {
                        title: qsTr("Local music folders")
                        Repeater {
                            model: dlg.folders
                            Line { title: modelData; IconButton { implicitWidth: 28; implicitHeight: 28; icon: "close"; label: qsTr("Remove"); iconSize: 11; iconColor: Theme.textSecondary; onClicked: dlg.backend.removeScanFolder(modelData) } }
                        }
                        Line { title: qsTr("Your music folder is always included."); dim: true; PillButton { text: qsTr("Add Folder…"); plain: true; onClicked: dlg.folderRequested() } }
                    }
                }

                // ======== playback
                ColumnLayout {
                    visible: dlg.section === "playback"
                    Layout.fillWidth: true
                    spacing: 16
                    Group {
                        Line { visible: !!dlg.backend && dlg.backend.appleSignedIn; title: qsTr("Autoplay"); note: qsTr("Similar songs keep playing when the queue ends."); Toggle { checked: !!dlg.backend && dlg.backend.autoplayEnabled; onToggled: dlg.backend.toggleAutoplay() } }
                        Line { title: qsTr("Smooth transitions"); note: qsTr("Songs fade out at the end and the next one fades in."); Toggle { checked: !!dlg.settings.smoothTransitions; onToggled: dlg.set("smoothTransitions", !checked) } }
                        Line { title: qsTr("Lyrics size"); Segments { options: [["small", qsTr("Small")], ["normal", qsTr("Normal")], ["large", qsTr("Large")]]; value: dlg.settings.lyricsSize || "normal"; onPicked: function(v) { dlg.set("lyricsSize", v) } } }
                    }
                    Group {
                        Line {
                            title: qsTr("Equalizer")
                            note: qsTr("For everything you play. Raised bands lower the rest a little, so nothing distorts.")
                            Picker {
                                enabled: !!dlg.eq.enabled
                                options: ["Flat", "Acoustic", "Bass Booster", "Electronic", "Hip-Hop", "Late Night", "Pop", "Rock", "Vocal Booster"]
                                value: dlg.eq.preset || "Flat"
                                onPicked: function(v) { dlg.backend.applyEqPreset(v) }
                            }
                            Toggle { checked: !!dlg.eq.enabled; onToggled: dlg.backend.setEqEnabled(!checked) }
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.margins: 14
                            Layout.preferredHeight: 190
                            opacity: dlg.eq.enabled ? 1 : 0.45
                            Repeater {
                                model: (dlg.eq.bands || []).length
                                ColumnLayout {
                                    id: band
                                    readonly property var info: dlg.eq.bands[index] || ({})
                                    Layout.fillWidth: true; Layout.preferredWidth: 1; Layout.maximumWidth: Number.POSITIVE_INFINITY; Layout.fillHeight: true
                                    Words { Layout.alignment: Qt.AlignHCenter; text: (band.info.gainDb > 0 ? "+" : "") + Number(band.info.gainDb || 0).toFixed(0); font.pixelSize: 10; color: Theme.textSecondary }
                                    Band { Layout.alignment: Qt.AlignHCenter; Layout.fillHeight: true; value: band.info.gainDb || 0; enabled: !!dlg.eq.enabled; onMoved: function(v) { dlg.backend.setEqBand(index, v) } Accessible.name: band.info.label || "" }
                                    Words { Layout.alignment: Qt.AlignHCenter; text: band.info.label || ""; font.pixelSize: 10; color: Theme.textTertiary }
                                }
                            }
                        }
                    }
                }

                // ======== connections
                ColumnLayout {
                    visible: dlg.section === "connections"
                    Layout.fillWidth: true
                    spacing: 16
                    Group {
                        Line { title: "Discord"; note: qsTr("Shows what you are listening to on your profile."); Toggle { checked: dlg.settings.discordRpcEnabled !== false; onToggled: dlg.set("discordRpcEnabled", !checked) } }
                        Line { visible: dlg.settings.discordRpcEnabled !== false; title: qsTr("Shown in the member list"); Segments { options: [["song", qsTr("Song")], ["artist", qsTr("Artist")]]; value: dlg.settings.discordShowArtist ? "artist" : "song"; onPicked: function(v) { dlg.set("discordShowArtist", v === "artist") } } }
                        Line { visible: dlg.settings.discordRpcEnabled !== false; title: qsTr("Buttons for friends"); note: qsTr("“Listen Along” and “Open in Spotify”. You cannot see them on your own profile."); Toggle { checked: dlg.settings.discordButtons !== false; onToggled: dlg.set("discordButtons", !checked) } }
                    }
                    Group {
                        Line { title: "ListenBrainz"; note: qsTr("Saves your listening history to your ListenBrainz profile."); Toggle { checked: !!dlg.settings.listenbrainzEnabled; onToggled: dlg.set("listenbrainzEnabled", !checked) } }
                        Line { visible: !!dlg.settings.listenbrainzEnabled; title: qsTr("User token"); Field { implicitWidth: 260; secret: true; text: dlg.settings.listenbrainzToken || ""; hint: "listenbrainz.org/settings"; onDone: dlg.set("listenbrainzToken", text.trim()) } }
                    }
                    Group {
                        Line { title: "Last.fm"; note: qsTr("Scrobbles the songs you play. Needs your own API account."); Toggle { checked: !!dlg.settings.lastfmEnabled; onToggled: dlg.set("lastfmEnabled", !checked) } }
                        Repeater {
                            model: dlg.settings.lastfmEnabled ? [["lastfmApiKey", "API key"], ["lastfmApiSecret", "Shared secret"], ["lastfmSessionKey", "Session key"]] : []
                            Line { title: modelData[1]; Field { implicitWidth: 260; secret: true; text: dlg.settings[modelData[0]] || ""; onDone: dlg.set(modelData[0], text.trim()) } }
                        }
                    }
                }

                // ======== shortcuts
                ColumnLayout {
                    id: keyList
                    visible: dlg.section === "shortcuts"
                    Layout.fillWidth: true
                    spacing: 16
                    property string taken: ""
                    Words { Layout.fillWidth: true; text: keyList.taken ? qsTr("Already used for “%1”").arg(keyList.taken) : qsTr("Click a shortcut, then press the new keys."); font.pixelSize: 12; color: keyList.taken ? Theme.danger : Theme.textSecondary }
                    Group {
                        Repeater {
                            model: dlg.actions
                            Line {
                                id: keyLine
                                readonly property bool changed: !!(dlg.settings.shortcuts || {})[modelData.id]
                                readonly property bool waiting: dlg.capturing === modelData.id
                                title: modelData.label
                                IconButton { visible: keyLine.changed; anchors.verticalCenter: parent ? parent.verticalCenter : undefined; implicitWidth: 24; implicitHeight: 24; icon: "close"; iconSize: 9; iconColor: Theme.textSecondary; label: qsTr("Reset"); onClicked: dlg.setKeys(modelData.id, "") }
                                Rectangle {
                                    id: keyBox
                                    implicitWidth: keys.implicitWidth + 18; implicitHeight: 26; radius: 7
                                    color: keyArea.containsMouse || keyLine.waiting ? Theme.popupHover : Theme.bgSurface2
                                    border.width: keyLine.waiting ? 1 : 0; border.color: Theme.controlTint
                                    Words { id: keys; anchors.centerIn: parent; text: keyLine.waiting ? qsTr("Press keys…") : dlg.pretty(dlg.keysOf(modelData)); font.pixelSize: 12 }
                                    MouseArea { id: keyArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { keyList.taken = ""; dlg.capturing = keyLine.waiting ? "" : modelData.id; keyBox.forceActiveFocus() } }
                                    Keys.onShortcutOverride: function(ev) { ev.accepted = keyLine.waiting }
                                    Keys.onPressed: function(ev) {
                                        if (!keyLine.waiting) return
                                        ev.accepted = true
                                        if (ev.key === Qt.Key_Escape) { dlg.capturing = ""; return }
                                        var name = dlg.keyName(ev)
                                        if (!name) return
                                        var other = dlg.actions.find(function(a) { return a.id !== modelData.id && dlg.keysOf(a) === name })
                                        keyList.taken = other ? other.label : ""
                                        dlg.capturing = ""
                                        if (!other) dlg.setKeys(modelData.id, name === modelData.keys ? "" : name)
                                    }
                                }
                            }
                        }
                        Line { title: qsTr("Close or go back"); Words { text: "Esc"; font.pixelSize: 12; color: Theme.textSecondary } }
                    }
                }

                // ======== about
                ColumnLayout {
                    visible: dlg.section === "about"
                    Layout.fillWidth: true
                    spacing: 16
                    Group {
                        Line {
                            title: dlg.update.status === "available" ? qsTr("Canto %1 is available").arg(dlg.update.version)
                                 : dlg.update.status === "ready" ? qsTr("Canto %1 is installed").arg(dlg.update.version) : "Canto " + Qt.application.version
                            note: {
                                switch (dlg.update.status) {
                                case "checking": return qsTr("Checking for updates…")
                                case "current": return qsTr("You have the newest version.")
                                case "available": return dlg.update.canInstall ? qsTr("You have %1.").arg(Qt.application.version) : qsTr("You have %1. Update it where you installed it from.").arg(Qt.application.version)
                                case "downloading": return qsTr("Downloading… %1%").arg(dlg.update.progress || 0)
                                case "ready": return qsTr("It starts the next time you open Canto.")
                                case "error": return Messages.text(dlg.update.message)
                                }
                                return qsTr("Beta version")
                            }
                            PillButton {
                                readonly property string st: dlg.update.status
                                enabled: st !== "checking" && st !== "downloading"
                                plain: st !== "available" && st !== "ready"
                                text: st === "available" ? (dlg.update.canInstall ? qsTr("Update") : qsTr("View")) : st === "ready" ? qsTr("Restart") : qsTr("Check for Updates")
                                onClicked: {
                                    if (st === "ready") { dlg.backend.restartApp(); Qt.quit() }
                                    else if (st !== "available") dlg.backend.checkForUpdate(true)
                                    else if (dlg.update.canInstall) dlg.backend.installUpdate()
                                    else Qt.openUrlExternally(dlg.update.page)
                                }
                            }
                        }
                        Rectangle { visible: dlg.update.status === "downloading"; Layout.fillWidth: true; Layout.margins: 14; Layout.topMargin: 0; implicitHeight: 4; radius: 2; color: Theme.bgSurface2; Rectangle { height: 4; radius: 2; color: Theme.controlTint; width: parent.width * (dlg.update.progress || 0) / 100; Behavior on width { NumberAnimation { duration: 200 } } } }
                        Line { title: qsTr("Update automatically"); note: qsTr("Checks once a day and installs quietly in the background."); Toggle { checked: dlg.settings.autoUpdate !== false; onToggled: dlg.set("autoUpdate", !checked) } }
                    }
                    Group {
                        title: dlg.update.notes && dlg.update.status === "available" ? qsTr("New in %1").arg(dlg.update.version) : qsTr("What's new")
                        Words { Layout.fillWidth: true; Layout.margins: 14; text: dlg.update.status === "available" && dlg.update.notes ? dlg.update.notes : dlg.backend ? dlg.backend.releaseNotes : ""; textFormat: Text.MarkdownText; wrapMode: Text.WordWrap; lineHeight: 1.2; color: Theme.textSecondary; onLinkActivated: function(l) { Qt.openUrlExternally(l) } }
                    }
                    Group {
                        Line { title: qsTr("Made by"); Link { text: "sleax"; url: "https://sleax.dev" } }
                        Line { title: qsTr("Source code"); Link { text: "github.com/sleax-dev/canto"; url: "https://github.com/sleax-dev/canto" } }
                        Line { title: qsTr("License"); Words { text: "MIT"; color: Theme.textSecondary } }
                    }
                    Words { Layout.fillWidth: true; text: qsTr("Canto is an independent project and is not affiliated with, endorsed by or sponsored by Apple Inc. Apple Music is a trademark of Apple Inc. A subscription is required to play full songs."); font.pixelSize: 11; color: Theme.textTertiary; wrapMode: Text.WordWrap; lineHeight: 1.2 }
                }
            }
        }
    }

    FileDialog {
        id: picker
        title: qsTr("Choose a photo")
        nameFilters: [qsTr("Pictures") + " (*.png *.jpg *.jpeg *.webp)"]
        onAccepted: account.photo = selectedFile.toString()
    }

    // ---- building blocks
    component Words: Text { font.family: Theme.fontFamily; font.pixelSize: 13; color: Theme.textPrimary }
    component Link: Words {
        property string url: ""
        font.underline: linkArea.containsMouse
        Accessible.role: Accessible.Link
        MouseArea { id: linkArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Qt.openUrlExternally(parent.url) }
    }
    component NavItem: Rectangle {
        property bool current: false
        signal clicked()
        width: parent.width
        radius: 8
        color: current ? Theme.bgActivePill : navArea.containsMouse ? Theme.bgHover : "transparent"
        Behavior on color { ColorAnimation { duration: 120 } }
        MouseArea { id: navArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: parent.clicked() }
    }
    component Group: ColumnLayout {
        id: group
        property string title: ""
        default property alias rows: rowsHere.data
        Layout.fillWidth: true
        spacing: 8
        Words { visible: group.title.length > 0; text: group.title; font.pixelSize: 12; font.weight: Font.DemiBold; color: Theme.textSecondary }
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: rowsHere.implicitHeight
            radius: 11
            color: Theme.bgSurface1
            border.width: 1; border.color: Theme.hairline
            ColumnLayout { id: rowsHere; anchors { left: parent.left; right: parent.right } spacing: 0 }
        }
    }
    component Line: Item {
        id: line
        property string title: ""
        property string note: ""
        property bool dim: false
        default property alias control: controls.data
        Layout.fillWidth: true
        implicitHeight: Math.max(48, words.implicitHeight + 22)
        Rectangle { visible: line.y > 1; x: 14; width: parent.width - 28; height: 1; color: Theme.hairline }
        Column {
            id: words
            anchors { left: parent.left; right: controls.left; leftMargin: 14; rightMargin: 14; verticalCenter: parent.verticalCenter }
            spacing: 2
            Words { width: parent.width; text: line.title; color: line.dim ? Theme.textSecondary : Theme.textPrimary; elide: Text.ElideMiddle }
            Words { visible: line.note.length > 0; width: parent.width; text: line.note; font.pixelSize: 12; color: Theme.textSecondary; wrapMode: Text.WordWrap }
        }
        Row { id: controls; anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter } spacing: 10 }
    }
    // Capsules like the switch; the light part glides to the chosen one
    component Segments: Rectangle {
        id: seg
        property var options: []
        property string value: ""
        signal picked(string value)
        readonly property Item chosen: {
            for (var i = 0; i < choices.count; i++) if (options[i] && options[i][0] === value) return choices.itemAt(i)
            return null
        }
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        implicitWidth: segRow.implicitWidth + 4; implicitHeight: 28
        radius: 14
        color: Theme.dark ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.07)
        Rectangle {
            id: light
            property bool settled: false // no gliding in from the left when the page opens
            visible: seg.chosen !== null
            x: segRow.x + (seg.chosen ? seg.chosen.x : 0); y: 2
            width: seg.chosen ? seg.chosen.width : 0; height: 24; radius: 12
            color: Theme.dark ? Qt.rgba(1, 1, 1, 0.24) : "#FFFFFF"
            border.width: Theme.dark ? 0 : 1; border.color: Qt.rgba(0, 0, 0, 0.06)
            Behavior on x { enabled: light.settled; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            Behavior on width { enabled: light.settled; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            Timer { running: seg.visible; interval: 300; onTriggered: light.settled = true }
        }
        Row {
            id: segRow
            anchors.centerIn: parent
            Repeater {
                id: choices
                model: seg.options
                Item {
                    readonly property bool on: seg.value === modelData[0]
                    width: segText.implicitWidth + 24; height: 24
                    Accessible.role: Accessible.RadioButton
                    Accessible.name: modelData[1]
                    Accessible.checked: on
                    Words { id: segText; anchors.centerIn: parent; text: modelData[1]; font.pixelSize: 12; font.weight: Font.Medium; color: parent.on || segArea.containsMouse ? Theme.textPrimary : Theme.textSecondary }
                    MouseArea { id: segArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (!parent.on) seg.picked(modelData[0]) }
                }
            }
        }
    }
    // One band of the equalizer: colored from the middle line to where it stands
    component Band: Item {
        id: fader
        property real value: 0 // -12 to 12
        signal moved(real value)
        readonly property real room: height - 14
        readonly property real at: room * (12 - value) / 24
        implicitWidth: 30
        Accessible.role: Accessible.Slider
        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 5; width: 4; height: parent.height - 10; radius: 2; color: Theme.bgSurface2 }
        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 4; radius: 2; y: Math.min(fader.at, fader.room / 2) + 7; height: Math.abs(fader.room / 2 - fader.at); color: Theme.accent }
        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: fader.at + 1; width: 24; height: 14; radius: 7; color: Qt.rgba(0, 0, 0, 0.16) }
        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: fader.at; width: bandArea.pressed ? 28 : 24; height: 14; radius: 7; color: "#FFFFFF"; Behavior on width { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } } }
        MouseArea {
            id: bandArea
            anchors.fill: parent
            preventStealing: true
            cursorShape: Qt.PointingHandCursor
            function follow(m) {
                var v = 12 - 24 * (m.y - 7) / fader.room
                fader.moved(Math.abs(v) < 0.6 ? 0 : Math.max(-12, Math.min(12, v))) // rests in the middle
            }
            onPressed: function(m) { follow(m) }
            onPositionChanged: function(m) { if (pressed) follow(m) }
            onDoubleClicked: fader.moved(0)
        }
    }
    // A list to choose from, looking like every other menu of the app
    component Picker: Rectangle {
        id: pick
        property var options: []
        property string value: ""
        signal picked(string value)
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        implicitWidth: 148; implicitHeight: 28
        radius: 14
        color: pickArea.containsMouse && enabled ? Theme.popupHover : Theme.bgSurface2
        opacity: enabled ? 1 : 0.5
        Words { anchors { left: parent.left; leftMargin: 13; verticalCenter: parent.verticalCenter } text: pick.value }
        SfIcon { anchors { right: parent.right; rightMargin: 9; verticalCenter: parent.verticalCenter } width: 11; height: 11; name: "chevron-updown"; strokeWidth: 2.6; color: Theme.textSecondary }
        MouseArea { id: pickArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: list.opened ? list.close() : list.open() }
        Popup {
            id: list
            y: pick.height + 4
            width: pick.width + 24; x: -24
            padding: 5
            closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutsideParent
            enter: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 110 } }
            exit: Transition { NumberAnimation { property: "opacity"; to: 0; duration: 90 } }
            background: Rectangle { radius: 10; color: Theme.popupBg; border.width: 1; border.color: Theme.hairlineStrong }
            contentItem: Column {
                Repeater {
                    model: pick.options
                    Rectangle {
                        width: list.availableWidth; height: 28; radius: 6
                        color: choice.containsMouse ? Theme.popupHover : "transparent"
                        Words { anchors { left: parent.left; leftMargin: 9; verticalCenter: parent.verticalCenter } text: modelData; font.weight: modelData === pick.value ? Font.DemiBold : Font.Normal }
                        Rectangle { visible: modelData === pick.value; anchors { right: parent.right; rightMargin: 9; verticalCenter: parent.verticalCenter } width: 6; height: 6; radius: 3; color: Theme.controlTint }
                        MouseArea { id: choice; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { list.close(); pick.picked(modelData) } }
                    }
                }
            }
        }
    }
    component Field: Rectangle {
        id: field
        property alias text: input.text
        property string hint: ""
        property bool secret: false
        signal done()
        implicitHeight: 32
        radius: 8
        color: Theme.fieldBg
        border.width: 1; border.color: input.activeFocus ? Theme.controlTint : Theme.hairlineStrong
        TextInput { id: input; anchors { fill: parent; leftMargin: 10; rightMargin: 10 } verticalAlignment: TextInput.AlignVCenter; clip: true; selectByMouse: true; maximumLength: 200; echoMode: field.secret && !activeFocus ? TextInput.Password : TextInput.Normal; font.family: Theme.fontFamily; font.pixelSize: 13; color: Theme.textPrimary; selectionColor: Theme.accent; onEditingFinished: field.done() }
        Words { anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter } visible: !input.text; text: field.hint; color: Theme.textTertiary }
    }
}
