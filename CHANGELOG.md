# Changelog

Each version's release on GitHub lists every change in it, build by build.
This file keeps the summary.

## 1.2

A clipboard history.

- **⇧⌘V** opens everything you copied (text, images, files) on the screen
  you're working on. Type to search; ↩ pastes into the app you were in,
  ⇧↩ as plain text, ⌘1–⌘9 paste the first nine, ⌘⌫ deletes.
- **Click an image** to see it: the panel widens with the image beside the
  list, and narrows again when you click text.
- **Settings → Clipboard:** the shortcut, "Update history after action",
  "Prefer pasting as plain text", how long to keep items (1 to 12 months,
  3 by default) and Clear History. Passwords that apps mark as private are
  never kept.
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
