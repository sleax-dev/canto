# Changelog

## Unreleased

**Better**

- Made for upright screens too: the full player is one column there. Lyrics or the queue take the middle, the cover moves above them and the controls stay below, all larger and in line
- The volume follows the ear: the beginning of the line is a whisper, its middle sounds half as loud. Your loudness stays what it was; the line only stands elsewhere
- In the look without edges the next song's cover fades in over the one before
- Search keeps the last results on the page until the new ones are there, instead of flashing a placeholder
- Black and white covers no longer leave the full player and the mini player grey: the backdrop takes your highlight color, like a toned photograph
- The level is shown in numbers while it changes, the speaker shows how loud it is, and in narrow windows the line comes out under the pointer
- Volume by keys (Ctrl+Up, Ctrl+Down, M for silence), by wheel or touchpad over the speaker, and from the media controls of the Linux desktop
- The lyrics and queue panel makes room for itself in narrow windows instead of covering the page and the player
- Without a frame around the cover, the corner buttons no longer touch the shuffle button

**Fixed**

- Switching the sound back on returns to your level instead of a loud 85 %
- A speaker that looked silent could still play very quietly
- Switching to the look without edges no longer leaves the cover's place empty while its large picture loads
- Covers no longer turn into plain color for a moment while their size changes, on the wall of albums and elsewhere
- On Linux with AMD and Intel graphics the full player had a flat backdrop, no melting cover and no soft shadows

## 0.2.1

**Better**

- Memory that is no longer needed goes back to the system (Linux), so Canto stays small when it is open for hours

## 0.2.0

**New**

- Canto for Windows 10 and 11, with the same design and features: a setup program in English and Turkish, updates from inside the app, media keys and the system's media controls

**Better**

- Skipping is instant: the next song, the one after and the previous one start in under a tenth of a second instead of half a second
- So is jumping forwards and back in a song, which took 0.3 seconds
- Lyrics of the next song are there when it begins; while others load, their place is shown
- About half the memory after some browsing, a third of the graphics memory, and nothing is drawn while music is paused
- Pages load faster, over one lasting and compressed connection
- Artists without a photo show their cover across the whole width, without a frame around it
- A player that has been open for hours renews itself while paused. If it ever crashes, it comes back and goes on at the same second
- Covers and music in folders with `#`, `%` or `?` in their name are found

## 0.1.1

**New**

- Sleep timer: after some minutes, or at the end of the song
- Credits of a song: who sang, wrote and produced it
- Search starts with Apple's own mix of artists, songs and albums
- "See all" for search results and for the rows of artists and albums
- Edit playlists: name, order and songs; remove a song with a right click
- Delete songs and albums from your library
- Playlist folders
- Reorder Up Next by dragging
- Offline music: added or dropped files are copied into one folder and play without internet
- Smooth transitions between songs
- Up Next in parts: playing now, added by you, the album or list, Autoplay, with the time that is left
- The full player can show the cover, the cover melting into the window, or a turning record; the mini player joins in with the record
- Listening summary: minutes, songs, artists and albums of a month, a year or all time, counted on your computer only
- About This Song: a panel with the cover, credits and what comes next
- Start a radio from a song or an artist
- Drag a song onto a playlist, the queue or the player
- Search and sort inside playlists, albums and your songs; click a column to sort
- Home greets you with what you played last, and search remembers what you looked for
- The newest release on artist pages; covers in full size, to look at or to save
- Albums as a wall of covers without gaps, in any size, also sorted by color
- A narrow sidebar, and a window that takes the color of the playing song
- Choose the highlight color, the keyboard shortcuts, and whether the player is at the top or floats at the bottom

**Better**

- Switches, choices and equalizer faders look like those of macOS, in your highlight color
- Songs start about twice as fast, the next one in half a second, and songs that end by themselves join without a gap
- About half the processor time while music plays, and none when it is paused
- A song goes on at the second where it was left, without jumping to the start first
- The light on the lyrics waits for the sound, also after a click on a line
- Skipping very fast can no longer leave another song playing than the one shown
- Signing in no longer hangs after the e-mail address: Apple's page waited for passkeys, which an app window does not have
- Discord says "Listening to Canto"
- The writers under the lyrics glide with the last lines instead of jumping beneath them, and lyrics opened in the middle of a song start at the right line
- Title and artist can only be edited for your own files, no longer for Apple's songs
- The desktop's media controls list Canto once
- The sign-in window shows Apple's page unchanged, with its real address
- The equalizer now works for Apple Music songs too, not only for local files
- Signing out asks first, stops the music and returns to a clean start page
- Without an account Canto is for browsing, previews and your own files; the rest asks you to sign in
- The title and close button of the settings no longer cover what scrolls below them

## 0.1.0

The first public beta of Canto.

- Your Apple Music library, playlists and favorites, in sync in both directions
- Home, New, Radio and search with Apple's own pages
- Lyrics word by word, with duets and backing vocals
- Albums, playlists and artists color the whole window
- Local FLAC, ALAC, WAV, MP3, AAC, Ogg and Opus files with a 10 band equalizer
- Discord status with “Listen Along”, ListenBrainz and Last.fm
- Full player, mini player, smart playlists and keyboard shortcuts
- English and Turkish
- Updates itself
