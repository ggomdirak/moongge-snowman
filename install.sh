#!/bin/bash
# 퇴근 눈사람: 이 폴더의 소스로 앱을 만들어 내 맥에 설치해요.
#   ./install.sh
# 하는 일: swiftc 확인 -> scripts/build.sh 로 빌드(이 맥 칩만) ->
#          ~/Applications/MoonggeSnowman.app 에 복사 -> 실행.
# sudo·관리자 암호를 쓰지 않고, /Applications 는 건드리지 않고, 인터넷을 쓰지 않아요.

# 친구 서버 주소(https://...). 비어 있으면 친구 메뉴는 "준비 중"이고 앱이 네트워크를 쓰지 않아요.
FRIENDS_SERVER="https://snowman-friends.ggomdirak.workers.dev"

set -euo pipefail
cd "$(dirname "$0")"
NAME=MoonggeSnowman
INSTALL_DIR="${INSTALL_DIR:-$HOME/Applications}"
TARGET="$INSTALL_DIR/$NAME.app"

say() { printf '%s\n' "$*"; }
fail() { printf '%s\n' "$*" >&2; exit 1; }

[ "$(id -u)" != 0 ] || fail "sudo 없이 실행해 주세요: ./install.sh"
[ "$(uname -s)" = Darwin ] || fail "맥에서만 설치할 수 있어요."
MAJOR="$(sw_vers -productVersion | cut -d. -f1)"
[ "$MAJOR" -ge 13 ] 2>/dev/null || fail "macOS 13(Ventura) 이상이 필요해요. 지금은 $(sw_vers -productVersion)이에요."
[ -f scripts/build.sh ] && [ -d Sources ] || fail "소스 폴더 안에서 실행해 주세요(scripts/build.sh 가 없어요)."

# 1. 컴파일러 확인 (없으면 안내만 하고 끝내요)
# (xcode-select -p 를 먼저 봐요: 도구가 없을 때 /usr/bin/swiftc 를 부르면 설치 창이 저절로 떠요)
if ! xcode-select -p >/dev/null 2>&1 || ! command -v swiftc >/dev/null 2>&1; then
  say "앱을 만들 도구(swiftc)가 없어요."
  say "터미널에 아래 한 줄을 붙여 넣고, 뜨는 창에서 '설치'를 눌러 주세요(Xcode는 필요 없어요)."
  say ""
  say "    xcode-select --install"
  say ""
  say "설치가 끝나면 ./install.sh 를 다시 실행해 주세요."
  exit 1
fi

# 2. 빌드 (이 맥의 칩만)
ARCH="$(uname -m)"
say "1/3 앱을 만들고 있어요($ARCH). 1~2분쯤 걸려요."
ARCHS="$ARCH" FRIENDS_SERVER="$FRIENDS_SERVER" DEV=0 scripts/build.sh
APP="build/$NAME.app"
[ -x "$APP/Contents/MacOS/$NAME" ] || fail "빌드가 끝났는데 앱이 없어요: $APP"

# 3. 설치 (내 계정의 응용 프로그램 폴더)
say "2/3 $TARGET 에 넣고 있어요."
mkdir -p "$INSTALL_DIR"
if [ -e "$TARGET" ]; then
  while pgrep -qx "$NAME"; do
    say "퇴근 눈사람이 켜져 있어요. 메뉴 막대의 뭉게 아이콘 › 끝내기로 꺼 주세요."
    if [ -t 0 ]; then
      read -r -p "끈 다음 return 키를 눌러 주세요. " _ || fail "설치를 멈췄어요."
    else
      fail "끈 다음 ./install.sh 를 다시 실행해 주세요."
    fi
  done
  say "있던 앱을 새 앱으로 바꿔요."
  rm -rf "$TARGET"
fi
ditto "$APP" "$TARGET"

# 4. 실행
if [ "${NO_OPEN:-0}" = 1 ]; then
  say "3/3 실행은 건너뛰었어요(NO_OPEN=1)."
else
  say "3/3 앱을 켜요."
  open "$TARGET"
fi
say ""
say "다 됐어요. 메뉴 막대(화면 맨 위 오른쪽)에 뭉게 아이콘이 생겨요."
say "앱 위치: $TARGET"
say "지우고 싶으면 이 앱을 휴지통에 넣으면 돼요."
