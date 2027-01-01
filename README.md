<img src=".github/icon.svg" width="128" alt="MacTools icon">

# MacTools

A small macOS menu-bar app: a screenshot tool, plus a few things macOS
doesn't do on its own. Needs macOS 26 or later.

## What it does

**Screenshots**

- **⇧⌘2** freezes the screen; drag an area and it's on the clipboard as a PNG.
- **Hold ⌥ while dragging** to copy the area's text instead.
- **A preview grows out of the notch:** click it to mark the image up with a
  pen, arrows, rectangles and Redact.
- **Private:** works offline, saves nothing unless you press ⌘S.

**Clipboard history** (⇧⌘V)

- Text, images and files, searchable, including text inside images.
- Click an item to see all of it; right-click to paste as plain text, pin,
  open a link or delete (or ⌘⌫ on the item under the mouse); drag it
  into any app.
- Kept on this Mac for 3 months by default (1–12). Password-manager copies
  are skipped.

**Extras** (off until turned on in Settings)

- **Snap windows to halves** with ⌥⌘← / ⌥⌘→, then pick a window for the other half.
- **Cut and paste files in Finder** with ⌘X / ⌘V.
- **⌘Tab shows every window**, not just every app.
- **Three-finger middle click** on the trackpad.
- **⌃ + scroll switches Spaces.**
- **Smooth scrolling** for a mouse wheel.
- **Reverse scrolling per mouse**, leaving the trackpad alone.

## Install

```bash
curl -fL https://github.com/daviddanko/mactools/releases/latest/download/MacTools.dmg -o /tmp/MacTools.dmg && open /tmp/MacTools.dmg
```

Drag MacTools to Applications. Run the same line to update. (Downloaded in a
browser instead, macOS blocks the first open: System Settings → Privacy &
Security → **Open Anyway**.)

## Permissions

- **Screen Recording**, for screenshots. A guide opens on first launch.
- **System & App Protection Override** (macOS 27.3+) or **Accessibility**
  (earlier), for the extras and for pasting from the history.

## Keys

| Key | Does |
|---|---|
| ⇧⌘2 | Capture |
| ⇧⌘V | Clipboard history |
| ↩ · ⇧↩ | In the history: paste · paste the other way |
| ⌘Tab · ⇧⌘Tab | Next · previous window (extra) |
| ⌥⌘← · ⌥⌘→ | Snap to the left · right half (extra) |
| Esc · ⌘S · ⌘W | In the editor: copy (also ⌘C) · save to Downloads · discard |
| ⌥ (hold) | Capturing: copy text · Editor: select text |
| ⌘Z | Undo |

## Releases

Every push to the `mactools` branch rebuilds the current
[release](../../releases/latest) on a self-hosted runner.

## Build from source

Command Line Tools are enough, no Xcode:

```bash
xcode-select --install
scripts/make-cert.sh        # once: a local signing certificate
./build.sh --install --run  # builds, installs to ~/Applications and opens it
```

`scripts/make-dmg.sh` makes a shareable disk image.

## License

[MIT](LICENSE).
