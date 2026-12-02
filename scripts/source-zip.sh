#!/bin/bash
# Make the "build it yourself" source zip.
#   scripts/source-zip.sh                    from the last commit (HEAD), friends server as in install.sh
#   scripts/source-zip.sh --server https://<friends server>   another server in install.sh (FRIENDS_SERVER=)
#   scripts/source-zip.sh --no-server        empty server: the friends menu says "준비 중", no network
#   scripts/source-zip.sh --worktree         from the files on disk instead of HEAD (to try before
#                                            committing; NOT for release)
# Output: dist/MoonggeSnowman-source-v<VERSION>.zip (+ .sha256), one top folder
# MoonggeSnowman-source-v<VERSION>/ with: Sources/ Package.swift scripts/build.sh
# install.sh VERSION LICENSE docs/screenshot.png README.md (= public/INSTALL-FROM-SOURCE.md)
# and GUIDE.md (= public/README.md). Nothing else: no dist, build, .local,
# docs/shots, other scripts, office notes.
set -euo pipefail
cd "$(dirname "$0")/.."
VERSION="$(cat VERSION)"
SERVER=""
NOSERVER=0
FROM=HEAD
while [ $# -gt 0 ]; do
  case "$1" in
    --server) SERVER="${2:-}"; shift 2 ;;
    --no-server) NOSERVER=1; shift ;;
    --worktree) FROM=worktree; shift ;;
    *) echo "모르는 옵션: $1" >&2; exit 2 ;;
  esac
done
case "$SERVER" in
  "") ;;
  https://?*) ;;
  *) echo "서버는 https:// 주소만 돼요." >&2; exit 2 ;;
esac
case "$SERVER" in *'"'*|*'\'*|*' '*|*'$'*|*'`'*|*'|'*|*'&'*) echo "서버 주소에 쓸 수 없는 글자가 있어요" >&2; exit 2 ;; esac

TOP="MoonggeSnowman-source-v$VERSION"
WORK=.build/source-zip
STAGE="$WORK/$TOP"
ZIP="dist/$TOP.zip"
# path in repo -> path in zip
FILES=(
  "Package.swift:Package.swift"
  "VERSION:VERSION"
  "LICENSE:LICENSE"
  "install.sh:install.sh"
  "scripts/build.sh:scripts/build.sh"
  "docs/screenshot.png:docs/screenshot.png"
  "public/INSTALL-FROM-SOURCE.md:README.md"
  "public/README.md:GUIDE.md"
)
rm -rf "$WORK"
mkdir -p "$STAGE" dist

if [ "$FROM" = HEAD ]; then
  git rev-parse -q --verify HEAD >/dev/null || { echo "커밋이 없어요." >&2; exit 1; }
  for pair in "${FILES[@]}"; do
    src="${pair%%:*}"; dst="${pair#*:}"
    git cat-file -e "HEAD:$src" 2>/dev/null || { echo "HEAD에 $src 가 없어요. 커밋한 뒤 다시 해 주세요(시험만 하려면 --worktree)." >&2; exit 1; }
    mkdir -p "$STAGE/$(dirname "$dst")"
    git cat-file -p "HEAD:$src" > "$STAGE/$dst"
  done
  git archive --format=tar HEAD Sources | tar -x -C "$STAGE"
  if ! git diff --quiet HEAD -- Sources Package.swift install.sh scripts/build.sh public VERSION; then
    echo "알림: 커밋하지 않은 변경은 담지 않았어요(HEAD 기준)." >&2
  fi
  [ -z "$(git ls-files --others --exclude-standard Sources)" ] || echo "알림: Sources/ 의 커밋 안 한 새 파일은 담지 않았어요." >&2
else
  echo "알림: --worktree 는 시험용이에요. 출시 zip은 커밋한 뒤 HEAD로 만들어 주세요." >&2
  for pair in "${FILES[@]}"; do
    src="${pair%%:*}"; dst="${pair#*:}"
    [ -f "$src" ] || { echo "$src 가 없어요." >&2; exit 1; }
    mkdir -p "$STAGE/$(dirname "$dst")"
    cp "$src" "$STAGE/$dst"
  done
  mkdir -p "$STAGE/Sources/MoonggeSnowman"
  cp Sources/MoonggeSnowman/*.swift "$STAGE/Sources/MoonggeSnowman/"
fi
chmod 755 "$STAGE/install.sh" "$STAGE/scripts/build.sh"
chmod 644 "$STAGE/README.md" "$STAGE/GUIDE.md" "$STAGE/LICENSE" "$STAGE/VERSION" "$STAGE/Package.swift"

# Friends server: install.sh's own (the public one) unless --server / --no-server.
grep -q '^FRIENDS_SERVER="[^"]*"$' "$STAGE/install.sh" || { echo 'install.sh 에 FRIENDS_SERVER="…" 줄이 없어요.' >&2; exit 1; }
if [ "$NOSERVER" = 1 ]; then
  sed -i '' 's|^FRIENDS_SERVER="[^"]*"$|FRIENDS_SERVER=""|' "$STAGE/install.sh"
elif [ -n "$SERVER" ]; then
  sed -i '' "s|^FRIENDS_SERVER=\"[^\"]*\"\$|FRIENDS_SERVER=\"$SERVER\"|" "$STAGE/install.sh"
fi
SERVER="$(sed -n 's/^FRIENDS_SERVER="\(.*\)"$/\1/p' "$STAGE/install.sh")"

# Inside the zip the guide's links must point at the zip's own file names
# (INSTALL-FROM-SOURCE.md is README.md here), and every relative link or
# picture must be in the zip.
sed -i '' 's|](INSTALL-FROM-SOURCE.md)|](README.md)|g' "$STAGE/GUIDE.md"
for md in "$STAGE/GUIDE.md" "$STAGE/README.md"; do
  for link in $( { grep -oE '\]\([^)#]+\)' "$md" | sed -E 's/^\]\((.*)\)$/\1/'; grep -oE 'src="[^"]+"' "$md" | sed -E 's/^src="(.*)"$/\1/'; } | grep -vE '^(https?:|mailto:)' | sort -u); do
    [ -e "$STAGE/$link" ] || { echo "zip 안에 없는 링크: $(basename "$md") → $link" >&2; exit 1; }
  done
done

# Nothing private in the text files.
if grep -rnE '/Users/|/private/tmp|jamjam|claude\.ai|session_|Co-Authored-By|ggomdirak/office' "$STAGE" --include='*.swift' --include='*.sh' --include='*.md' --include='*.txt' ; then
  echo "공개하면 안 되는 글이 있어요(위 줄)." >&2; exit 1
fi

rm -f "$ZIP" "$ZIP.sha256"
( cd "$WORK" && find "$TOP" -name .DS_Store -delete && \
  ditto -c -k --norsrc --noextattr --noacl --keepParent "$TOP" "../../$ZIP" )
( cd dist && shasum -a 256 "$(basename "$ZIP")" > "$(basename "$ZIP").sha256" )
rm -rf "$WORK"
echo "== $ZIP"
unzip -l "$ZIP" | sed -n '4,$p' | awk '{print $4}' | sed '/^$/d'
echo "friends server: ${SERVER:-(비움)}"
cat "$ZIP.sha256"
