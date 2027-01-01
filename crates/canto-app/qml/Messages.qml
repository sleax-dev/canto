pragma Singleton
import QtQuick

// Messages come from the backend in English, some as {text, values}. Listing them here is what
// puts them into the translation files.
QtObject {
    function text(raw) {
        if (!raw) return ""
        var m = raw[0] === "{" ? Theme.safeParseJson(raw, null) : null
        var out = qsTranslate("Backend", m ? m.text : raw)
        for (var i = 0; m && i < m.values.length; i++) out = out.arg(m.values[i])
        return out
    }

    readonly property var known: [
        QT_TRANSLATE_NOOP("Backend", "%1 local songs scanned"),
        QT_TRANSLATE_NOOP("Backend", "%1 songs added"),
        QT_TRANSLATE_NOOP("Backend", "Added to favorites"),
        QT_TRANSLATE_NOOP("Backend", "Added to the end of the queue"),
        QT_TRANSLATE_NOOP("Backend", "Added to the playlist"),
        QT_TRANSLATE_NOOP("Backend", "Added to your library"),
        QT_TRANSLATE_NOOP("Backend", "Adding to your Apple Music library…"),
        QT_TRANSLATE_NOOP("Backend", "Apple Music Radio"),
        QT_TRANSLATE_NOOP("Backend", "Apple Music did not save the favorite, so it was undone"),
        QT_TRANSLATE_NOOP("Backend", "Apple Music is choosing similar songs…"),
        QT_TRANSLATE_NOOP("Backend", "Apple Music is not reachable. Check your connection"),
        QT_TRANSLATE_NOOP("Backend", "Apple Music library synced (%1 songs)"),
        QT_TRANSLATE_NOOP("Backend", "Apple Music search is not reachable"),
        QT_TRANSLATE_NOOP("Backend", "Apple is not playing this song right now"),
        QT_TRANSLATE_NOOP("Backend", "Apple's stream did not answer: playing the preview"),
        QT_TRANSLATE_NOOP("Backend", "Artist page not found"),
        QT_TRANSLATE_NOOP("Backend", "Autoplay is off"),
        QT_TRANSLATE_NOOP("Backend", "Autoplay is on"),
        QT_TRANSLATE_NOOP("Backend", "Canto %1 is installed. It starts the next time you open Canto"),
        QT_TRANSLATE_NOOP("Backend", "Could not be added to the playlist, try again"),
        QT_TRANSLATE_NOOP("Backend", "Could not be added, try again"),
        QT_TRANSLATE_NOOP("Backend", "Explicit music is off in your Apple Account: playing the preview"),
        QT_TRANSLATE_NOOP("Backend", "Folder not found"),
        QT_TRANSLATE_NOOP("Backend", "Listening along: %1"),
        QT_TRANSLATE_NOOP("Backend", "Local files cannot be added to an Apple Music playlist"),
        QT_TRANSLATE_NOOP("Backend", "No Apple Music subscription found: playing the preview"),
        QT_TRANSLATE_NOOP("Backend", "No songs to play were found"),
        QT_TRANSLATE_NOOP("Backend", "Pinned: %1"),
        QT_TRANSLATE_NOOP("Backend", "Playing %1…"),
        QT_TRANSLATE_NOOP("Backend", "Playing a 30 second preview. Sign in with your Apple Account for the full song"),
        QT_TRANSLATE_NOOP("Backend", "Playlist deleted"),
        QT_TRANSLATE_NOOP("Backend", "Plays next"),
        QT_TRANSLATE_NOOP("Backend", "Preview"),
        QT_TRANSLATE_NOOP("Backend", "Preview · Apple Music"),
        QT_TRANSLATE_NOOP("Backend", "Removed from favorites"),
        QT_TRANSLATE_NOOP("Backend", "Scanning %1…"),
        QT_TRANSLATE_NOOP("Backend", "Sign in with your Apple Account first"),
        QT_TRANSLATE_NOOP("Backend", "Sign in with your Apple Account for live radio"),
        QT_TRANSLATE_NOOP("Backend", "Sign in with your Apple Account to add to your library"),
        QT_TRANSLATE_NOOP("Backend", "Sign in with your Apple Account to play this song"),
        QT_TRANSLATE_NOOP("Backend", "Signed out of your Apple Account"),
        QT_TRANSLATE_NOOP("Backend", "Smart playlist deleted"),
        QT_TRANSLATE_NOOP("Backend", "Smart playlist saved: %1"),
        QT_TRANSLATE_NOOP("Backend", "Song info and file tags updated"),
        QT_TRANSLATE_NOOP("Backend", "Song info updated"),
        QT_TRANSLATE_NOOP("Backend", "Song info updated, but the file could not be changed"),
        QT_TRANSLATE_NOOP("Backend", "Syncing your Apple Music library…"),
        QT_TRANSLATE_NOOP("Backend", "The album could not be loaded"),
        QT_TRANSLATE_NOOP("Backend", "The artist could not be loaded"),
        QT_TRANSLATE_NOOP("Backend", "The audio file could not be played"),
        QT_TRANSLATE_NOOP("Backend", "The playlist could not be created in Apple Music, try again"),
        QT_TRANSLATE_NOOP("Backend", "The playlist could not be deleted, try again"),
        QT_TRANSLATE_NOOP("Backend", "The playlist could not be loaded"),
        QT_TRANSLATE_NOOP("Backend", "The preview could not be loaded"),
        QT_TRANSLATE_NOOP("Backend", "The song could not be opened"),
        QT_TRANSLATE_NOOP("Backend", "The song in this link could not be opened"),
        QT_TRANSLATE_NOOP("Backend", "The update could not be installed"),
        QT_TRANSLATE_NOOP("Backend", "This Apple Music link is not supported"),
        QT_TRANSLATE_NOOP("Backend", "This setting could not be changed"),
        QT_TRANSLATE_NOOP("Backend", "This song cannot be played right now, skipping to the next"),
        QT_TRANSLATE_NOOP("Backend", "This station cannot be played right now"),
        QT_TRANSLATE_NOOP("Backend", "Unpinned: %1"),
        QT_TRANSLATE_NOOP("Backend", "Updates could not be checked"),
        QT_TRANSLATE_NOOP("Backend", "Your Apple session has expired. Sign out and in again. Playing the preview"),
        QT_TRANSLATE_NOOP("Backend", "Your library could not be read completely. Try again in a moment"),
        QT_TRANSLATE_NOOP("Backend", "“%1” created in Apple Music")
    ]
}
