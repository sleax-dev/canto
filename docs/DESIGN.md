# Design

Canto should feel familiar to people who know Apple Music and native on a Linux or Windows desktop, where it looks exactly the same. Flat, calm, fast. No glass effects.

## Color

- All colors come from `Theme.qml`. Fills such as `bgSurface1` are translucent layers, so they take the color of what they lie on.
- An open album, playlist or artist colors the whole window (`Theme.page`). Text on it is only ever white or black.
- Main buttons are white on dark and black on light. The highlight color (`Theme.accent`, blue unless the user chose another) marks where you are; red is for destructive actions.
- Dialogs, menus and messages lie on `DialogSurface` or `BlurPanel` and take the color of what is behind them.

## Layout

- The window is at least 920 × 620. Nothing may overlap or leave it there.
- `Theme.tileWidth()` sizes every shelf, so a whole number of tiles fits the page.
- Settings live in one window with sections. They apply at once.
- Menus open at the lower right of the pointer, and to the other side where there is no room.

## Motion

- 110 to 140 ms for hover and press, 220 to 260 ms for panels and pages, always easing out and always interruptible.
- Icons answer a click: arrows move their way, wheels turn, the rest hop.
- "Reduce motion" turns all of this off. Check `Theme.reducedMotion` in anything new that moves.

## Loading

- `PageSkeleton` shows the places and sizes of the page that follows. No spinners.
- Only what is on screen is built: use `GridView`, `ListView` or blocks, never a `Repeater` over a library.
- Show artwork through `RoundedImage`; it asks for the size that is displayed.

## Shared pieces

Use these instead of a local version: `SmoothScroll` for every scrolling area, `TrackLine` and `LinkText` for names that lead somewhere, `IconButton`, `PillButton`, `Toggle`, `Segments`, `Picker`, `FilterField`, `ShelfRow`, `PromptDialog`, `SongArea` for rows that play and can be dragged, `DropSpot` for where they land.

## Words

Short, plain and friendly. Say what happened and what to do next. Every text goes through `qsTr()`.
