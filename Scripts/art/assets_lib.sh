# アプリの Assets.xcassets へ絵を写す共通の関数（D206）。sync_assets.sh と stickers.sh から読み込む。
# SVG（Content/Art/）は元のまま。アプリには、そこから描いた 2x の PNG だけを入れる。
# 描く（render_png.swift）→ 256 色にする（quantize_png.swift）の順。どちらも毎回まったく同じ PNG ができる。

ART_HERE=$(cd "$(dirname "$0")" && pwd)
ART_ROOT=$(cd "$ART_HERE/../.." && pwd)
ART_ASSETS="$ART_ROOT/App/Mojimachi/Assets.xcassets"
ART_WORK=${TMPDIR:-/tmp}/mojimachi-art
mkdir -p "$ART_WORK"

# 絵の PNG の大きさ（px）。画面で描かれる最大の大きさ（pt）の 2 倍以上（どの iPad も 2x）。
# ことば: 変身の物が最大 約620pt（画面の短い辺の 6割。1032pt の iPad で 619pt）→ 1280px
# ほか: キャラクター 320pt、ステッカー 256pt、場所のカード 380pt、パーツ 320pt → 1024px
PX_WORD=1280
PX_OTHER=1024

art_tool() { # $1 = 道具の名前（render_png / quantize_png）。ソースが新しければ作り直す
  [ -x "$ART_WORK/$1" ] && [ "$ART_WORK/$1" -nt "$ART_HERE/$1.swift" ] ||
    swiftc -O "$ART_HERE/$1.swift" -o "$ART_WORK/$1"
}

# $1 = SVG のファイル、$2 = アセットの名前、$3 = PNG の大きさ（px）。
# まとめて描くため、一覧（px<タブ>svg<タブ>png）に足すだけにして、art_flush で描く。
art_queue=""
art_quant=""
imageset() {
  dir="$ART_ASSETS/$2.imageset"
  file=$(basename "$1" .svg).png
  mkdir -p "$dir"
  rm -f "$dir"/*.svg "$dir"/*.png
  raw="$ART_WORK/raw/$2.png"
  art_queue="$art_queue$3	$1	$raw
"
  art_quant="$art_quant$raw	$dir/$file
"
  cat > "$dir/Contents.json" <<JSON
{
  "images" : [
    {
      "filename" : "$file",
      "idiom" : "universal",
      "scale" : "2x"
    }
  ],
  "info" : {
    "author" : "xcode",
    "version" : 1
  }
}
JSON
}

art_flush() {
  [ -n "$art_queue" ] || return 0
  art_tool render_png
  art_tool quantize_png
  mkdir -p "$ART_WORK/raw"
  printf '%s' "$art_queue" | "$ART_WORK/render_png"
  # 描いた PNG を 256 色にして imageset へ（D206）。
  printf '%s' "$art_quant" | "$ART_WORK/quantize_png"
  art_queue=""
  art_quant=""
}
