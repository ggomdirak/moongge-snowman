#!/bin/bash
# Build MoonggeSnowman.app with only the Xcode Command Line Tools.
#   scripts/build.sh --server https://<friends server>   release build with friends
#   scripts/build.sh                                     release build, friends menu says "준비 중" (no network)
#   scripts/build.sh --dev [--server http://127.0.0.1:8787]   developer build (local server allowed, developer options)
#   scripts/build.sh --devtools ...                      any build plus the developer options (--play-check, --render-shot …)
#   ARCHS=arm64 scripts/build.sh ...                     one architecture only
# The same can be given as FRIENDS_SERVER=<url> and DEV=1. This script has no
# default server: what you pass is what goes in the app (install.sh and
# BuildConfig.swift carry the public server for people building it themselves).
# Output: build/MoonggeSnowman.app
set -euo pipefail
cd "$(dirname "$0")/.."

SERVER="${FRIENDS_SERVER:-}"
DEV="${DEV:-0}"
DEVTOOLS="${DEVTOOLS:-0}"
while [ $# -gt 0 ]; do
  case "$1" in
    --server) SERVER="${2:-}"; shift 2 ;;
    --dev) DEV=1; DEVTOOLS=1; shift ;;
    --devtools) DEVTOOLS=1; shift ;;
    *) echo "모르는 옵션: $1" >&2; exit 2 ;;
  esac
done
if [ "$DEV" = 1 ]; then
  SERVER="${SERVER:-http://127.0.0.1:8787}"
  case "$SERVER" in
    https://*|http://127.0.0.1:*|http://127.0.0.1|http://localhost:*|fake) ;;
    *) echo "개발 빌드의 서버는 https 주소나 http://127.0.0.1 만 돼요: $SERVER" >&2; exit 2 ;;
  esac
else
  case "$SERVER" in
    "") ;;
    https://?*) ;;
    *) echo "출시 빌드의 서버는 https:// 주소만 돼요: $SERVER" >&2; exit 2 ;;
  esac
fi
case "$SERVER" in *'"'*|*'\'*|*' '*) echo "서버 주소에 쓸 수 없는 글자가 있어요" >&2; exit 2 ;; esac
ROOT="$(pwd)"
NAME=MoonggeSnowman
VERSION="$(cat VERSION)"
BUNDLE_ID=io.github.ggomdirak.moonggesnowman
MIN_MACOS=13.0
ARCHS="${ARCHS:-arm64 x86_64}"
OUT=build
APP="$OUT/$NAME.app"
WORK=.build/app
rm -rf "$WORK" "$APP"
mkdir -p "$WORK"

if ! command -v swiftc >/dev/null 2>&1; then
  echo "swiftc가 없어요. 'xcode-select --install'로 Command Line Tools를 설치해 주세요." >&2
  exit 1
fi

# Pick an SDK this compiler understands. The default one first, then every
# SDK inside the Command Line Tools, newest first.
pick_sdk() {
  local probe="$WORK/probe.swift"
  echo 'import AppKit; print(NSApplication.self)' > "$probe"
  local candidates=()
  [ -n "${SDKROOT:-}" ] && candidates+=("$SDKROOT")
  candidates+=("$(xcrun --show-sdk-path 2>/dev/null || true)")
  for s in $(ls -d /Library/Developer/CommandLineTools/SDKs/MacOSX*.*.sdk 2>/dev/null | sort -rV); do candidates+=("$s"); done
  for s in "${candidates[@]}"; do
    [ -d "$s" ] || continue
    if swiftc -sdk "$s" -typecheck "$probe" >/dev/null 2>&1; then echo "$s"; return 0; fi
  done
  return 1
}
SDK="$(pick_sdk)" || { echo "이 컴파일러와 맞는 macOS SDK를 찾지 못했어요." >&2; exit 1; }
echo "SDK: $(basename "$SDK")"
echo "friends server: ${SERVER:-(없음: 준비 중)}  dev: $DEV  devtools: $DEVTOOLS"

# What the build puts in the app (replaces Sources/$NAME/BuildConfig.swift).
cat > "$WORK/BuildConfig.swift" <<SWIFT
enum BuildConfig {
    static let friendsServer = "$SERVER"
    static let dev = $([ "$DEV" = 1 ] && echo true || echo false)
}
SWIFT
SOURCES=()
for f in Sources/$NAME/*.swift; do [ "$(basename "$f")" = BuildConfig.swift ] || SOURCES+=("$f"); done
SOURCES+=("$WORK/BuildConfig.swift")

# Release build. Paths of this folder are rewritten to "." so the app does
# not carry the builder's home folder.
FLAGS=(-O -whole-module-optimization -sdk "$SDK"
  -file-prefix-map "$ROOT=."
  -debug-prefix-map "$ROOT=."
  -Xlinker -dead_strip)
if [ "$DEVTOOLS" = 1 ]; then FLAGS+=(-D DEVTOOLS); fi
BINS=()
for arch in $ARCHS; do
  echo "build $arch"
  if swiftc "${FLAGS[@]}" -target "$arch-apple-macosx$MIN_MACOS" \
       -module-name "$NAME" -o "$WORK/$NAME-$arch" "${SOURCES[@]}"; then
    BINS+=("$WORK/$NAME-$arch")
  else
    echo "  $arch 빌드 실패, 건너뜀" >&2
  fi
done
[ ${#BINS[@]} -gt 0 ] || { echo "빌드 실패" >&2; exit 1; }
lipo -create "${BINS[@]}" -output "$WORK/$NAME"
strip -S -x "$WORK/$NAME"

mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$WORK/$NAME" "$APP/Contents/MacOS/$NAME"

# App icon, drawn by the app itself
HOST_BIN="${BINS[0]}"
for b in "${BINS[@]}"; do case "$b" in *"$(uname -m)") HOST_BIN="$b";; esac; done
"$HOST_BIN" --render-icon "$WORK/AppIcon.iconset" && iconutil -c icns "$WORK/AppIcon.iconset" -o "$APP/Contents/Resources/AppIcon.icns" || echo "아이콘 생략"

# Plain http only in a developer build, only to this Mac. A release build
# has no exception at all (https only).
ATS=""
if [ "$DEV" = 1 ]; then
  ATS='  <key>NSAppTransportSecurity</key>
  <dict>
    <key>NSExceptionDomains</key>
    <dict>
      <key>127.0.0.1</key>
      <dict><key>NSExceptionAllowsInsecureHTTPLoads</key><true/></dict>
    </dict>
  </dict>
'
fi
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key><string>ko</string>
  <key>CFBundleDisplayName</key><string>퇴근 눈사람</string>
  <key>CFBundleName</key><string>$NAME</string>
  <key>CFBundleExecutable</key><string>$NAME</string>
  <key>CFBundleIdentifier</key><string>$BUNDLE_ID</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>$VERSION</string>
  <key>LSMinimumSystemVersion</key><string>$MIN_MACOS</string>
  <key>LSUIElement</key><true/>
  <key>LSApplicationCategoryType</key><string>public.app-category.entertainment</string>
  <key>NSHighResolutionCapable</key><true/>
$ATS  <key>NSHumanReadableCopyright</key><string>© 2026 ggomdirak</string>
</dict>
</plist>
PLIST

# Ad-hoc signature only (no developer certificate, no team id).
codesign --force --deep -s - "$APP"
# Remember what this build is, for package.sh (not inside the app).
printf 'dev=%s\nserver=%s\ndevtools=%s\n' "$DEV" "$SERVER" "$DEVTOOLS" > "$OUT/build-kind.txt"
echo "done: $APP ($(lipo -archs "$APP/Contents/MacOS/$NAME"))"
