# Changelog

Each version's release on GitHub lists every change in it, build by build.
This file keeps the summary.

## 1.3

Window snapping, as on Windows.

- **⌥⌘← and ⌥⌘→** fill the left or right half of the screen with the
  window in front. The other arrow puts it back as it was; the same arrow
  again moves it to the next screen.
- **The other half suggests a window:** a compact panel in the middle of
  that half shows the other windows on the screen as pictures; click one,
  or pick it with the arrows and ↩, and it fills the half. **Esc**
  cancels: the snapped window glides back to its old size and place.
- **⌘Tab goes by the windows you used last**, as on macOS and Windows: a
  quick ⌘Tab takes you to the window you were in before, and another brings
  you back, also across screens and Spaces.
- **⌘Tab to a full-screen app now goes there:** picking a window on
  another Space (a full-screen app's, say) moves you to that Space, where
  before the app became active but the screen stayed put.
- **Settings → Windows** (was Window Switcher) has the switch, the keys
  (⌥⌘, ⌃⌥ or ⌃⌘) and the suggestions. Off until you turn it on.
- **Mouse wheel scrolling uses Mac Mouse Fix's real default numbers**, read
  from its source (Smoothness High, Speed Medium): a notch goes 90 px, up
  from 60; quick notches up to twice that, timed as it does; and flicks in a
  row speed up further, as its fast scroll does.
- **A mouse's side buttons go back and forward** (Settings → Mouse →
  Buttons), in browsers, Finder and other apps, instead of whatever else
  had them (switching Spaces, say). Works too with mice whose buttons type
  ⌃← and ⌃→ (Trust Vyran). Off until you turn it on.
- **Reverse scrolling goes by the mouse you scroll with.** Before, the last
  one connected counted, so a keyboard's receiver on a monitor's hub could
  turn your mouse's scrolling around.
- **⌘C with nothing selected no longer empties the clipboard.** Some apps
  clear it then; MacTools puts your last copy back. Needs the clipboard
  history on.
- **Settings has a Dock icon** while it's open, as Mac Mouse Fix does, and
  ⌘Q there quits MacTools. Closing Settings takes the icon away again.
- **A new look for the icon:** the same three blades, now flat, on a
  graphite tile: one blue, one white and one pink.
- **Capture: holding ⌥ takes the blur away**, so the text you're about to
  copy is sharp, and the pointer becomes an I-beam. Drag it through the
  middle of the lines, as when selecting text: the area reaches half a line
  above and below, so the first and last lines come in whole.
- **Esc in the screenshot editor copies the image**, with your edits, and
  closes it. ⌘W or the × still closes it and drops the edits.
- **Saved screenshots have shorter names:** `20270101_134819.png`.
- **A fresher clipboard history:** a rounded search field beside the close
  button, Pinned and Recent sections, tinted icons, and the app and how
  long ago (5m, 3h, 2d) in each item's top right corner.
- **Clipboard history:** ⌘⌫ deletes the item under the mouse (or use
  the right-click menu, where Delete is red); ⌥⌫ deletes a word of the
  search. The ⌘1–⌘9 shortcuts are gone.
- **Fixed a crash** in the three-finger middle click when its trackpad
  watching restarts, as it does when the Mac wakes.
- **The Dock icon goes away** when Settings is closed with the red button.

## 1.2

A clipboard history, and text from anywhere on screen.

- **Hold ⌥ while dragging a capture** to copy the area's text instead of
  the picture; the notch says how many lines it copied.

- **⇧⌘V** opens everything you copied (text, images, files) on the screen
  you're working on. Type to search; ↩ pastes into the app you were in,
  ⇧↩ as plain text, ⌘1–⌘9 paste the first nine, ⌘⌫ deletes.
- **Click an item** to see all of it beside the list: the image, the whole
  text (code in a fixed-width font), the files, or a copied colour as a
  swatch.
- **Right-click** an item to paste, paste as plain text, copy, pin, open a
  link, show files in Finder or delete. Pinned items stay at the top.
  A double-click pastes as plain text.
- **Search finds text inside images**, read once per image in the
  background, and lights up what matched.
- **Drag** an item out into any app; the row under the mouse lights up.
- The panel follows Light or Dark Mode, its close button is at the top
  left, and long thin images are sharp.
- **Settings → Clipboard:** the shortcut, "Update history after action",
  "Prefer pasting as plain text", how long to keep items (1 to 12 months,
  3 by default), how many items and how much space, and Clear History.
  Passwords that apps mark as private are never kept.
- **Cut and paste files in Finder** (Settings → General): ⌘X, then ⌘V
  moves them.
- **Esc** closes the whole history, also while an image is open.
- **Settings** has macOS's own window buttons at the top of the sidebar, and
  follows Light or Dark Mode: light grey in Light Mode, the dark grey as
  before in Dark Mode. The screen recording guide does the same.
- **Close buttons** elsewhere (editor, clipboard, notch preview) are a small
  quiet grey dot instead of red.
- **Reduce Transparency** makes Settings and the clipboard history solid;
  **Reduce Motion** stops their resize animations.
- **⌃ + scroll:** spinning the wheel runs through the Spaces again instead
  of stopping 0.4 s at each one.

## 1.1

Mouse scrolling as Mac Mouse Fix does it, a new Settings window and a
smaller menu.

- **Smooth scrolling** for a mouse wheel, modelled on Mac Mouse Fix's
  default: a notch glides 60 px, up to twice that when you spin fast, and
  goes as far in every app. A speed slider (1–10) sets the distance. The
  trackpad is left as it is.
- **Reverse scrolling per mouse:** each mouse is remembered with its own
  switch. A keyboard that says it's a mouse too can be hidden.
- **Settings:** a sidebar of pages (General, Capture, Window Switcher, Mouse &
  Trackpad) in a dark panel, with an orange dot where a permission is missing.
- **Menu bar menu:** just Capture (with its shortcut), Settings and Quit.
- **⌘Tab:** every label sits centred under its icon, the first and last too;
  the glass follows macOS's Liquid Glass slider in Appearance.
- **Red close buttons** in the editor, Settings and the notch preview; the
  editor and Settings now drag from their top strip (and Settings' sidebar)
  every time, also when they aren't in front.

## 1.0

The first version of MacTools.

- **Screenshots:** ⇧⌘2 freezes the screen; drag an area and it's on the
  clipboard, with a preview in the notch to click for the editor.
- **Editor:** Pen, Arrow, Rectangle and Redact in one bright red at 2.5 pt,
  Select Text to copy text off the image; ⌘C copies, ⌘S saves a PNG to
  Downloads, ⌘Z undoes (no toolbar buttons for them).
- **Extras**, off until turned on: a ⌘Tab switcher for every window,
  three-finger middle click, and ⌃ + scroll to switch Spaces. A window in
  the ⌘Tab switcher can be clicked.
- Works with macOS 27.3's System & App Protection Override.
