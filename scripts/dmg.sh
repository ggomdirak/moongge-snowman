#!/bin/bash
# Pack build/MoonggeSnowman.app into a drag-to-install disk image.
#   scripts/dmg.sh                       use the app already in build/ (same as --no-build)
#   scripts/dmg.sh --build [build.sh options]   run scripts/build.sh with those options first
# Output: dist/MoonggeSnowman-v<VERSION>[-nofriends|-dev].dmg and .sha256
# (suffix from build/build-kind.txt, like package.sh).
# Inside: the app, "응용 프로그램" (a link to /Applications), volume name
# "퇴근 눈사람", the app icon as the volume icon. No background picture:
# that needs a Finder-made .DS_Store.
set -euo pipefail
cd "$(dirname "$0")/.."
VERSION="$(cat VERSION)"
NAME=MoonggeSnowman
APP="build/$NAME.app"
VOLNAME="퇴근 눈사람"

case "${1:-}" in
  ""|--no-build) [ $# -gt 0 ] && shift; [ $# -eq 0 ] || { echo "--no-build 뒤에는 옵션을 쓰지 않아요: $*" >&2; exit 2; } ;;
  --build) shift; scripts/build.sh "$@" ;;
  *) echo "모르는 옵션: $1 (--no-build 또는 --build <build.sh 옵션>)" >&2; exit 2 ;;
esac
[ -d "$APP" ] || { echo "$APP 이 없어요. scripts/build.sh 를 먼저 하거나 --build 를 붙여 주세요." >&2; exit 1; }
[ -f build/build-kind.txt ] || { echo "build/build-kind.txt 가 없어요. scripts/build.sh 로 다시 빌드해 주세요." >&2; exit 1; }
DEV="$(sed -n 's/^dev=//p' build/build-kind.txt)"
SERVER="$(sed -n 's/^server=//p' build/build-kind.txt)"
if [ "$DEV" = 1 ]; then SUFFIX="-dev"
elif [ -z "$SERVER" ]; then SUFFIX="-nofriends"
else SUFFIX=""
fi
APPVER="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$APP/Contents/Info.plist")"
[ "$APPVER" = "$VERSION" ] || { echo "앱 버전($APPVER)과 VERSION($VERSION)이 달라요. 다시 빌드해 주세요." >&2; exit 1; }

WORK=.build/dmg
STAGE="$WORK/stage"
MNT="$WORK/mnt"
RW="$WORK/rw.dmg"
DMG="dist/$NAME-v$VERSION$SUFFIX.dmg"
# hdiutil's own scratch files stay inside this folder too
export TMPDIR="$(pwd)/$WORK/tmp/"
detach() { [ -d "$MNT" ] && mount | grep -q " on $(pwd)/$MNT " && hdiutil detach -quiet "$MNT" || true; }
trap detach EXIT
detach
rm -rf "$WORK"
mkdir -p "$STAGE" "$MNT" "$TMPDIR" dist

ditto --norsrc --noextattr --noacl "$APP" "$STAGE/$NAME.app"
ln -s /Applications "$STAGE/응용 프로그램"
if [ -f "$APP/Contents/Resources/AppIcon.icns" ]; then
  cp "$APP/Contents/Resources/AppIcon.icns" "$STAGE/.VolumeIcon.icns"
fi

# 1) writable HFS+ image (opens on macOS 13 and older), 2) mark the custom
# volume icon, 3) compress to read-only UDZO.
hdiutil create -quiet -fs HFS+ -volname "$VOLNAME" -srcfolder "$STAGE" -format UDRW -ov "$RW"
hdiutil attach -quiet -nobrowse -noautoopen -readwrite -mountpoint "$MNT" "$RW"
if [ -f "$MNT/.VolumeIcon.icns" ]; then
  # Finder flag kHasCustomIcon (0x0400) on the volume root, without SetFile.
  xattr -wx com.apple.FinderInfo "0000000000000000040000000000000000000000000000000000000000000000" "$MNT" \
    || echo "볼륨 아이콘 표시 생략" >&2
fi
rm -rf "$MNT/.fseventsd" "$MNT/.Trashes"
hdiutil detach -quiet "$MNT"
rm -f "$DMG" "$DMG.sha256"
hdiutil convert -quiet "$RW" -format UDZO -imagekey zlib-level=9 -o "$DMG"
rm -f "$RW"
hdiutil verify -quiet "$DMG"
( cd dist && shasum -a 256 "$(basename "$DMG")" > "$(basename "$DMG").sha256" )

# Look inside once, read-only.
hdiutil attach -quiet -nobrowse -noautoopen -readonly -mountpoint "$MNT" "$DMG"
echo "== $DMG 안"
ls -la "$MNT"
[ -x "$MNT/$NAME.app/Contents/MacOS/$NAME" ] || { echo "앱이 안 들어갔어요" >&2; exit 1; }
[ "$(readlink "$MNT/응용 프로그램")" = /Applications ] || { echo "응용 프로그램 바로가기가 이상해요" >&2; exit 1; }
codesign --verify --deep "$MNT/$NAME.app" && echo "서명: ad-hoc 확인"
echo "볼륨 이름: $(diskutil info "$MNT" 2>/dev/null | sed -n 's/^ *Volume Name: *//p')"
xattr -px com.apple.FinderInfo "$MNT" 2>/dev/null | tr -d ' \n' | grep -q '^0000000000000000040' && echo "볼륨 아이콘: 켜짐" || echo "볼륨 아이콘: 꺼짐"
hdiutil detach -quiet "$MNT"
rm -rf "$WORK"
ls -l "$DMG"
cat "$DMG.sha256"
[ "$DEV" = 1 ] && echo "개발용이에요. 출시하지 마세요(http://127.0.0.1 예외가 들어 있어요)."
exit 0
