#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

usage() {
  cat <<USAGE
Usage: scripts/make-dmg.sh [--allow-dirty]
  Builds MacTools and packs it into build/MacTools-<version>.dmg to share.
  --allow-dirty  build even with uncommitted changes
USAGE
}

allow_dirty=false
for arg in "$@"; do
  case "$arg" in
    --allow-dirty) allow_dirty=true ;;
    -h|--help) usage; exit 0 ;;
    *) usage >&2; exit 2 ;;
  esac
done

if ! $allow_dirty && [ -n "$(git status --porcelain)" ]; then
  echo "Commit first: the DMG is built from a clean tree (or pass --allow-dirty)" >&2
  exit 1
fi

if [ -e /Volumes/MacTools ]; then
  # Usually the last download, still open: eject it so the new one can mount
  # as /Volumes/MacTools to be laid out.
  hdiutil detach /Volumes/MacTools -force >/dev/null || {
    echo "Can't eject the mounted MacTools disk image; eject it and try again" >&2
    exit 1
  }
fi

./build.sh

version=$(tr -d '[:space:]' < MACTOOLS_VERSION)
output="build/MacTools-$version.dmg"
stage="build/dmg-stage"
scratch="build/dmg-rw.dmg"
mount_point=""

cleanup() {
  if [ -n "$mount_point" ] && [ -d "$mount_point" ]; then
    hdiutil detach "$mount_point" -force >/dev/null 2>&1 || true
  fi
  rm -rf "$stage" "$scratch"
}
trap cleanup EXIT

rm -rf "$stage" "$scratch" "$output"
mkdir -p "$stage/.background"
ditto build/MacTools.app "$stage/MacTools.app"
ln -s /Applications "$stage/Applications"
swift scripts/make-dmg-background.swift build/dmg-background
tiffutil -cathidpicheck build/dmg-background/background.png build/dmg-background/background@2x.png -out "$stage/.background/background.tiff" >/dev/null

hdiutil create -volname MacTools -fs APFS -format UDRW -srcfolder "$stage" -ov "$scratch" >/dev/null
mount_point=$(hdiutil attach -readwrite -noverify -noautoopen "$scratch" | awk -F'\t' '/\/Volumes\//{print $NF}' | tail -1)
volume_name=$(basename "$mount_point")

if osascript <<OSA
tell application "Finder"
  tell disk "$volume_name"
    open
    set current view of container window to icon view
    set toolbar visible of container window to false
    set statusbar visible of container window to false
    set bounds of container window to {200, 120, 760, 500}
    set opts to the icon view options of container window
    set arrangement of opts to not arranged
    set icon size of opts to 112
    set text size of opts to 13
    set background picture of opts to file ".background:background.tiff"
    set position of item "MacTools.app" of container window to {150, 190}
    set position of item "Applications" of container window to {410, 190}
    update without registering applications
    delay 1
    close
  end tell
end tell
OSA
then
  echo "Finder layout: done"
else
  echo "Finder layout skipped: Finder didn't accept the layout script; the DMG still works with the default layout" >&2
fi

sync
hdiutil detach "$mount_point" >/dev/null
mount_point=""
hdiutil convert "$scratch" -format UDZO -imagekey zlib-level=9 -o "$output" >/dev/null

echo "MacTools $version DMG: $PWD/$output ($(du -h "$output" | cut -f1 | tr -d ' '))"
echo "Unsigned image, signed app inside: recipients open MacTools once via System Settings → Privacy & Security → Open Anyway."
