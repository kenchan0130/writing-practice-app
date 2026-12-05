#!/usr/bin/env python3
"""「たからもの」のボタンの絵（D212）。ふたの あいた たからばこ。
ホームの上の列で、集めた物が たまる場所（まち・いえ）の入口に使う。おたのしみ ボックス（プレゼント）とは別の絵。
描き方は stickers.py と同じ: こげ茶の線（#4a3428）、ベタ塗り、白いつやを1つ。
出力: Content/Art/parts/takaramono.svg。アプリへは `Scripts/art/sync_assets.sh part` で入れる。
"""
import os

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "Content", "Art", "parts", "takaramono.svg")
INK = "#4a3428"
shapes = []


def part(d, fill, width=24):
    """線つきの部品。線は外側だけに見えるよう、線の色で太く描いてから、塗りを重ねる。"""
    shapes.append(
        f'<path d="{d}" fill="{INK}" stroke="{INK}" stroke-width="{width}" '
        'stroke-linejoin="round" stroke-linecap="round"/>'
    )
    shapes.append(f'<path d="{d}" fill="{fill}"/>')


def fill(d, color, opacity=None):
    extra = f' fill-opacity="{opacity}"' if opacity else ""
    shapes.append(f'<path d="{d}" fill="{color}"{extra}/>')


def line(d, color, width, opacity=None):
    extra = f' stroke-opacity="{opacity}"' if opacity else ""
    shapes.append(
        f'<path d="{d}" fill="none" stroke="{color}" stroke-width="{width}" '
        f'stroke-linejoin="round" stroke-linecap="round"{extra}/>'
    )


def star(cx, cy, r):
    import math

    pts = []
    for i in range(10):
        a = -math.pi / 2 + i * math.pi / 5
        rr = r if i % 2 == 0 else r * 0.48
        pts.append(f"{cx + rr * math.cos(a):.1f} {cy + rr * math.sin(a):.1f}")
    return "M" + " L".join(pts) + " Z"


# ふた（あいて、うしろへ たおれている。中がわが見える）
part("M112 252 L128 128 Q256 84 384 128 L400 252 Z", "#8a5530")
fill("M138 236 L150 142 Q256 110 362 142 L374 236 Z", "#a3683a")
fill("M112 252 L116 222 L396 222 L400 252 Z", "#6f4325")
# ふたの金のふち
fill("M128 128 Q256 84 384 128 L388 158 Q256 116 124 158 Z", "#ffd84d")
line("M154 142 Q200 128 236 124", "#ffffff", 8, 0.7)

# たから（金貨の山と、宝石と、星）
part("M104 300 Q112 236 200 226 Q256 206 312 226 Q400 236 408 300 Z", "#ffd84d")
fill("M150 290 Q158 250 210 242 Q250 232 290 244 Q352 250 360 290 Z", "#ffe27a")
for cx, cy in ((178, 262), (232, 246), (292, 250), (342, 270)):
    shapes.append(f'<circle cx="{cx}" cy="{cy}" r="17" fill="#ffc21a" stroke="{INK}" stroke-width="7"/>')
    shapes.append(f'<circle cx="{cx}" cy="{cy}" r="8" fill="#ffe27a"/>')
# 赤い宝石と青い宝石
part("M238 262 L272 262 L286 284 L255 316 L224 284 Z", "#ee5a5a", 14)
fill("M238 262 L255 262 L250 284 L232 284 Z", "#ff9a9a")
part("M326 270 L352 270 L362 288 L339 312 L316 288 Z", "#4aa0e8", 12)
fill("M326 270 L339 270 L336 288 L322 288 Z", "#9ad0ff")
# 星
part(star(158, 286, 26), "#fff3b0", 10)

# 本体（前の板）
part(
    "M84 306 L428 306 C440 306 446 312 446 324 L446 424 C446 440 436 450 420 450 "
    "L92 450 C76 450 66 440 66 424 L66 324 C66 312 72 306 84 306 Z",
    "#c98a50",
)
fill("M66 396 L446 396 L446 424 C446 440 436 450 420 450 L92 450 C76 450 66 440 66 424 Z", "#a86a35")
fill("M66 306 L446 306 L446 330 L66 330 Z", "#b87a40")
# 金の帯（左・右）
fill("M118 306 L158 306 L158 450 L118 450 Z", "#ffd84d")
fill("M354 306 L394 306 L394 450 L354 450 Z", "#ffd84d")
line("M126 330 L126 420", "#ffffff", 7, 0.55)
line("M362 330 L362 420", "#ffffff", 7, 0.55)
# 鍵の板と かぎあな
part("M226 330 L286 330 Q298 330 298 342 L298 386 Q298 408 256 420 Q214 408 214 386 L214 342 Q214 330 226 330 Z", "#ffd84d", 16)
shapes.append(f'<circle cx="256" cy="366" r="12" fill="{INK}"/>')
shapes.append(f'<path d="M250 366 L262 366 L266 396 L246 396 Z" fill="{INK}"/>')
# つや
line("M84 346 C82 338 82 332 84 326", "#ffffff", 8, 0.6)
# きらきら
for x, y, r, c in ((88, 214, 20, "#ffffff"), (432, 190, 26, "#fff3b0"), (398, 262, 14, "#ffffff")):
    part(star(x, y, r), c, 10)

svg = (
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512" width="512" height="512">\n  '
    + "\n  ".join(shapes)
    + "\n</svg>\n"
)
open(OUT, "w").write(svg)
print("wrote", os.path.normpath(OUT))
