import QtQuick
import QtCore
import QtQuick.Controls
import QtQuick.Dialogs
import QtQuick.Effects
import QtQuick.Layouts
import QtQuick.Window
import com.sleax.canto

ApplicationWindow {
    id: win
    flags: Qt.Window | Qt.FramelessWindowHint
    width: Math.min(1220, Screen.desktopAvailableWidth > 400 ? Screen.desktopAvailableWidth - 80 : 1220)
    height: Math.min(800, Screen.desktopAvailableHeight > 400 ? Screen.desktopAvailableHeight - 100 : 800)
    minimumWidth: 920
    minimumHeight: 620
    visible: true
    title: "Canto"
    color: "transparent"

    readonly property real windowCornerRadius: win.visibility === Window.Maximized ? 0 : 12

    function star(t) { if (t.id && !needsAccount()) backend.toggleFavorite(t.id) }
    function toggleMaximize() {
        if (win.visibility === Window.Maximized) win.showNormal()
        else win.showMaximized()
    }

    // Global Rust backend QObject
    CantoBackend {
        id: backend
    }

    // Basic-style controls (EQ sliders, preset list, switches) follow the app theme
    palette {
        window: Theme.dark ? "#3A3A3C" : "#FFFFFF"
        base: Theme.popupBg
        button: Theme.popupHover
        buttonText: Theme.textPrimary
        text: Theme.textPrimary
        windowText: Theme.textPrimary
        light: Theme.popupBg
        midlight: Theme.popupHover
        mid: Theme.textTertiary
        dark: Theme.controlTint
        highlight: Theme.controlTint
        highlightedText: Theme.controlKnob
    }

    Component.onCompleted: {
        if (backend.justUpdated) openSettings("about")
    }

    Binding { target: Theme; property: "dark"; value: win.appSettings.appearance === "dark" || (win.appSettings.appearance !== "light" && Qt.styleHints.colorScheme !== Qt.Light) }
    Binding { target: Theme; property: "accentName"; value: win.appSettings.accent || "blue" }
    Binding { target: Theme; property: "windowColor"; value: win.appSettings.windowColor || "page" }
    Binding { target: Theme; property: "windowBlur"; value: backend.windowBlur && win.appSettings.windowBlur !== false }
    Binding { target: Theme; property: "bottomInset"; value: win.playerBelow ? 78 : 0 }
    Binding { target: Theme; property: "reducedMotion"; value: backend.reducedMotion }
    Binding { target: Theme; property: "scrollSpeed"; value: ({ slow: 0.65, fast: 1.5 })[win.appSettings.scrollSpeed] || 1 }
    Binding { target: Theme; property: "lyricsScale"; value: ({ small: 0.82, large: 1.22 })[win.appSettings.lyricsSize] || 1 }
    Binding { target: Theme; property: "backdrop"; value: win.playerOpen ? fullPlayer : appContent }
    Binding { target: Theme; property: "songPalette"; value: win.currentTrack.palette || [] }
    Binding { target: Theme; property: "playerOpen"; value: win.playerOpen }
    Binding {
        target: Theme
        property: "favorites"
        value: {
            var map = {}
            for (var i = 0; i < win.allTracks.length; i++) {
                var t = win.allTracks[i]
                if (t.isFavorite) { map[t.id] = true; if (t.appleId) map["am_" + t.appleId] = true }
            }
            return map
        }
    }

    Binding {
        target: Theme
        property: "page"
        value: {
            var mode = Theme.windowColor
            if (mode === "off") return null
            var page = win.detailMode === "album" ? albumPage.tint : win.detailMode === "playlist" ? playlistPage.tint : win.detailMode === "artist" ? artistPage.pageColor : null
            var song = win.currentTrack.palette
            return page || (mode === "song" && win.detailMode === "" && win.currentTrack.artworkUrl && song && song.length >= 3 ? Theme.pageTint(song) : null)
        }
    }

    // True while a text field has focus: single-key shortcuts must not fire then
    readonly property bool typing: activeFocusItem instanceof TextInput
    readonly property bool dialogOpen: drmOpen || settingsOpen || editorOpen || coverOpen || forgetAsked || accountAsked || signOutAsked || songsToDelete !== null || getInfoOpen || smartDialogOpen || welcomeOpen || explicitOpen || importOpen || deleteTarget !== null
    // Stays locked until the closing dialog has faded, so a second click cannot land behind it
    readonly property bool locked: dialogOpen || unlockLater.running
    onDialogOpenChanged: if (!dialogOpen) unlockLater.restart()
    Timer { id: unlockLater; interval: 220 }
    property var deleteTarget: null // a list at Apple waiting for confirmation
    property var songsToDelete: null // {ids, name} waiting for confirmation
    property bool signOutAsked: false
    property bool editorOpen: false
    property string coverUrl: ""
    property string coverTitle: ""
    property bool coverOpen: false
    property bool forgetAsked: false
    Connections { target: Nav; function onCoverRequested(url, title) { win.coverUrl = url; win.coverTitle = title; win.coverOpen = true } }

    // A station made from a song or an artist
    function startRadio(id) { if (id && !needsAccount()) backend.openAppleLink("https://music.apple.com/station/x/ra." + id) }
    function dropOnList(id, song) {
        if (id === "favorites") { if (!Theme.isFavorite(song)) star(song) }
        else backend.addToPlaylist(id, song.id)
    }
    // Remembered once a result was used, so half typed words stay out
    function rememberSearch() {
        var words = (searchResults.query || "").trim()
        if (activeRoute !== "search" || words.length < 2) return
        var old = appSettings.recentSearches || []
        if (old[0] === words) return
        var rest = old.filter(function(x) { return x.toLocaleLowerCase() !== words.toLocaleLowerCase() })
        settingsDialog.set("recentSearches", [words].concat(rest).slice(0, 10))
    }
    property string editorList: ""

    // ---- without an account: browsing, previews and local music. Everything else asks to sign in.
    readonly property bool signedIn: backend.appleSignedIn
    property bool accountAsked: false
    function needsAccount() {
        if (!signedIn) { playerOpen = false; accountAsked = true }
        return !signedIn
    }
    function needsAccountFor(track) { return track && track.source === "local" ? false : needsAccount() }
    onSignedInChanged: {
        accountAsked = false
        if (signedIn) return
        // Signed out: back to a clean start page, with nothing of the account left on screen
        settingsOpen = false; getInfoOpen = false; editorOpen = false; smartDialogOpen = false; importOpen = false
        songsToDelete = null; deleteTarget = null
        playerOpen = false; sidePanel = ""; sleepAt = 0
        miniPlayerWin.visible = false
        navHistory = [{ route: "home", detailMode: "" }]
        navIndex = 0; activeRoute = "home"; detailMode = ""
        homeViewItem.scrollToTop()
    }

    // ---- sleep timer
    property real sleepAt: 0
    property real clock: 0
    readonly property real sleepLeft: sleepAt > 0 ? Math.max(0, sleepAt - clock) : 0
    readonly property string sleepText: backend.stopAfterSong ? qsTr("Stops after this song") : sleepAt > 0 ? qsTr("Stops in %n minute(s)", "", Math.ceil(sleepLeft / 60000)) : ""
    Timer {
        interval: win.sleepLeft < 21000 ? 200 : 1000
        running: win.sleepAt > 0
        repeat: true
        onTriggered: {
            win.clock = Date.now()
            if (win.clock < win.sleepAt) return
            if (backend.isPlaying) backend.togglePlayPause()
            win.sleepAt = 0
        }
    }
    function startSleep(minutes) { clock = Date.now(); backend.stopAfterThisSong(minutes < 0); sleepAt = minutes > 0 ? clock + minutes * 60000 : 0 }
    function openSleepMenu(gx, gy) {
        var items = [15, 30, 45, 60, 90].map(function(m) { return { label: qsTr("%n minute(s)", "", m), icon: "clock", action: "sleep:" + m } })
        items.push({ label: qsTr("At the end of this song"), icon: "music", action: "sleep:-1" })
        if (sleepText) items.push({ separator: true }, { label: qsTr("Turn Off"), icon: "close", action: "sleep:0" })
        openActionsMenu(sleepText || qsTr("Sleep Timer"), items, gx, gy)
    }

    // ---- what is heard right now: the chosen volume, lowered while a song or the sleep timer fades
    readonly property real songFade: {
        var len = backend.durationMs
        if (!appSettings.smoothTransitions || len < 20000) return 1
        return Math.min(1, (backend.positionMs + 150) / 1200, Math.max(0, len - backend.positionMs) / 3500)
    }
    readonly property real loudness: backend.gain * songFade * (sleepAt > 0 ? Math.min(1, sleepLeft / 20000) : 1)
    onLoudnessChanged: backend.setOutputLevel(loudness)

    onPlayerOpenChanged: if (playerOpen) backend.ensureLyrics()
    onSidePanelChanged: if (sidePanel === "lyrics") backend.ensureLyrics()
    // With the tray icon there, closing the window only puts it away; the music goes on
    readonly property bool staysInTray: win.appSettings.closeToTray !== false && tray.available
    onClosing: function(close) {
        miniPlayerWin.close()
        if (!staysInTray) { Qt.quit(); return }
        close.accepted = false
        win.hide()
    }
    function bringBack() { win.show(); win.raise(); win.requestActivate() }
    Tray {
        id: tray
        visible: win.staysInTray
        song: win.currentTrack.title || ""
        artist: win.currentTrack.artist || ""
        isPlaying: backend.isPlaying
        windowShown: win.visible
        onShowRequested: win.bringBack()
        onHideRequested: win.hide()
        onTogglePlayPause: backend.togglePlayPause()
        onNextTrack: backend.nextTrack()
        onPreviousTrack: backend.previousTrack()
        onQuitRequested: Qt.quit()
    }

    // One search per pause in typing, not one per keystroke
    property string pendingSearch: ""
    Timer {
        id: searchDebounce
        interval: 250
        onTriggered: backend.search(win.pendingSearch)
    }

    // 100ms Rust event + playback progress polling tick
    Timer {
        interval: 100
        running: true
        repeat: true
        onTriggered: backend.pollTick()
    }

    // Parsed reactive models
    property var currentTrack: Theme.safeParseJson(backend.currentTrackJson, ({}))
    property var detailShelves: Theme.safeParseJson(backend.detailShelvesJson, ({}))
    property var allTracks: Theme.safeParseJson(backend.tracksJson, [])
    property var allAlbums: Theme.safeParseJson(backend.albumsJson, [])
    property var allPlaylists: Theme.safeParseJson(backend.playlistsJson, [])
    property var queueTracks: Theme.safeParseJson(backend.queueJson, [])
    property var historyTracks: Theme.safeParseJson(backend.historyJson, [])
    property var webPages: Theme.safeParseJson(backend.webPagesJson, ({}))
    // The same object while nothing changed: a page that is only fetched again must not be rebuilt
    property var pageMemo: ({})
    function webPage(key) {
        var fresh = webPages[key]
        if (!fresh) return ({ loading: true, title: "", sections: [] })
        var text = JSON.stringify(fresh), old = pageMemo[key]
        if (!old || old.text !== text) pageMemo[key] = old = { text: text, page: fresh }
        return old.page
    }
    property var lyricsData: Theme.safeParseJson(backend.lyricsJson, ({ synced: false, lines: [], plain: "", sourceLabel: "" }))
    property var eqState: Theme.safeParseJson(backend.eqStateJson, ({ enabled: false, preset: "Flat", bands: [] }))
    property var searchResults: Theme.safeParseJson(backend.searchResultsJson, ({ query: "", tracks: [], albums: [], playlists: [] }))
    property var chartsData: Theme.safeParseJson(backend.chartsJson, ({ storefront: "tr", topSongs: [], topAlbums: [], topPlaylists: [] }))
    property var recommendations: Theme.safeParseJson(backend.recommendationsJson, [])
    property var recentPlayedTracks: Theme.safeParseJson(backend.recentPlayedJson, [])
    property var albumDetail: Theme.safeParseJson(backend.activeAlbumDetailJson, ({ loading: false, album: ({}), tracks: [] }))
    property var playlistDetail: Theme.safeParseJson(backend.activePlaylistDetailJson, ({ loading: false, playlist: ({}), tracks: [] }))
    property var artistDetail: Theme.safeParseJson(backend.activeArtistDetailJson, ({ loading: false, artist: ({}) }))
    property var pinnedItems: Theme.safeParseJson(backend.pinsJson, [])
    property var smartPlaylists: Theme.safeParseJson(backend.smartPlaylistsJson, [])
    property var appSettings: Theme.safeParseJson(backend.settingsJson, ({}))

    // Real macOS Back / Forward Navigation History Stack
    property string activeRoute: "home"
    property string detailMode: "" // "" | "album" | "playlist" | "artist"
    property var navHistory: [{ route: "home", detailMode: "" }]
    property int navIndex: 0
    readonly property bool canGoBack: navIndex > 0
    readonly property bool canGoForward: navIndex < navHistory.length - 1

    property string sidePanel: "" // "" | "lyrics" | "queue"
    property bool playerOpen: false
    // First start without an account; answered once, then never again
    readonly property bool welcomeOpen: !backend.appleSignedIn && appSettings.onboarded === false && !signInStarted
    property bool signInStarted: false
    property bool explicitOpen: false
    property bool importOpen: false
    property double librarySeen: Date.now()
    readonly property var ownPlaylists: allPlaylists.filter(function(p) { return p.source === "local" || p.canEdit })
    property bool explicitShown: false
    property string linkSongId: ""
    property string pageKey: ""
    function songFacts(t) { return { id: t.appleId, title: t.title, artist: t.artist, album: t.album, ms: t.durationMs, art: t.artworkUrl, explicit: !!t.isExplicit } }
    // The pointer rests on a song: most likely the next click
    Connections { target: Nav; function onLikelySong(t) { if (win.signedIn && t.source === "apple_music" && t.appleId && t.id !== win.currentTrack.id) hiddenMusicKit.prepare(win.songFacts(t)) } }
    readonly property bool previewing: backend.activeAudioBadge.indexOf("Preview") === 0
    function togglePanel(name) { if (sidePanel !== name && needsAccountFor(currentTrack)) return; sidePanel = sidePanel === name ? "" : name }

    Connections {
        target: Nav
        function onLikelyNext(item) {
            if (item.source === "local") return
            if (item.catalogId) backend.prefetch("album", item.catalogId)
            else if (String(item.id || "").indexOf("am_pl_") === 0) backend.prefetch("playlist", item.id)
        }
    }
    Connections {
        target: backend
        function onExplicitBlockedChanged() {
            if (backend.explicitBlocked && !win.explicitShown) { win.explicitShown = true; win.explicitOpen = true }
        }
        function onAppleSignedInChanged() { if (backend.appleSignedIn) { win.signInStarted = false; backend.finishOnboarding() } }
        function onLinkTargetJsonChanged() {
            var t = Theme.safeParseJson(backend.linkTargetJson, ({}))
            if (!t.kind) return
            win.playerOpen = false
            if (t.kind === "album") { win.linkSongId = t.songId; win.pushNav(win.activeRoute, "album", JSON.stringify(win.albumDetail.album)) }
            else if (t.kind === "playlist") win.pushNav(win.activeRoute, "playlist", JSON.stringify(win.playlistDetail.playlist))
            else if (t.kind === "artist") win.pushNav(win.activeRoute, "artist", t.id)
            else if (t.kind === "search") { sidebar.setSearch(t.id); backend.search(t.id); win.pushNav("search", "") }
            else if (t.kind === "page") win.openPage(t.id)
        }
    }
    property var seeAllTitles: ({})
    property var seeAllData: Theme.safeParseJson(backend.seeAllJson, ({}))
    function seeAll(key, title) {
        seeAllTitles[key] = title
        backend.loadAll(key)
        pushNav("all:" + key, "")
    }
    function openPage(key) {
        backend.loadWebPage(key)
        if (key === "new" || key === "radio" || key === "search") { pushNav(key, ""); return }
        pageKey = key
        pushNav("page:" + key, "")
    }
    // Names clicked anywhere (Nav.qml). Songs without a stored artist id are looked up at Apple.
    function openArtistOf(item) {
        playerOpen = false
        if (item.source === "local") { artistsView.selectedArtist = item.artist; pushNav("artists", "") }
        else if (item.artistId) openArtistView(item.artistId)
        else if (item.appleId) backend.openArtistOf("song", item.appleId)
        else if (item.catalogId) backend.openArtistOf("album", item.catalogId)
    }
    function openAlbumOf(track) {
        playerOpen = false
        var own = allAlbums.filter(function(a) { return track.source === "local" && a.id === track.albumId })
        if (own.length) openAlbumView(own[0])
        else if (track.appleId) backend.openAppleLink("https://music.apple.com/song/" + track.appleId)
    }
    Connections {
        target: Nav
        function onArtistRequested(item) { win.openArtistOf(item) }
        function onAlbumRequested(track) { win.openAlbumOf(track) }
    }

    // An item of one of Apple's pages: albums and playlists carry their data, the rest is a link
    function openWebItem(item) {
        if (item.kind === "album") openAlbumView(item.data)
        else if (item.kind === "playlist") openPlaylistView(item.data)
        else openStation(item)
    }
    function openStation(item) { if (!/\/station\//.test(item.url) || !needsAccount()) backend.openAppleLink(item.url) }
    function playWebItem(item) {
        if (item.kind === "album") backend.playCatalogAlbum(JSON.stringify(item.data), false)
        else if (item.kind === "playlist") backend.playCatalogPlaylist(JSON.stringify(item.data), false)
        else openStation(item)
    }
    function webItemMenu(item, gx, gy) {
        if (item.kind === "album") openAlbumContextMenu(item.data, gx, gy)
        else if (item.kind === "playlist") openPlaylistContextMenu(item.data, gx, gy)
    }
    property bool settingsOpen: false
    readonly property bool playerBelow: win.appSettings.playerPosition === "bottom"
    property bool drmOpen: backend.appleSignedIn && !backend.drmReady
    property bool getInfoOpen: false
    property var getInfoTrack: ({})
    property bool smartDialogOpen: false

    // Context menu state
    property bool ctxOpen: false
    property real ctxX: 200
    property real ctxY: 200
    property string ctxTitle: ""
    property string ctxSubtitle: ""
    property var ctxItems: []
    property var ctxTarget: null
    property string ctxTargetKind: "" // "track" | "album" | "playlist" | "sidebarList"

    // `arg` says which album, playlist or artist: without it Back would show whatever was opened last
    function pushNav(route, mode, arg) {
        var cur = navHistory[navIndex]
        var key = detailKey(mode, arg)
        if (cur && cur.route === route && cur.detailMode === mode && cur.key === key) return
        var next = navHistory.slice(0, navIndex + 1)
        next.push({ route: route, detailMode: mode, arg: arg, key: key })
        if (next.length > 30) next.shift()
        navHistory = next
        navIndex = navHistory.length - 1
        activeRoute = route
        detailMode = mode
        triggerViewTransition()
    }
    function detailKey(mode, arg) {
        if (!mode || !arg) return ""
        return mode === "artist" ? arg : Theme.safeParseJson(arg, ({})).id || ""
    }
    function travel(step) {
        navIndex += step
        var e = navHistory[navIndex]
        linkSongId = ""
        if (e.detailMode === "album" && e.key !== ((albumDetail.album || {}).id || "")) backend.openAlbumDetail(e.arg)
        else if (e.detailMode === "playlist" && e.key !== ((playlistDetail.playlist || {}).id || "")) {
            if (e.route.indexOf("smart:") === 0) backend.openSmartPlaylist(e.route.substring(6))
            else backend.openPlaylistDetail(e.arg)
        } else if (e.detailMode === "artist" && e.key !== ((artistDetail.artist || {}).id || "")) backend.openArtistDetail(e.arg)
        activeRoute = e.route
        detailMode = e.detailMode
        if (activeRoute.indexOf("all:") === 0) backend.loadAll(activeRoute.substring(4))
        if (activeRoute.indexOf("page:") === 0) { pageKey = activeRoute.substring(5); backend.loadWebPage(pageKey) }
        triggerViewTransition()
    }
    function goBack() { if (canGoBack) travel(-1) }
    function goForward() { if (canGoForward) travel(1) }

    function triggerViewTransition() {
        if (backend.reducedMotion) return
        viewAnim.restart()
    }

    function isItemPinned(id) {
        if (!id || !win.pinnedItems) return false
        for (var i = 0; i < win.pinnedItems.length; i++) {
            if (win.pinnedItems[i].id === id) return true
        }
        return false
    }

    function pinAlbum(a) {
        backend.togglePin(JSON.stringify({ id: a.id, kind: "album", title: a.title || qsTr("Album"), subtitle: a.artist || "", artworkUrl: a.artworkUrl || "", payloadJson: JSON.stringify(a) }))
    }
    function pinPlaylist(p) {
        backend.togglePin(JSON.stringify({ id: p.id, kind: "playlist", title: p.name || qsTr("Playlist"), subtitle: p.description || "", artworkUrl: p.artworkUrl || "", payloadJson: JSON.stringify(p) }))
    }

    function openGetInfo(trackObj) {
        var t = (trackObj && trackObj.id) ? trackObj : win.currentTrack
        if (!t || !t.id) return
        win.getInfoTrack = t
        win.getInfoOpen = true
    }

    function openTrackContextMenu(trackObj, gx, gy) {
        if (!trackObj || !trackObj.id) return
        win.ctxTarget = trackObj
        win.ctxTargetKind = "track"
        win.ctxX = gx
        win.ctxY = gy
        win.ctxTitle = trackObj.title || ""
        win.ctxSubtitle = trackObj.artist || ""
        var items = [{ label: qsTr("Play Now"), icon: "play", action: "play" }]
        if (signedIn || trackObj.source === "local") items.push(
            { label: qsTr("Play Next"), icon: "queue", action: "playNext" },
            { label: qsTr("Add to Queue"), icon: "plus", action: "addToQueue" })
        items.push({ separator: true })
        if (signedIn) items.push({ label: Theme.isFavorite(trackObj) ? qsTr("Remove from Favorites") : qsTr("Add to Favorites"), icon: Theme.isFavorite(trackObj) ? "star-fill" : "star", action: "favorite" })
        items.push({ label: trackObj.source === "local" ? qsTr("Song Info") : qsTr("Credits and Info"), icon: "info", action: "getInfo" })
        if (signedIn && trackObj.source !== "local" && trackObj.appleId) items.push({ label: qsTr("Start Radio"), icon: "radio", action: "radio" })
        if (trackObj.id === currentTrack.id) items.push({ label: sleepText || qsTr("Sleep Timer"), icon: "moon", action: "sleepMenu" })
        var apple = trackObj.source !== "local" && trackObj.appleId
        if (apple && backend.appleSignedIn && !win.allTracks.some(function(x) { return x.appleId === trackObj.appleId }))
            items.push({ label: qsTr("Add to Library"), icon: "plus", action: "addLibrary" })
        var own = signedIn ? win.ownPlaylists : []
        var list = detailMode === "playlist" && !playlistPage.info.isSmart ? ownPlaylists.find(function(p) { return p.id === playlistPage.info.id }) : null
        if (list && playlistPage.tracks.some(function(x) { return x.id === trackObj.id })) items.push({ label: qsTr("Remove from Playlist"), icon: "close", action: "removeFrom:" + list.id })
        var stored = libraryIds(function(x) { return x.id === trackObj.id || (trackObj.appleId && x.appleId === trackObj.appleId) })
        if (own.length > 0) items.push({ separator: true })
        for (var i = 0; i < own.length && i < 6; i++)
            items.push({ label: qsTr("Add to “%1”").arg(own[i].name), icon: "playlist", action: "addTo:" + own[i].id })
        if (own.length > 6) items.push({ label: qsTr("More Playlists…"), icon: "playlist", action: "lists:6" })
        if (trackObj.appleId || trackObj.source === "local") {
            items.push({ separator: true })
            items.push({ label: qsTr("Go to Album"), icon: "albums", action: "goAlbum" })
            items.push({ label: qsTr("Go to Artist"), icon: "user", action: "goArtist" })
        }
        if (signedIn && stored.length) items.push({ separator: true }, { label: qsTr("Delete from Library"), icon: "trash", action: "deleteSongs", danger: true })
        win.ctxItems = items
        win.ctxOpen = true
    }

    // Ids of the songs Apple keeps in the library
    function libraryIds(test) { return allTracks.filter(function(x) { return x.id.indexOf("am_i.") === 0 && test(x) }).map(function(x) { return x.id }) }

    function openAlbumContextMenu(albObj, gx, gy) {
        if (!albObj || !albObj.id) return
        win.ctxTarget = albObj
        win.ctxTargetKind = "album"
        win.ctxX = gx
        win.ctxY = gy
        win.ctxTitle = albObj.title || ""
        win.ctxSubtitle = albObj.artist || ""
        var pinned = win.isItemPinned(albObj.id)
        var items = [
            { label: qsTr("Play Now"), icon: "play", action: "play" },
            { label: qsTr("Shuffle"), icon: "shuffle", action: "shuffle" },
            { label: qsTr("Open Album"), icon: "music", action: "open" },
            { separator: true }
        ]
        if (signedIn) items.push({ label: pinned ? qsTr("Unpin") : qsTr("Pin to Sidebar"), icon: "pin", action: "pin" })
        if (signedIn && albObj.source === "apple_music" && albObj.catalogId) {
            items.push({ label: qsTr("Add to Library"), icon: "plus", action: "addLibrary" })
        }
        if (albObj.artist) {
            items.push({ label: qsTr("Go to Artist"), icon: "user", action: "goArtist" })
        }
        if (signedIn && libraryIds(function(x) { return x.albumId === albObj.id }).length)
            items.push({ label: qsTr("Delete from Library"), icon: "trash", action: "deleteSongs", danger: true })
        win.ctxItems = items
        win.ctxOpen = true
    }

    function openPlaylistContextMenu(plObj, gx, gy) {
        if (!plObj || !plObj.id) return
        win.ctxTarget = plObj
        win.ctxTargetKind = "playlist"
        win.ctxX = gx
        win.ctxY = gy
        win.ctxTitle = plObj.name || qsTr("Playlist")
        win.ctxSubtitle = plObj.description || "Apple Music"
        var pinned = win.isItemPinned(plObj.id)
        win.ctxItems = [
            { label: qsTr("Play Now"), icon: "play", action: "play" },
            { label: qsTr("Shuffle"), icon: "shuffle", action: "shuffle" },
            { label: qsTr("Open Playlist"), icon: "playlist", action: "open" }
        ]
        if (signedIn) win.ctxItems = win.ctxItems.concat([{ separator: true }, { label: pinned ? qsTr("Unpin") : qsTr("Pin to Sidebar"), icon: "pin", action: "pin" }])
        if (ownPlaylists.some(function(p) { return p.id === plObj.id })) win.ctxItems = win.ctxItems.concat([{ label: qsTr("Edit Playlist…"), icon: "pencil", action: "edit" }])
        win.ctxOpen = true
    }

    // Right-click on a sidebar playlist: only lists the user made can be deleted
    function openSidebarListMenu(kind, id, name, gx, gy) {
        win.ctxTarget = { id: id, kind: kind }
        win.ctxTargetKind = "sidebarList"
        win.ctxX = gx
        win.ctxY = gy
        win.ctxTitle = name
        win.ctxSubtitle = kind === "smart" ? qsTr("Smart Playlist") : qsTr("Playlist")
        var own = kind === "smart" || ownPlaylists.some(function(p) { return p.id === id }), items = []
        if (own && kind !== "smart") items.push({ label: qsTr("Edit Playlist…"), icon: "pencil", action: "edit" })
        if (kind === "apple") items.push({ label: qsTr("Move to Folder…"), icon: "folder", action: "folders" })
        if (own) items.push({ separator: true }, { label: qsTr("Delete Playlist"), icon: "trash", action: "delete", danger: true })
        win.ctxItems = items
        win.ctxOpen = true
    }
    property var folders: Theme.safeParseJson(backend.foldersJson, [])
    function openFolderPicker(list, name) {
        var now = folders.find(function(f) { return f.lists.indexOf(list.id) >= 0 })
        var items = folders.filter(function(f) { return f !== now }).map(function(f) { return { label: f.name, icon: "folder", action: "folder:" + f.id } })
        if (now) items.push({ separator: true }, { label: qsTr("Out of “%1”").arg(now.name), icon: "back", action: "folder:" })
        if (!items.length) items.push({ label: qsTr("New Folder"), icon: "plus", action: "newFolder" })
        ctxTarget = list
        ctxTargetKind = "sidebarList"
        ctxTitle = name
        ctxSubtitle = qsTr("Move to Folder")
        ctxItems = items
        ctxOpen = true
    }
    function openFolderMenu(f, gx, gy) {
        if (f.lists.length || folders.some(function(x) { return x.parent === f.id })) return // deleting a full one would delete its playlists too
        openActionsMenu(f.name, [{ label: qsTr("Delete Folder"), icon: "trash", action: "deleteFolder:" + f.id, danger: true }], gx, gy)
    }
    // The songs of the list are needed, so its page opens behind the window
    function editPlaylist(id) {
        var list = allPlaylists.find(function(p) { return p.id === id })
        if (!list) return
        if (detailMode !== "playlist" || playlistPage.info.id !== id) sidebar.navigate("playlist:" + id)
        editorList = id
        editorOpen = true
    }

    function deleteList(t) {
        if (t.kind === "smart") backend.deleteSmartPlaylist(t.id)
        else backend.deletePlaylist(t.id)
        if (win.activeRoute === (t.kind === "smart" ? "smart:" : "playlist:") + t.id) win.pushNav("home", "")
    }

    // Second page of "add to list", for people with many lists
    function openListPicker(track, from) {
        var own = win.ownPlaylists, items = []
        for (var i = from; i < own.length && i < from + 14; i++)
            items.push({ label: own[i].name, icon: "playlist", action: "addTo:" + own[i].id })
        if (own.length > from + 14) items.push({ label: qsTr("More Playlists…"), icon: "playlist", action: "lists:" + (from + 14) })
        win.ctxTarget = track
        win.ctxTargetKind = "track"
        win.ctxTitle = qsTr("Add to Playlist")
        win.ctxSubtitle = track.title
        win.ctxItems = items
        win.ctxOpen = true
    }

    function openSettings(section) {
        settingsDialog.section = section
        settingsOpen = true
    }

    function openActionsMenu(title, items, gx, gy) {
        win.ctxTarget = ({})
        win.ctxTargetKind = "app"
        win.ctxX = gx
        win.ctxY = gy
        win.ctxTitle = title
        win.ctxSubtitle = ""
        win.ctxItems = items
        win.ctxOpen = true
    }

    function handleContextAction(action) {
        var t = win.ctxTarget
        if (!t) return
        if (win.ctxTargetKind === "app") {
            if (action === "fullPlayer") win.playerOpen = true
            else if (action === "miniPlayer") miniPlayerWin.visible = true
            else if (action === "settings") win.openSettings("general")
            else if (action === "newList") sidebar.startNewPlaylist()
            else if (action === "newFolder") sidebar.startNewPlaylist(true)
            else if (action === "sleepMenu") Qt.callLater(win.openSleepMenu, win.ctxX, win.ctxY)
            else if (action.indexOf("sleep:") === 0) win.startSleep(Number(action.substring(6)))
            else if (action.indexOf("deleteFolder:") === 0) backend.deleteFolder(action.substring(13))
            else if (action === "import") win.importOpen = true
            else if (action === "newSmart") win.smartDialogOpen = true
            return
        }
        if (win.ctxTargetKind === "track") {
            if (action === "play") backend.playTrackListJson(JSON.stringify([t]), 0, false)
            else if (action === "playNext") backend.playNext(t.id)
            else if (action === "addToQueue") backend.addToQueue(t.id)
            else if (action === "favorite") backend.toggleFavorite(t.id)
            else if (action === "getInfo") win.openGetInfo(t)
            else if (action === "sleepMenu") Qt.callLater(win.openSleepMenu, win.ctxX, win.ctxY)
            else if (action === "radio") win.startRadio(t.appleId)
            else if (action.indexOf("removeFrom:") === 0) backend.removeFromPlaylist(action.substring(11), t.id)
            else if (action === "deleteSongs") win.songsToDelete = { ids: libraryIds(function(x) { return x.id === t.id || (t.appleId && x.appleId === t.appleId) }), name: t.title }
            else if (action === "goAlbum") win.openAlbumOf(t)
            else if (action === "addLibrary") backend.addCatalogToLibrary("song", t.appleId)
            else if (action.indexOf("lists:") === 0) Qt.callLater(win.openListPicker, t, Number(action.substring(6)))
            else if (action.indexOf("addTo:") === 0) backend.addToPlaylist(action.substring(6), t.id)
            else if (action === "goArtist") win.openArtistOf(t)
        } else if (win.ctxTargetKind === "album") {
            if (action === "play") backend.playCatalogAlbum(JSON.stringify(t), false)
            else if (action === "shuffle") backend.playCatalogAlbum(JSON.stringify(t), true)
            else if (action === "open") win.openAlbumView(t)
            else if (action === "pin") win.pinAlbum(t)
            else if (action === "deleteSongs") win.songsToDelete = { ids: libraryIds(function(x) { return x.albumId === t.id }), name: t.title }
            else if (action === "addLibrary" && t.catalogId) backend.addCatalogToLibrary("album", t.catalogId)
            else if (action === "goArtist") win.openArtistOf(t)
        } else if (win.ctxTargetKind === "sidebarList") {
            if (action === "edit") win.editPlaylist(t.id)
            else if (action === "folders") Qt.callLater(win.openFolderPicker, t, win.ctxTitle)
            else if (action === "newFolder") sidebar.startNewPlaylist(true)
            else if (action.indexOf("folder:") === 0) backend.moveToFolder(t.id, action.substring(7))
            if (action !== "delete") return
            if (t.kind === "apple") win.deleteTarget = { id: t.id, kind: t.kind, name: win.ctxTitle }
            else win.deleteList(t)
        } else if (win.ctxTargetKind === "playlist") {
            if (action === "play") backend.playCatalogPlaylist(JSON.stringify(t), false)
            else if (action === "shuffle") backend.playCatalogPlaylist(JSON.stringify(t), true)
            else if (action === "open") win.openPlaylistView(t)
            else if (action === "pin") win.pinPlaylist(t)
            else if (action === "edit") win.editPlaylist(t.id)
        }
    }

    function openAlbumView(alb) {
        if (!alb) return
        rememberSearch()
        win.linkSongId = ""
        backend.openAlbumDetail(JSON.stringify(alb))
        win.pushNav(win.activeRoute, "album", JSON.stringify(alb))
    }

    function openPlaylistView(pl) {
        if (!pl) return
        rememberSearch()
        backend.openPlaylistDetail(JSON.stringify(pl))
        win.pushNav(win.activeRoute, "playlist", JSON.stringify(pl))
    }

    // Cards in the rows under an album or artist
    function openShelfItem(x) {
        if (x.kind === "artist") openArtistView(x.id)
        else if (x.kind === "playlist") openPlaylistView(x)
        else if (x.kind === "station") openStation(x)
        else openAlbumView(x)
    }
    function playShelfItem(x) {
        if (x.kind === "playlist") backend.playCatalogPlaylist(JSON.stringify(x), false)
        else if (x.kind === "station") openStation(x)
        else backend.playCatalogAlbum(JSON.stringify(x), false)
    }
    function openShelfMenu(x, gx, gy) {
        if (x.kind === "playlist") openPlaylistContextMenu(x, gx, gy)
        else if (x.kind === "album") openAlbumContextMenu(x, gx, gy)
    }

    function openArtistView(artistId) {
        if (!artistId || artistId.length === 0) return
        rememberSearch()
        backend.openArtistDetail(artistId)
        win.pushNav(win.activeRoute, "artist", artistId)
    }

    // Keyboard shortcuts matching macOS Music
    readonly property bool free: !locked && !ctxOpen
    readonly property var shortcuts: [
        { id: "play", keys: "Space", label: qsTr("Play or pause") },
        { id: "next", keys: "Ctrl+Right", label: qsTr("Next song") },
        { id: "previous", keys: "Ctrl+Left", label: qsTr("Previous song") },
        { id: "louder", keys: "Ctrl+Up", label: qsTr("Louder") },
        { id: "quieter", keys: "Ctrl+Down", label: qsTr("Quieter") },
        { id: "mute", keys: "M", label: qsTr("Mute or unmute") },
        { id: "back", keys: "Alt+Left", label: qsTr("Back (also a side button of the mouse)") },
        { id: "forward", keys: "Alt+Right", label: qsTr("Forward (also a side button of the mouse)") },
        { id: "search", keys: "Ctrl+F", label: qsTr("Search") },
        { id: "lyrics", keys: "Ctrl+L", label: qsTr("Lyrics") },
        { id: "queue", keys: "Ctrl+U", label: qsTr("Up Next") },
        { id: "fullPlayer", keys: "Ctrl+Shift+F", label: qsTr("Full player") },
        { id: "info", keys: "Ctrl+I", label: qsTr("Song info") },
        { id: "settings", keys: "Ctrl+,", label: qsTr("Settings") }
    ]
    function shortcutUsable(id, keys) {
        if (settingsDialog.capturing) return false
        if (typing && (["play", "next", "previous"].indexOf(id) >= 0 || !/Ctrl|Alt|Meta|^F\d/.test(keys))) return false
        if (id === "settings") return settingsOpen || free
        return free && (!playerOpen || ["play", "next", "previous", "louder", "quieter", "mute", "fullPlayer", "info"].indexOf(id) >= 0)
    }
    function runShortcut(id) {
        if (id === "play") backend.togglePlayPause()
        else if (id === "next") backend.nextTrack()
        else if (id === "previous") backend.previousTrack()
        else if (id === "louder") backend.setVolumeLevel(backend.volume + 0.05)
        else if (id === "quieter") backend.setVolumeLevel(backend.volume - 0.05)
        else if (id === "mute") backend.toggleMute()
        else if (id === "back") goBack()
        else if (id === "forward") goForward()
        else if (id === "search") sidebar.focusSearch()
        else if (id === "lyrics" || id === "queue") togglePanel(id)
        else if (id === "fullPlayer") playerOpen = !playerOpen
        else if (id === "info") openGetInfo(currentTrack)
        else if (settingsOpen) settingsOpen = false
        else openSettings(settingsDialog.section)
    }
    Instantiator {
        model: win.shortcuts
        Shortcut {
            sequence: settingsDialog.keysOf(modelData)
            enabled: win.shortcutUsable(modelData.id, sequence)
            autoRepeat: modelData.id !== "mute"
            onActivated: win.runShortcut(modelData.id)
        }
    }
    Shortcut { sequence: "Escape"; enabled: !settingsDialog.capturing; onActivated: {
        if (win.ctxOpen) win.ctxOpen = false
        else if (win.accountAsked) win.accountAsked = false
        else if (win.signOutAsked) win.signOutAsked = false
        else if (win.songsToDelete) win.songsToDelete = null
        else if (win.coverOpen) win.coverOpen = false
        else if (win.forgetAsked) win.forgetAsked = false
        else if (win.editorOpen) win.editorOpen = false
        else if (win.welcomeOpen) return // needs an answer
        else if (win.drmOpen) win.drmOpen = false
        else if (win.settingsOpen) win.settingsOpen = false
        else if (win.getInfoOpen) win.getInfoOpen = false
        else if (win.smartDialogOpen) win.smartDialogOpen = false
        else if (win.explicitOpen) win.explicitOpen = false
        else if (win.importOpen) win.importOpen = false
        else if (win.deleteTarget) win.deleteTarget = null
        else if (win.playerOpen) win.playerOpen = false
        else if (sidebar.cancelInput()) return
        else if (win.sidePanel) win.sidePanel = ""
        else if (win.canGoBack) win.goBack()
    } }

    // Plays Apple's stream; never visible
    HiddenMusicKitPlayer {
        id: hiddenMusicKit
        appleSignedIn: backend.appleSignedIn
        storefront: backend.appleStorefront
        devToken: backend.appleDevToken
        userToken: backend.appleUserToken
        commandJson: backend.appleCommandJson
        volume: win.loudness
        eq: win.eqState
        nextSong: Theme.safeParseJson(backend.appleNextJson, null)
        nearSongs: [win.queueTracks[0], win.queueTracks[1], win.historyTracks[0]].filter(function(t) { return t && t.source === "apple_music" && t.appleId }).map(win.songFacts)
        Component.onCompleted: {
            var t = win.currentTrack // from the last time
            if (t.source === "apple_music" && t.appleId) restoredSong = { song: win.songFacts(t), at: backend.positionMs > 2000 ? backend.positionMs / 1000 : 0 }
        }
        onPlaybackStateReported: function(playing, posMs, durMs, audible) { backend.reportApplePlaybackState(playing, posMs, durMs, audible) }
        onAdvanced: function(id) { backend.reportAppleAdvanced(id) }
        onTrackEnded: backend.reportAppleTrackEnded()
        onRadioItem: function(id, title, artist, artwork) { backend.reportRadioItem(id, title, artist, artwork) }
        onPlaybackError: function(msg) { backend.reportApplePlaybackError(msg) }
    }

    FolderDialog {
        id: offlineDialog
        title: qsTr("Choose where added music is kept")
        onAccepted: {
            settingsDialog.set("offlineFolder", Theme.filePath(selectedFolder))
            backend.scanFolder(selectedFolder.toString())
        }
    }
    FileDialog {
        id: coverDialog
        property string big: ""
        title: qsTr("Save cover")
        fileMode: FileDialog.SaveFile
        defaultSuffix: "jpg"
        nameFilters: [qsTr("Pictures") + " (*.jpg)"]
        onAccepted: backend.saveCover(big, selectedFile.toString())
    }
    FileDialog {
        id: filesDialog
        title: qsTr("Add music files")
        fileMode: FileDialog.OpenFiles
        nameFilters: [qsTr("Music") + " (*.flac *.alac *.m4a *.mp3 *.wav *.aiff *.aif *.ogg *.opus)"]
        onAccepted: win.addMusic(selectedFiles)
    }
    function addMusic(urls) {
        var list = []
        for (var i = 0; i < urls.length; i++) list.push(urls[i].toString())
        backend.importFiles(JSON.stringify(list))
        pushNav("local", "")
    }

    FolderDialog {
        id: folderDialog
        title: qsTr("Choose a local music folder (FLAC, ALAC, WAV, MP3)")
        onAccepted: backend.scanFolder(selectedFolder.toString())
    }

    // Main Shell Layout: translucent sidebar / top bar / canvas over the compositor blur
    Item {
        id: shellRoot
        anchors.fill: parent

        // Rounded window mask for the full-screen lyrics layer
        Item {
            id: windowMaskItem
            anchors.fill: parent
            visible: false
            layer.enabled: true
            Rectangle {
                anchors.fill: parent
                radius: win.windowCornerRadius
                color: "#FFFFFF"
            }
        }

        // Everything behind the overlays; softly blurred while a dialog is up
        Item {
            id: appContent
            anchors.fill: parent
            // Nothing behind a dialog, menu or the full player reacts: no clicks, wheel, hover or typing
            enabled: !win.locked && !win.ctxOpen && !win.playerOpen
            layer.enabled: win.dialogOpen && GraphicsInfo.api !== GraphicsInfo.Software
            layer.effect: MultiEffect {
                blurEnabled: true
                blur: 0.7
                blurMax: 40
                autoPaddingEnabled: false
            }

        Item {
            id: contentHost
            objectName: "pages"
            anchors.top: windowBar.bottom
            anchors.bottom: parent.bottom
            anchors.left: sidebar.right
            anchors.right: parent.right
            anchors.rightMargin: win.sidePanel ? sidePanelItem.width : 0
            clip: true

            Rectangle {
                anchors.fill: parent
                // A page of its own color paints itself; the others take the song's, when the settings say so
                color: Theme.page && win.detailMode === "" ? Theme.page.bg : Theme.winCanvas
                Behavior on color { ColorAnimation { duration: 500 } }
                bottomRightRadius: contentHost.anchors.rightMargin > 0 ? 0 : win.windowCornerRadius
            }

            // Active View Container (unobstructed full height — zero floating bottom bar covering album covers!)
            Item {
                id: viewHost
                anchors.fill: parent
                property real enterOffset: 0
                transform: Translate { y: viewHost.enterOffset }

                ParallelAnimation {
                    id: viewAnim
                    NumberAnimation { target: viewHost; property: "opacity"; from: 0.88; to: 1.0; duration: 160; easing.type: Easing.OutCubic }
                    NumberAnimation { target: viewHost; property: "enterOffset"; from: 6; to: 0; duration: 180; easing.type: Easing.OutCubic }
                }

                HomeView {
                    id: homeViewItem
                    anchors.fill: parent
                    visible: win.activeRoute === "home" && win.detailMode === ""
                    albums: win.allAlbums
                    charts: win.chartsData
                    recommendations: win.recommendations
                    recentPlayed: win.recentPlayedTracks
                    onOpenStation: function(st) { win.openStation(st) }
                    onOpenFavorites: win.pushNav("favorites", "")
                    appleSignedIn: backend.appleSignedIn
                    currentTrackId: win.currentTrack.id || ""
                    isPlaying: backend.isPlaying
                    onOpenAlbum: function(alb) { win.openAlbumView(alb) }
                    onOpenPlaylist: function(pl) { win.openPlaylistView(pl) }
                    onPlayAlbum: function(alb) { backend.playCatalogAlbum(JSON.stringify(alb), false) }
                    onPlayPlaylist: function(pl) { backend.playCatalogPlaylist(JSON.stringify(pl), false) }
                    onPlayTrackList: function(list, idx, shuf) { backend.playTrackListJson(JSON.stringify(list), idx, shuf) }
                    onOpenAppleSignIn: if (win.signedIn) win.openSettings("account"); else signInWindow.show()
                    onOpenTrackMenu: function(t, gx, gy) { win.openTrackContextMenu(t, gx, gy) }
                    onOpenAlbumMenu: function(a, gx, gy) { win.openAlbumContextMenu(a, gx, gy) }
                    onOpenPlaylistMenu: function(p, gx, gy) { win.openPlaylistContextMenu(p, gx, gy) }
                }

                // New and Radio stay once built, so going back to them is instant; other pages share one
                Component {
                    id: editorialPage
                    EditorialView {
                        id: editorialView
                        readonly property string key: parent ? parent.key : ""

                        heading: editorialView.key === "new" ? qsTr("New") : editorialView.key === "radio" ? qsTr("Radio") : ""
                        page: win.webPage(editorialView.key)
                        currentTrackId: win.currentTrack.id || ""
                        isPlaying: backend.isPlaying
                        onOpenItem: function(it) { win.openWebItem(it) }
                        onPlayItem: function(it) { win.playWebItem(it) }
                        onOpenItemMenu: function(it, gx, gy) { win.webItemMenu(it, gx, gy) }
                        onOpenLink: function(url) { backend.openAppleLink(url) }
                        onPlayTrackList: function(list, idx, shuf) { backend.playTrackListJson(JSON.stringify(list), idx, shuf) }
                        onOpenTrackMenu: function(t, gx, gy) { win.openTrackContextMenu(t, gx, gy) }
                        onRetry: backend.loadWebPage(editorialView.key)
                        recent: editorialView.key === "search" ? win.appSettings.recentSearches || [] : []
                        onRecentPicked: function(words) { sidebar.setSearch(words); backend.search(words) }
                        onRecentCleared: settingsDialog.set("recentSearches", [])
                    }
                }
                Repeater {
                    model: ["new", "radio", ""]
                    Loader {
                        id: slot
                        readonly property string key: {
                            if (modelData) return modelData
                            if (win.activeRoute === "search" && !win.searchResults.query) return "search"
                            return win.activeRoute.indexOf("page:") === 0 ? win.pageKey : ""
                        }
                        readonly property bool current: key.length > 0 && (!modelData || win.activeRoute === modelData)
                        readonly property string shown: current ? key : ""
                        property bool visited: false
                        anchors.fill: parent
                        asynchronous: true
                        active: modelData ? visited : key.length > 0
                        visible: current && win.detailMode === ""
                        sourceComponent: editorialPage
                        // Coming back starts at the top anyway, so a page nobody returns to need not wait in memory
                        Timer { interval: 300000; running: slot.visited && !slot.current; onTriggered: slot.visited = false }
                        onShownChanged: {
                            if (!shown) return
                            visited = true
                            backend.loadWebPage(shown)
                            if (item) item.contentY = 0
                        }
                        PageSkeleton { visible: slot.status === Loader.Loading; x: 36; y: 92; width: parent.width - 72; tile: Theme.tileWidth(parent.width, parent.width > 1150 ? 6 : 5, 20, 140, 210); big: Theme.tileWidth(parent.width, parent.width > 1000 ? 3 : 2, 20, 260, 460) }
                    }
                }

                LibraryAlbumsView {
                    anchors.fill: parent
                    visible: ["recent", "albums", "local"].indexOf(win.activeRoute) >= 0 && win.detailMode === ""
                    localOnly: win.activeRoute === "local"
                    byTitle: win.activeRoute === "albums"
                    wall: win.appSettings.albumsView === "wall"
                    wallSize: win.appSettings.wallSize || 140
                    onViewPicked: function(v) { settingsDialog.set("albumsView", v) }
                    onWallSizePicked: function(px) { settingsDialog.set("wallSize", px) }
                    albums: win.allAlbums
                    onOpenAlbum: function(alb) { win.openAlbumView(alb) }
                    onPlayAlbum: function(alb) { backend.playCatalogAlbum(JSON.stringify(alb), false) }
                    onOpenAlbumMenu: function(a, gx, gy) { win.openAlbumContextMenu(a, gx, gy) }
                    onOpenFolderPicker: folderDialog.open()
                    onAddFiles: filesDialog.open()
                }

                ArtistsLibraryView {
                    id: artistsView
                    anchors.fill: parent
                    visible: win.activeRoute === "artists" && win.detailMode === ""
                    tracks: win.allTracks
                    albums: win.allAlbums
                    currentTrackId: win.currentTrack.id || ""
                    isPlaying: backend.isPlaying
                    onPlayTrackList: function(list, idx, shuf) { backend.playTrackListJson(JSON.stringify(list), idx, shuf) }
                    onOpenAlbum: function(alb) { win.openAlbumView(alb) }
                    onOpenTrackMenu: function(t, gx, gy) { win.openTrackContextMenu(t, gx, gy) }
                }

                LibrarySongsView {
                    anchors.fill: parent
                    visible: (win.activeRoute === "songs" || win.activeRoute === "favorites") && win.detailMode === ""
                    showFavorites: win.activeRoute === "favorites"
                    heading: win.activeRoute === "favorites" ? qsTr("Favorite Songs") : qsTr("Songs")
                    all: {
                        if (win.activeRoute === "favorites") {
                            return win.allTracks.filter(function(t) { return !!t.isFavorite })
                        }
                        return win.allTracks
                    }
                    currentTrackId: win.currentTrack.id || ""
                    isPlaying: backend.isPlaying
                    onPlayTrack: function(idx) { backend.playTrackListJson(JSON.stringify(tracks), idx, false) }
                    onToggleFavorite: function(t) { win.star(t) }
                    onOpenTrackMenu: function(t, gx, gy) { win.openTrackContextMenu(t, gx, gy) }
                }

                DetailView {
                    id: albumPage
                    onSeeAll: function(key, title) { win.seeAll(key, title) }
                    shelves: win.detailShelves.id === info.catalogId ? (win.detailShelves.shelves || []) : []
                    onOpenItem: function(x) { win.openShelfItem(x) }
                    onPlayItem: function(x) { win.playShelfItem(x) }
                    onOpenItemMenu: function(x, gx, gy) { win.openShelfMenu(x, gx, gy) }
                    anchors.fill: parent
                    visible: win.detailMode === "album"
                    kind: "album"
                    bottomRightRadius: contentHost.anchors.rightMargin > 0 ? 0 : win.windowCornerRadius
                    info: win.albumDetail.album || ({})
                    tracks: win.albumDetail.tracks || []
                    loading: !!win.albumDetail.loading
                    highlightId: win.linkSongId
                    currentTrackId: win.currentTrack.id || ""
                    isPlaying: backend.isPlaying
                    isPinned: win.isItemPinned(info.id)
                    onPlayTrackList: function(list, idx, shuf) { backend.playTrackListJson(JSON.stringify(list), idx, shuf) }
                    onToggleFavorite: function(t) { win.star(t) }
                    onAddToLibrary: if (info.catalogId && !win.needsAccount()) backend.addCatalogToLibrary("album", info.catalogId)
                    onTogglePin: if (info.id && !win.needsAccount()) win.pinAlbum(info)
                    onOpenTrackMenu: function(t, gx, gy) { win.openTrackContextMenu(t, gx, gy) }
                    onOpenMenu: function(gx, gy) { win.openAlbumContextMenu(info, gx, gy) }
                }

                ArtistDetailView {
                    id: artistPage
                    onStartRadio: win.startRadio(artist.id)
                    onSeeAll: function(key, title) { win.seeAll(key, title) }
                    bottomRightRadius: contentHost.anchors.rightMargin > 0 ? 0 : win.windowCornerRadius
                    shelves: win.detailShelves.id === artist.id ? (win.detailShelves.shelves || []) : []
                    onOpenItem: function(x) { win.openShelfItem(x) }
                    onPlayItem: function(x) { win.playShelfItem(x) }
                    onOpenItemMenu: function(x, gx, gy) { win.openShelfMenu(x, gx, gy) }
                    anchors.fill: parent
                    visible: win.detailMode === "artist"
                    detail: win.artistDetail
                    currentTrackId: win.currentTrack.id || ""
                    isPlaying: backend.isPlaying
                    onOpenAlbum: function(alb) { win.openAlbumView(alb) }
                    onPlayAlbum: function(alb) { backend.playCatalogAlbum(JSON.stringify(alb), false) }
                    onPlayTrackList: function(list, idx, shuf) { backend.playTrackListJson(JSON.stringify(list), idx, shuf) }
                    onOpenTrackMenu: function(t, gx, gy) { win.openTrackContextMenu(t, gx, gy) }
                    onOpenAlbumMenu: function(a, gx, gy) { win.openAlbumContextMenu(a, gx, gy) }
                }

                DetailView {
                    id: playlistPage
                    anchors.fill: parent
                    visible: win.detailMode === "playlist"
                    kind: "playlist"
                    bottomRightRadius: contentHost.anchors.rightMargin > 0 ? 0 : win.windowCornerRadius
                    info: win.playlistDetail.playlist || ({})
                    tracks: win.playlistDetail.tracks || []
                    loading: !!win.playlistDetail.loading
                    currentTrackId: win.currentTrack.id || ""
                    isPlaying: backend.isPlaying
                    isPinned: win.isItemPinned(info.id)
                    onPlayTrackList: function(list, idx, shuf) { backend.playTrackListJson(JSON.stringify(list), idx, shuf); backend.queueTitle = info.name || "" }
                    onToggleFavorite: function(t) { win.star(t) }
                    onAddToLibrary: if (info.id && !win.needsAccount()) backend.addCatalogToLibrary("playlist", info.id.replace("am_pl_", ""))
                    onTogglePin: if (info.id && !win.needsAccount()) win.pinPlaylist(info)
                    onOpenTrackMenu: function(t, gx, gy) { win.openTrackContextMenu(t, gx, gy) }
                    onOpenMenu: function(gx, gy) { win.openPlaylistContextMenu(info, gx, gy) }
                }

                ReplayView {
                    anchors.fill: parent
                    visible: win.activeRoute === "replay" && win.detailMode === ""
                    summary: Theme.safeParseJson(backend.listeningJson, ({}))
                    currentTrackId: win.currentTrack.id || ""
                    isPlaying: backend.isPlaying
                    onPeriodRequested: function(p) { backend.loadListening(p) }
                    onPlayTrackList: function(list, idx, shuf) { backend.playTrackListJson(JSON.stringify(list), idx, shuf) }
                    onOpenTrackMenu: function(t, gx, gy) { win.openTrackContextMenu(t, gx, gy) }
                    onForgetRequested: win.forgetAsked = true
                }

                SeeAllView {
                    readonly property string key: win.activeRoute.indexOf("all:") === 0 ? win.activeRoute.substring(4) : ""
                    anchors.fill: parent
                    visible: key.length > 0 && win.detailMode === ""
                    heading: win.seeAllTitles[key] || ""
                    page: win.seeAllData.key === key ? win.seeAllData : ({ loading: true })
                    currentTrackId: win.currentTrack.id || ""
                    isPlaying: backend.isPlaying
                    onOpenItem: function(x) { win.openShelfItem(x) }
                    onPlayItem: function(x) { win.playShelfItem(x) }
                    onOpenItemMenu: function(x, gx, gy) { win.openShelfMenu(x, gx, gy) }
                    onPlayTrackList: function(list, idx, shuf) { backend.playTrackListJson(JSON.stringify(list), idx, shuf) }
                    onOpenTrackMenu: function(t, gx, gy) { win.openTrackContextMenu(t, gx, gy) }
                }

                SearchView {
                    anchors.fill: parent
                    onSeeAll: function(key, title) { win.seeAll(key, title) }
                    onOpenStation: function(st) { win.openStation(st) }
                    visible: win.activeRoute === "search" && win.detailMode === "" && !!win.searchResults.query
                    results: win.searchResults
                    currentTrackId: win.currentTrack.id || ""
                    isPlaying: backend.isPlaying
                    onPlayTrackList: function(list, idx, shuf) { win.rememberSearch(); backend.playTrackListJson(JSON.stringify(list), idx, shuf) }
                    onOpenAlbum: function(alb) { win.openAlbumView(alb) }
                    onOpenPlaylist: function(pl) { win.openPlaylistView(pl) }
                    onPlayAlbum: function(alb) { backend.playCatalogAlbum(JSON.stringify(alb), false) }
                    onPlayPlaylist: function(pl) { backend.playCatalogPlaylist(JSON.stringify(pl), false) }
                    onOpenTrackMenu: function(t, gx, gy) { win.openTrackContextMenu(t, gx, gy) }
                    onOpenAlbumMenu: function(a, gx, gy) { win.openAlbumContextMenu(a, gx, gy) }
                    onOpenPlaylistMenu: function(p, gx, gy) { win.openPlaylistContextMenu(p, gx, gy) }
                }
            }
        }

        // Docked top transport bar (54px)
        // The strip with the window buttons. The docked player covers it; on its own it is slim.
        Item {
            id: windowBar
            z: 34
            anchors { top: parent.top; left: sidebar.right; right: parent.right }
            height: win.playerBelow ? 38 : 54
            Rectangle { anchors.fill: parent; visible: win.playerBelow; topRightRadius: win.windowCornerRadius; color: Theme.page ? Theme.page.bg : Theme.winCanvas; Behavior on color { ColorAnimation { duration: 260 } } }
            MouseArea { anchors.fill: parent; enabled: win.playerBelow; onPressed: win.startSystemMove(); onDoubleClicked: win.toggleMaximize() }
            Row {
                visible: win.playerBelow
                anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                spacing: 2
                Repeater {
                    model: [["minimize", qsTr("Minimize")], [win.visibility === Window.Maximized ? "restore" : "maximize", qsTr("Maximize")], ["close", qsTr("Close")]]
                    IconButton { implicitWidth: 34; implicitHeight: 28; radius: 6; icon: modelData[0]; label: modelData[1]; iconSize: 12; iconColor: Theme.textSecondary; onClicked: { if (index === 0) win.showMinimized(); else if (index === 1) win.toggleMaximize(); else win.close() } }
                }
            }
        }

        TopPlayerBar {
            id: topBar
            z: 35
            floating: win.playerBelow
            backdrop: contentHost
            readonly property real room: contentHost.width
            x: floating ? sidebar.width + Math.round((room - width) / 2) : sidebar.width
            y: floating ? parent.height - height - 16 : 0
            width: floating ? Math.min(880, room - 40) : parent.width - sidebar.width
            cornerRadius: win.windowCornerRadius
            currentTrack: win.currentTrack
            isPlaying: backend.isPlaying
            positionMs: backend.positionMs
            durationMs: backend.durationMs
            volume: backend.volume
            shuffleEnabled: backend.shuffleEnabled
            repeatMode: backend.repeatMode
            audioBadge: backend.activeAudioBadge
            queueOpen: win.sidePanel === "queue"
            lyricsOpen: win.sidePanel === "lyrics"
            sleepText: win.sleepText
            songOpen: win.sidePanel === "song"
            onToggleSong: win.togglePanel("song")
            onSongDropped: function(song) { backend.playNext(song.id) }
            onSleepRequested: function(gx, gy) { win.openSleepMenu(gx, gy) }
            onToggleMute: backend.toggleMute()
            isMaximized: win.visibility === Window.Maximized

            onTogglePlayPause: backend.togglePlayPause()
            onPreviousTrack: backend.previousTrack()
            onNextTrack: backend.nextTrack()
            onSeekTo: function(ms) { backend.seekTo(Math.round(ms)) }
            onVolumeChangedByUser: function(v) { backend.setVolumeLevel(v) }
            onToggleShuffle: backend.toggleShuffle()
            onCycleRepeat: backend.cycleRepeat()
            onToggleFavorite: win.star(win.currentTrack)
            onToggleQueue: win.togglePanel("queue")
            onToggleLyrics: win.togglePanel("lyrics")
            onOpenFullPlayer: win.playerOpen = true
            onOpenTrackMenu: function(t, gx, gy) { win.openTrackContextMenu(t, gx, gy) }
            onWindowDragRequested: win.startSystemMove()
            onWindowMinimizeRequested: win.showMinimized()
            onWindowMaximizeRequested: win.toggleMaximize()
            onWindowCloseRequested: win.close()
        }

        Sidebar {
            id: sidebar
            z: 30
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            cornerRadius: win.windowCornerRadius
            onPlaylistMenuRequested: function(kind, id, name, gx, gy) { win.openSidebarListMenu(kind, id, name, gx, gy) }
            activeRoute: win.activeRoute
            canGoBack: win.canGoBack
            playlists: win.allPlaylists
            folders: win.folders
            // In a narrow window an open panel takes the names' place, so nothing lies over the page
            readonly property bool squeezed: !win.appSettings.sidebarCompact && !!win.sidePanel && win.width < 1100
            compact: !!win.appSettings.sidebarCompact || squeezed
            onCompactToggled: if (squeezed) win.sidePanel = ""; else settingsDialog.set("sidebarCompact", !win.appSettings.sidebarCompact)
            onSongDropped: function(id, song) { win.dropOnList(id, song) }
            onCreateFolderRequested: function(name) { backend.createFolder(name) }
            onFolderMenuRequested: function(f, gx, gy) { win.openFolderMenu(f, gx, gy) }
            smartPlaylists: win.smartPlaylists
            pins: win.pinnedItems
            appleSignedIn: backend.appleSignedIn
            profile: Theme.safeParseJson(backend.profileJson, ({}))
            localCount: backend.localTrackCount
            onGoBackRequested: win.goBack()
            onWindowMaximizeRequested: win.toggleMaximize()
            onWindowDragRequested: win.startSystemMove()
            onNavigate: function(route) {
                if (route.indexOf("playlist:") === 0) {
                    var pid = route.substring(9)
                    var found = null
                    for (var i = 0; i < win.allPlaylists.length; i++) {
                        if (win.allPlaylists[i].id === pid) { found = win.allPlaylists[i]; break }
                    }
                    if (found) {
                        backend.openPlaylistDetail(JSON.stringify(found))
                        win.pushNav(route, "playlist", JSON.stringify(found))
                        return
                    }
                }
                if (route === "home" && win.activeRoute === "home" && win.detailMode === "") {
                    homeViewItem.scrollToTop()
                }
                win.pushNav(route, "")
            }
            onSearchSubmitted: function(q) {
                win.pendingSearch = q
                searchDebounce.restart()
                win.pushNav("search", "")
            }
            onOpenAppleSignIn: if (win.signedIn) win.openSettings("account"); else signInWindow.show()
            onActionsRequested: function(gx, gy) {
                win.openActionsMenu("", [
                    { label: qsTr("Full Player"), icon: "expand", action: "fullPlayer" },
                    { label: qsTr("Mini Player"), icon: "miniplayer", action: "miniPlayer" },
                    { label: win.sleepText || qsTr("Sleep Timer"), icon: "moon", action: "sleepMenu" },
                    { separator: true },
                    { label: qsTr("Import Music"), icon: "import", action: "import" },
                    { label: qsTr("Settings"), icon: "settings", action: "settings" }
                ], gx, gy)
            }
            onCreateMenuRequested: function(gx, gy) {
                win.openActionsMenu("", [
                    { label: qsTr("New Playlist"), icon: "playlist", action: "newList" },
                    { label: qsTr("New Smart Playlist"), icon: "sparkle", action: "newSmart" },
                    { label: qsTr("New Folder"), icon: "folder", action: "newFolder" },
                    { label: qsTr("Import from Spotify or YouTube"), icon: "import", action: "import" }
                ], gx, gy)
            }
            onToggleTheme: settingsDialog.set("appearance", Theme.dark ? "light" : "dark")
            onCreatePlaylistRequested: function(name) { backend.createPlaylist(name) }
            onOpenSmartPlaylist: function(sid) {
                backend.openSmartPlaylist(sid)
                win.pushNav("smart:" + sid, "playlist", JSON.stringify(win.playlistDetail.playlist))
            }
            onOpenPinnedItem: function(pin) {
                if (!pin) return
                try {
                    if (pin.kind === "album") win.openAlbumView(JSON.parse(pin.payloadJson))
                    else if (pin.kind === "playlist") win.openPlaylistView(JSON.parse(pin.payloadJson))
                    else if (pin.kind === "artist") win.openArtistView(pin.payloadJson)
                } catch (e) {}
            }
            onRemovePinRequested: function(pid) { backend.removePin(pid) }
        }

        }

        SidePanel {
            id: sidePanelItem
            enabled: appContent.enabled
            // Keeps its content while sliding out
            property string lastMode: "lyrics"
            Connections { target: win; function onSidePanelChanged() { if (win.sidePanel) sidePanelItem.lastMode = win.sidePanel } }
            z: 32
            anchors { top: parent.top; topMargin: windowBar.height; bottom: parent.bottom }
            width: Math.min(340, Math.max(300, win.width * 0.25))
            x: win.sidePanel ? parent.width - width : parent.width
            visible: x < parent.width - 1
            Behavior on x { enabled: !backend.reducedMotion; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
            mode: lastMode
            queueTitle: backend.queueTitle
            durationMs: backend.durationMs
            signedIn: win.signedIn
            credits: Theme.safeParseJson(backend.creditsJson, ({}))
            onCreditsRequested: function(id) { backend.loadCredits(id) }
            onRadioRequested: function(t) { win.startRadio(t.appleId) }
            onFavoriteRequested: win.star(win.currentTrack)
            onSongMenuRequested: function(gx, gy) { win.openTrackContextMenu(win.currentTrack, gx, gy) }
            onSongDropped: function(song) { backend.addToQueue(song.id) }
            bottomRadius: win.windowCornerRadius
            currentTrack: win.currentTrack
            lyricsData: win.lyricsData
            positionMs: backend.positionMs
            audible: backend.audible
            isPlaying: backend.isPlaying
            previewing: win.previewing
            reducedMotion: backend.reducedMotion
            queue: win.queueTracks
            history: win.historyTracks
            autoplayEnabled: backend.autoplayEnabled
            onSeekTo: function(ms) { backend.seekTo(Math.round(ms)) }
            onPlayQueueIndex: function(idx) { backend.playQueueIndex(idx) }
            onRemoveQueueIndex: function(idx) { backend.removeQueueIndex(idx) }
            onMoveQueueItem: function(a, b) { backend.moveQueueItem(a, b) }
            onPlayHistoryTrack: function(t) { backend.playTrackListJson(JSON.stringify([t]), 0, false) }
            onClearQueue: backend.clearQueue()
            onToggleAutoplay: backend.toggleAutoplay()
        }

        FullPlayer {
            id: fullPlayer
            enabled: !win.locked && !win.ctxOpen
            anchors.fill: parent
            z: 45
            layer.enabled: win.windowCornerRadius > 0 && visible
            layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: windowMaskItem
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1.0
            }
            open: win.playerOpen
            look: win.appSettings.playerStyle || "cover"
            audible: backend.audible
            onLookPicked: function(v) { settingsDialog.set("playerStyle", v) }
            queueTitle: backend.queueTitle
            reducedMotion: backend.reducedMotion
            currentTrack: win.currentTrack
            isPlaying: backend.isPlaying
            positionMs: backend.positionMs
            durationMs: backend.durationMs
            volume: backend.volume
            previewing: win.previewing
            shuffleEnabled: backend.shuffleEnabled
            repeatMode: backend.repeatMode
            lyricsData: win.lyricsData
            queueTracks: win.queueTracks
            historyTracks: win.historyTracks
            autoplayEnabled: backend.autoplayEnabled
            onCloseRequested: win.playerOpen = false
            onMiniPlayerRequested: { win.playerOpen = false; miniPlayerWin.visible = true }
            onTogglePlayPause: backend.togglePlayPause()
            onPreviousTrack: backend.previousTrack()
            onNextTrack: backend.nextTrack()
            onSeekTo: function(ms) { backend.seekTo(Math.round(ms)) }
            onToggleMute: backend.toggleMute()
            onVolumeChangedByUser: function(v) { backend.setVolumeLevel(v) }
            onToggleFavorite: win.star(win.currentTrack)
            onToggleShuffle: backend.toggleShuffle()
            onCycleRepeat: backend.cycleRepeat()
            onPlayQueueIndex: function(idx) { backend.playQueueIndex(idx) }
            onRemoveQueueIndex: function(idx) { backend.removeQueueIndex(idx) }
            onMoveQueueItem: function(a, b) { backend.moveQueueItem(a, b) }
            onPlayHistoryTrack: function(t) { backend.playTrackListJson(JSON.stringify([t]), 0, false) }
            onClearQueue: backend.clearQueue()
            onToggleAutoplay: backend.toggleAutoplay()
            onOpenTrackMenu: function(t, gx, gy) { win.openTrackContextMenu(t, gx, gy) }
            onWindowDragRequested: win.startSystemMove()
        }

        // Takes every click, wheel, hover and cursor that a dialog above does not use
        MouseArea {
            anchors.fill: parent
            z: 49
            visible: win.locked
            hoverEnabled: true
            acceptedButtons: Qt.AllButtons
            cursorShape: Qt.ArrowCursor
            onWheel: function(w) { w.accepted = true }
        }

        PromptDialog {
            anchors.fill: parent
            z: 52
            open: win.deleteTarget !== null
            property string name: ""
            onOpenChanged: if (open) name = win.deleteTarget.name
            icon: "playlist"
            title: qsTr("Delete “%1”?").arg(name)
            body: qsTr("The playlist is removed from your Apple Music account and all your devices. The songs stay in your library.")
            primaryText: qsTr("Delete Playlist")
            secondaryText: qsTr("Cancel")
            onAccepted: { var d = win.deleteTarget; win.deleteTarget = null; if (d) win.deleteList(d) }
            onSecondary: win.deleteTarget = null
        }
        PromptDialog {
            anchors.fill: parent
            z: 52
            open: win.accountAsked
            icon: "lock"
            title: qsTr("Sign in to use this")
            body: qsTr("Without an account you can look around, hear previews and play your own files. Lyrics, queue, favorites, playlists, radio and full songs need your Apple Music account.")
            primaryText: qsTr("Sign in with Apple")
            secondaryText: qsTr("Not Now")
            onAccepted: { win.accountAsked = false; signInWindow.show() }
            onSecondary: win.accountAsked = false
        }
        PromptDialog {
            anchors.fill: parent
            z: 52
            open: win.signOutAsked
            icon: "person"
            title: qsTr("Sign out?")
            body: qsTr("The music stops and your Apple library is removed from this computer. Nothing changes in your Apple Music account, and it all comes back when you sign in again.")
            primaryText: qsTr("Sign Out")
            secondaryText: qsTr("Cancel")
            onAccepted: { win.signOutAsked = false; backend.signOutApple() }
            onSecondary: win.signOutAsked = false
        }
        PromptDialog {
            anchors.fill: parent
            z: 52
            open: win.songsToDelete !== null
            property string name: ""
            onOpenChanged: if (open) name = win.songsToDelete.name
            icon: "trash"
            title: qsTr("Delete “%1”?").arg(name)
            body: qsTr("It is deleted from your Apple Music library on all your devices. Files on this computer are not touched.")
            primaryText: qsTr("Delete from Library")
            secondaryText: qsTr("Cancel")
            onAccepted: { var d = win.songsToDelete; win.songsToDelete = null; if (d) backend.deleteFromLibrary(JSON.stringify(d.ids)) }
            onSecondary: win.songsToDelete = null
        }
        PlaylistEditor {
            anchors.fill: parent; z: 50
            open: win.editorOpen
            playlist: win.allPlaylists.find(function(p) { return p.id === win.editorList }) || ({})
            readonly property bool here: playlistPage.info.id === win.editorList
            loading: !here || playlistPage.loading
            tracks: here ? playlistPage.tracks : []
            onCloseRequested: win.editorOpen = false
            onSaved: function(name, shown, wanted) {
                win.editorOpen = false
                backend.editPlaylist(win.editorList, name, JSON.stringify(shown), JSON.stringify(wanted))
            }
        }
        CoverViewer {
            anchors.fill: parent; z: 53
            open: win.coverOpen
            url: win.coverUrl
            title: win.coverTitle
            onCloseRequested: win.coverOpen = false
            onSaveRequested: function(url) { coverDialog.big = url; coverDialog.currentFile = StandardPaths.writableLocation(StandardPaths.PicturesLocation) + "/" + encodeURIComponent((win.coverTitle || "Canto").replace(/[\/\\:*?"<>|]/g, "-")) + ".jpg"; coverDialog.open() }
        }
        PromptDialog {
            anchors.fill: parent
            z: 52
            open: win.forgetAsked
            icon: "chart"
            title: qsTr("Delete your listening history?")
            body: qsTr("The summary starts again from zero. Your library and your Apple Music account are not touched.")
            primaryText: qsTr("Delete History")
            secondaryText: qsTr("Cancel")
            onAccepted: { win.forgetAsked = false; backend.forgetListening() }
            onSecondary: win.forgetAsked = false
        }
        // The song held with the mouse, and what letting it go would do
        Rectangle {
            visible: Nav.dragSong !== null
            z: 66
            x: Math.min(parent.width - width - 8, Nav.dragPoint.x + 14); y: Math.min(parent.height - height - 8, Nav.dragPoint.y + 12)
            width: Math.min(280, chip.implicitWidth + 62); height: 46
            radius: 10
            color: Theme.popupBg
            border.width: 1; border.color: Nav.dropSpot ? Theme.accent : Theme.hairlineStrong
            RoundedImage { x: 6; y: 6; width: 34; height: 34; radius: 5; source: Nav.dragSong ? Nav.dragSong.artworkUrl || "" : "" }
            Column {
                id: chip
                anchors { left: parent.left; leftMargin: 49; verticalCenter: parent.verticalCenter }
                Text { width: Math.min(implicitWidth, 218); text: Nav.dragSong ? Nav.dragSong.title || "" : ""; font.family: Theme.fontFamily; font.pixelSize: 13; font.weight: Font.DemiBold; color: Theme.textPrimary; elide: Text.ElideRight }
                Text { width: Math.min(implicitWidth, 218); text: Nav.dropSpot ? Nav.dropSpot.label : qsTr("Drop on a playlist, the queue or the player"); font.family: Theme.fontFamily; font.pixelSize: 11; color: Nav.dropSpot ? Theme.accent : Theme.textSecondary; elide: Text.ElideRight }
            }
        }
        // Name of an icon in the narrow sidebar
        Rectangle {
            visible: Nav.tip.length > 0
            z: 64
            x: Nav.tipAt.x; y: Nav.tipAt.y - height / 2
            width: tipText.implicitWidth + 20; height: 28
            radius: 8
            color: Theme.popupBg
            border.width: 1; border.color: Theme.hairlineStrong
            Text { id: tipText; anchors.centerIn: parent; text: Nav.tip; font.family: Theme.fontFamily; font.pixelSize: 12; font.weight: Font.Medium; color: Theme.textPrimary }
        }
        // Music files dropped anywhere on the window
        DropArea {
            id: drop
            anchors.fill: parent
            z: 48
            enabled: !win.locked
            onEntered: function(d) { d.accepted = d.hasUrls && d.urls.some(function(u) { return u.toString().indexOf("file://") === 0 }) }
            onDropped: function(d) { win.addMusic(d.urls) }
            Rectangle {
                anchors { fill: parent; margins: 14 }
                visible: drop.containsDrag
                radius: 16
                color: Theme.alpha(Theme.bgCanvas, 0.88)
                border.width: 2; border.color: Theme.accent
                Text { anchors.centerIn: parent; text: qsTr("Drop to add to Canto"); font.family: Theme.fontDisplay; font.pixelSize: 22; font.weight: Font.Bold; color: Theme.textPrimary }
            }
        }
        PromptDialog {
            anchors.fill: parent
            z: 52
            open: win.drmOpen
            icon: "music"
            title: qsTr("One thing is missing")
            readonly property bool windows: Qt.platform.os === "windows"
            body: windows ? qsTr("Full songs need WebView2, a part of Windows that is missing on this computer. Install it from Microsoft, then start Canto again. Until then you hear previews.")
                : qsTr("Apple protects full songs with Widevine, which Canto takes from an installed browser. Install Google Chrome, or play any protected video in Firefox once, then start Canto again. Until then you hear previews.")
            primaryText: windows ? qsTr("Get WebView2") : qsTr("Get Chrome")
            secondaryText: qsTr("Later")
            onAccepted: { win.drmOpen = false; Qt.openUrlExternally(windows ? "https://developer.microsoft.com/microsoft-edge/webview2/consumer/" : "https://www.google.com/chrome/") }
            onSecondary: win.drmOpen = false
        }
        PromptDialog {
            anchors.fill: parent
            z: 52
            open: win.welcomeOpen
            title: qsTr("Welcome to Canto")
            body: qsTr("Sign in with your Apple Account for your library, playlists and recommendations. You enter your password on Apple's own page.")
            primaryText: qsTr("Sign in with Apple")
            secondaryText: qsTr("Not Now")
            onAccepted: { win.signInStarted = true; signInWindow.show() }
            onSecondary: backend.finishOnboarding()
        }
        PromptDialog {
            anchors.fill: parent
            z: 52
            open: win.explicitOpen
            icon: "info"
            title: qsTr("This song is explicit")
            body: qsTr("Explicit music is turned off in your Apple Account, so only a short preview plays. You only need to turn it on once:")
            guide: Component { ExplicitGuide { playing: win.explicitOpen; reducedMotion: backend.reducedMotion } }
            primaryText: settingsOpened ? qsTr("Done, Play Again") : qsTr("Open Apple Settings")
            secondaryText: settingsOpened ? qsTr("Open the Settings Page Again") : qsTr("Not Now")
            property bool settingsOpened: false
            onOpenChanged: if (!open) settingsOpened = false
            onAccepted: {
                if (!settingsOpened) { settingsOpened = true; Qt.openUrlExternally("https://music.apple.com/account/settings"); return }
                win.explicitOpen = false
                win.explicitShown = false
                backend.explicitBlocked = false
                backend.playTrackListJson(JSON.stringify([win.currentTrack].concat(win.queueTracks)), 0, false)
            }
            onSecondary: if (settingsOpened) Qt.openUrlExternally("https://music.apple.com/account/settings"); else win.explicitOpen = false
        }

        SettingsDialog {
            id: settingsDialog
            anchors.fill: parent; z: 50
            open: win.settingsOpen
            backend: backend
            settings: win.appSettings
            profile: Theme.safeParseJson(backend.profileJson, ({}))
            eq: win.eqState
            update: Theme.safeParseJson(backend.updateJson, ({ status: "idle" }))
            folders: Theme.safeParseJson(backend.scanFoldersJson, [])
            onCloseRequested: win.settingsOpen = false
            actions: win.shortcuts
            onSignOutRequested: { win.settingsOpen = false; win.signOutAsked = true }
            onOfflineFolderRequested: offlineDialog.open()
            onFilesRequested: filesDialog.open()
            onImportRequested: win.importOpen = true
            onSignInRequested: signInWindow.show()
            onFolderRequested: folderDialog.open()
        }

        GetInfoDialog {
            anchors.fill: parent; z: 50
            open: win.getInfoOpen
            track: win.getInfoTrack
            onCloseRequested: win.getInfoOpen = false
            credits: Theme.safeParseJson(backend.creditsJson, ({}))
            onCreditsRequested: function(id) { backend.loadCredits(id) }
            onSaveMetadata: function(patch) { backend.updateTrackMetadata(JSON.stringify(patch)) }
        }

        SmartPlaylistDialog {
            anchors.fill: parent; z: 50
            open: win.smartDialogOpen
            onCloseRequested: win.smartDialogOpen = false
            onSaveSmartPlaylist: function(sp) { backend.saveSmartPlaylist(JSON.stringify(sp)) }
        }

        ImportDialog {
            anchors.fill: parent; z: 51
            open: win.importOpen
            signedIn: backend.appleSignedIn
            storefront: backend.appleStorefront || "tr"
            onCloseRequested: win.importOpen = false
            onSignInRequested: signInWindow.show()
            onOpened: win.librarySeen = 0
        }

        // Changes made on the phone or on Apple's site show up when coming back to Canto
        Connections {
            target: Qt.application
            function onStateChanged() {
                if (Qt.application.state !== Qt.ApplicationActive || Date.now() - win.librarySeen < 60000) return
                win.librarySeen = Date.now()
                backend.refreshAppleLibrary()
            }
        }

        // Right-click / ••• context menu
        ContextMenu {
            anchors.fill: parent
            z: 60
            backdropSource: Theme.backdrop
            tint: Theme.surfaceTint
            open: win.ctxOpen
            menuX: win.ctxX
            menuY: win.ctxY
            headerTitle: win.ctxTitle
            headerSubtitle: win.ctxSubtitle
            menuItems: win.ctxItems
            onActionTriggered: function(act) { win.handleContextAction(act) }
            onCloseRequested: win.ctxOpen = false
        }

        // Transient status toast (bottom-center)
        Rectangle {
            id: statusToast
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottomMargin: 18 + Theme.bottomInset
            z: 70
            height: 30
            width: Math.min(toastTxt.implicitWidth + 24, shellRoot.width - 40)
            radius: 15
            color: "transparent"
            opacity: 0.0
            visible: opacity > 0.01
            Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

            DialogSurface {}
            Text {
                id: toastTxt
                anchors.centerIn: parent
                width: Math.min(implicitWidth, shellRoot.width - 64)
                elide: Text.ElideRight
                text: Messages.text(backend.statusMessage)
                font.family: Theme.fontFamily
                font.pixelSize: 12
                font.weight: Font.Medium
                color: Theme.textPrimary
            }

            Timer {
                id: toastHideTimer
                interval: 2600
                onTriggered: {
                    statusToast.opacity = 0.0
                    toastReset.restart()
                }
            }

            Timer {
                id: toastReset
                interval: 200
                onTriggered: backend.statusMessage = ""
            }

            Connections {
                target: backend
                function onStatusMessageChanged() {
                    if (backend.statusMessage) {
                        statusToast.opacity = 1.0
                        toastHideTimer.restart()
                    }
                }
            }
        }

        // Back and forward buttons of the mouse; every other button goes through to the page
        MouseArea {
            anchors.fill: parent
            z: 80
            acceptedButtons: Qt.BackButton | Qt.ForwardButton
            onPressed: function(ev) {
                if (win.ctxOpen) win.ctxOpen = false
                else if (win.locked) return
                else if (win.playerOpen) { if (ev.button === Qt.BackButton) win.playerOpen = false }
                else if (ev.button === Qt.BackButton) win.goBack()
                else win.goForward()
            }
        }

        // Subtle outer 1px frameless window border + native Wayland/X11/Windows edge resize handles
        Rectangle {
            anchors.fill: parent
            color: "transparent"
            radius: win.windowCornerRadius
            border.width: 1
            border.color: Theme.hairline
            z: 90
        }

        MouseArea { anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom; width: 5; z: 95; cursorShape: Qt.SizeHorCursor; onPressed: win.startSystemResize(Qt.LeftEdge) }
        MouseArea { anchors.right: parent.right; anchors.top: parent.top; anchors.bottom: parent.bottom; width: 5; z: 95; cursorShape: Qt.SizeHorCursor; onPressed: win.startSystemResize(Qt.RightEdge) }
        MouseArea { anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right; height: 5; z: 95; cursorShape: Qt.SizeVerCursor; onPressed: win.startSystemResize(Qt.TopEdge) }
        MouseArea { anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right; height: 5; z: 95; cursorShape: Qt.SizeVerCursor; onPressed: win.startSystemResize(Qt.BottomEdge) }
        MouseArea { anchors.right: parent.right; anchors.bottom: parent.bottom; width: 12; height: 12; z: 96; cursorShape: Qt.SizeFDiagCursor; onPressed: win.startSystemResize(Qt.RightEdge | Qt.BottomEdge) }
        MouseArea { anchors.left: parent.left; anchors.bottom: parent.bottom; width: 12; height: 12; z: 96; cursorShape: Qt.SizeBDiagCursor; onPressed: win.startSystemResize(Qt.LeftEdge | Qt.BottomEdge) }
    }

    SignInWindow {
        id: signInWindow
        devToken: backend.appleDevToken
        page: backend.appleAuthorizeUrl
        onVisibleChanged: if (visible) backend.prepareAppleSignIn()
        onAuthorized: function(token) { backend.completeAppleSignIn(backend.appleDevToken, token, "") }
    }

    MiniPlayerWindow {
        id: miniPlayerWin
        currentTrack: win.currentTrack
        isPlaying: backend.isPlaying
        positionMs: backend.positionMs
        durationMs: backend.durationMs
        shuffleEnabled: backend.shuffleEnabled
        repeatMode: backend.repeatMode
        record: win.appSettings.playerStyle === "vinyl"
        reducedMotion: backend.reducedMotion
        onTogglePlayPause: backend.togglePlayPause()
        onPreviousTrack: backend.previousTrack()
        onNextTrack: backend.nextTrack()
        onSeekTo: function(ms) { backend.seekTo(Math.round(ms)) }
        onToggleFavorite: win.star(win.currentTrack)
        onToggleShuffle: backend.toggleShuffle()
        onCycleRepeat: backend.cycleRepeat()
        onOpenFullPlayer: { miniPlayerWin.visible = false; win.playerOpen = true; win.raise(); win.requestActivate() }
    }
}
