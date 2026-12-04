#!/bin/sh
# 絵の SVG（Content/Art/）を描いて、アプリの Assets.xcassets へ 2x の PNG として入れる（Mac だけ。D206）。
# 使い方: Scripts/art/sync_assets.sh [word|sticker|part|char|place|name...]
#   種類（word など）を渡すと、その種類だけ。ことばの名前を渡すと、そのことばだけ。省くと全部。
# 元の SVG はそのまま Content/Art/ に置く。PNG は毎回まったく同じ中身になる。
set -e
. "$(dirname "$0")/assets_lib.sh"
ART=$ART_ROOT/Content/Art

sync_words() {
  for n in "$@"; do
    [ -f "$ART/words/$n.svg" ] || { echo "SVG がない: words/$n.svg"; continue; }
    imageset "$ART/words/$n.svg" "word-$n" "$PX_WORD"
  done
}
sync_dir() { # $1 = フォルダ、$2 = アセット名の頭
  for f in "$ART/$1"/*.svg; do
    imageset "$f" "$2-$(basename "$f" .svg)" "$PX_OTHER"
  done
}

if [ $# -eq 0 ]; then
  sync_words $(ls "$ART/words" | sed 's/\.svg$//')
  sync_dir stickers sticker
  sync_dir parts part
  sync_dir characters char
  sync_dir places place
else
  for a in "$@"; do
    case "$a" in
      word) sync_words $(ls "$ART/words" | sed 's/\.svg$//') ;;
      sticker) sync_dir stickers sticker ;;
      part) sync_dir parts part ;;
      char) sync_dir characters char ;;
      place) sync_dir places place ;;
      *) sync_words "$a" ;;
    esac
  done
fi
art_flush
