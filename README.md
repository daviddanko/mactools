<img src=".github/icon.svg" width="128" alt="MacTools icon">

# MacTools

A small macOS menu-bar app: a screenshot tool, plus a few things macOS
doesn't do on its own. Needs macOS 26 or later.

## What it does

**Screenshots**

- **⇧⌘2 from any app** freezes the screen; drag an area and it's on the
  clipboard as a full-resolution PNG. Works over full-screen apps and video.
- **Hold ⌥ while you drag** and the area's text is copied instead of the
  picture: from anything on screen, read on this Mac. While ⌥ is held the
  screen loses its blur so you can read the text, the pointer becomes an
  I-beam and the border turns dashed. Drag through the middle of the
  lines, as when selecting text: the area reaches half a line above and
  below the pointer.
- **A preview grows out of the notch.** Ignore it and it goes away, hover to
  keep it, click it to mark the image up.
- **The editor** has a pen, arrows, rectangles and Redact, all in one bright
  red, and no other buttons: ⌘C copies the result, ⌘S saves it as a PNG in
  Downloads, ⌘Z undoes. Select Text (or hold ⌥) copies text straight off
  the image.
- **Private:** it works offline and saves no screenshot unless you press ⌘S.

**Clipboard history** (on by default; Settings → Clipboard)

- **⇧⌘V opens what you copied** (text, images, files) on the screen you're
  working on, in Light or Dark Mode as your Mac is. Type to search; ↩
  pastes into the app you were in, ⇧↩ pastes as plain text (or the other
  way round with "Prefer pasting as plain text"), a double-click pastes as
  plain text, ⌘⌫ deletes a word of the search, Esc closes. Delete an item
  from its right-click menu.
- **Click an item** and the panel widens to show all of it: the image, the
  whole text, the files (Space opens and closes it too). A copied colour
  like `#FF3366` shows as a swatch.
- **Right-click an item** to paste it, paste it as plain text, copy it, pin
  it, open a link, show files in Finder or delete it. Pinned items stay at
  the top and are never deleted by age or by Clear History.
- **Search finds text inside images:** each copied image is read once, in
  the background, on this Mac. Matches light up in the list.
- **Drag an item** out of the panel into any app.
- **Kept for 3 months** by default (1 to 12, set in Settings), on this Mac
  only, in ~/Library/Application Support/MacTools/Clipboard; Settings shows
  how many items there are and the space they take. Copies that a
  password manager marks as private aren't kept. "Update history after
  action" moves an item back to the top when you paste it.

**Extras** (each off until you turn it on in Settings → General, Windows
or Mouse & Trackpad)

- **Snap windows to halves**, as ⊞← and ⊞→ on Windows: ⌥⌘← or ⌥⌘→ fills
  that half of the screen; the other arrow, or dragging the window away
  with the mouse, puts it back at its old size; the same arrow again moves
  it to the next screen. The empty half then
  shows the other windows on that screen: click one (or pick it with the
  arrows and ↩) to fill it, or press Esc to cancel the snap: the window goes
  back to its old size and place. The keys can be ⌃⌥ or ⌃⌘
  instead, in Settings → Windows (⌥⌘ ← → also switches tabs in some apps;
  with snapping on, it snaps).

- **Cut and paste files in Finder:** ⌘X a file, then ⌘V in another folder
  moves it, as on Windows. ⌘X while renaming still cuts text.

- **⌘Tab shows every window**, not just every app: two VS Code windows are
  two icons. It looks like macOS's own switcher; the app's name shows under
  the selected icon, plus the window title when that app has several windows.
  Windows are in the order you last used them, as on macOS and Windows: a
  quick ⌘Tab jumps back to the previous window without showing the panel,
  and another quick ⌘Tab brings you back.
  The glass is as clear as the Liquid Glass slider in System Settings →
  Appearance makes it.
- **Three-finger middle click** on the trackpad.
- **⌃ + scroll switches Spaces**, one Space per notch.
- **Smooth scrolling** for a mouse wheel, with Mac Mouse Fix's default
  numbers (Smoothness High, Speed Medium, from its source): each notch glides
  90 px instead of jumping, up to twice that when you spin fast, and flicks
  in a row speed up further, as its fast scroll does. It goes as far in every
  app. A speed slider (1–10) sets the distance; 5 is Mac Mouse Fix's Medium. The trackpad is unchanged.
- **Reverse scrolling per mouse:** every mouse you connect is listed in
  Settings, each with its own switch; with two connected, the newer one
  decides. A
  keyboard that says it's a mouse too can be hidden from its ··· menu (and
  shown again from the ··· by the list's title). The trackpad keeps macOS's
  Natural Scrolling setting.

**Menu bar and Settings**

- **Settings shows a Dock icon** while it's open, and only then; ⌘Q there
  quits MacTools.
- **The menu bar icon's menu** is just Capture, Settings and Quit. The icon
  can be hidden in Settings → General; open MacTools again from Applications
  or Spotlight to bring Settings back.
- **Settings** has five pages in a sidebar: General (launch at login, the
  menu bar icon, cutting files in Finder, permissions), Capture (shortcut, frost, preview time),
  Clipboard (shortcut, pasting, how long to keep), Windows (the switcher and
  snapping), and Mouse & Trackpad (scrolling, speed, the mice,
  middle click). A page with a missing permission has an orange dot.

## Install

Download the DMG in Terminal, then drag MacTools to Applications:

```bash
curl -fL https://github.com/daviddanko/mactools/releases/latest/download/MacTools.dmg -o /tmp/MacTools.dmg && open /tmp/MacTools.dmg
```

Downloaded this way, MacTools opens straight away. Downloaded in a browser,
macOS blocks the first open because the app isn't notarised: choose **Done**,
then System Settings → Privacy & Security → **Open Anyway**.

To update, run the same line and replace the app.

## Permissions

- **Screen Recording**, for screenshots. On first launch MacTools opens a
  short guide with a button to the right settings page and one to relaunch.
- **For the extras and pasting from the clipboard history:** on macOS 27.3
  and later, allow MacTools in Privacy & Security → **System & App
  Protection Override**; before 27.3, in **Accessibility**. The extras start
  by themselves once allowed. Without it, the history still copies the item
  you pick, for you to paste with ⌘V. With every extra off, MacTools reads
  no input at all.

## Keys

| Key | Does |
|---|---|
| ⇧⌘2 | Capture (changeable in Settings) |
| ⇧⌘V | Clipboard history (changeable in Settings) |
| ↩ · ⇧↩ · ⌘⌫ | In the history: paste · paste the other way · delete a word of the search |
| ⌘Tab · ⇧⌘Tab | Next · previous window (extra) |
| ⌥⌘← · ⌥⌘→ | Snap the window to the left · right half (extra) |
| ⌘C · ⌘S · ⌘W | Copy and close · Save to Downloads and close · Discard |
| ⌥ (hold) | While capturing: copy the area's text · In the editor: select text |
| ⌘Z | Undo |

## Releases

Each version has one release on the [releases page](../../releases/latest).
Every push to the `mactools` branch builds MacTools on the owner's Mac (a
self-hosted GitHub runner) and replaces the release's current build, with
notes listing everything new in the version. The build number goes up only
when the workflow is run by hand with "New build". A new version starts a new
release at build 1.

## Build from source

Command Line Tools are enough, no Xcode:

```bash
xcode-select --install
scripts/make-cert.sh        # once: a local signing certificate
./build.sh --install --run  # builds, installs to ~/Applications and opens it
```

The certificate keeps the app's identity stable, so permissions stay allowed
across rebuilds. `scripts/make-dmg.sh` makes a shareable disk image.

## License

[MIT](LICENSE).
