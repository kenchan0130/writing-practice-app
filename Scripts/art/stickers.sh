#!/bin/sh
# ステッカーと おたのしみ ボックスの絵（SVG）を作り直し、アプリの Assets.xcassets へ 2x の PNG として入れる（Mac だけ。D206）。
# 使い方: Scripts/art/stickers.sh
# SVG は Content/Art/stickers/ と Content/Art/parts/、一覧は Content/Art/sheet-stickers.png。
set -e
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../.." && pwd)
WORK=${TMPDIR:-/tmp}/mojimachi-art
mkdir -p "$WORK"
python3 -I "$HERE/stickers.py"
NAMES=$(python3 -I -c "import sys; sys.path.insert(0, '$HERE'); sys.dont_write_bytecode = True; import stickers; print(' '.join(stickers.ORDER))")
"$HERE/sync_assets.sh" sticker part
swiftc -O "$HERE/sheetstickers.swift" -o "$WORK/sheetstickers"
"$WORK/sheetstickers" "$ROOT/Content/Art/stickers" "$ROOT/Content/Art/parts" "$ROOT/Content/Art/sheet-stickers.png" $NAMES
echo "一覧: $ROOT/Content/Art/sheet-stickers.png"
