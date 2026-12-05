#!/usr/bin/env python3
"""「まち」のタブの絵（D216）。丘の上の 小さな家が2けんと、木が1本。
おうち（places/ie.svg）や おみせ（places/omise.svg）と ちがって、「まち」らしく 家と木を ならべた。
出力: Content/Art/parts/tab-machi.svg → `Scripts/art/sync_assets.sh part` で part-tab-machi に。
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.dont_write_bytecode = True
from uiart import (  # noqa: E402
    Art, PARTS, WHITE, RED, YEL2, GREEN, SKY, WOOD_D, c_circ, c_rpoly, e2_rr, e2_star, write,
)


def house(a, x, y, w, h, roof_h, roof, roof_d, wall="#fff4e2", chimney=False):
    """x は左はし、y は かべの上。かべ・屋根・ドア・まど。"""
    ov = w * 0.1
    if chimney:
        with a.part():
            a.sil(e2_rr(x + w * 0.66, y - roof_h * 0.9, w * 0.14, roof_h * 0.7, 4), "#b9794a")
    with a.part():
        a.sil(e2_rr(x, y, w, h, 8), wall)
    a.blob(e2_rr(x, y + h - h * 0.14, w, h * 0.14, 0), "#f0dcc0")
    # 屋根（ひさしが かべより出る）
    with a.part():
        a.sil(c_rpoly([(x - ov, y + 6), (x + w / 2, y - roof_h), (x + w + ov, y + 6)], [14, 14, 14]), roof)
        a.sil(c_rpoly([(x - ov, y + 6), (x + w + ov, y + 6), (x + w + ov, y - 8), (x - ov, y - 8)], 8), roof)
    a.blob(c_rpoly([(x - ov + 8, y + 2), (x + w + ov - 8, y + 2), (x + w + ov - 8, y + 6), (x - ov + 8, y + 6)], 2), roof_d)
    a.path(f"M{x + w * 0.16:g} {y - 6} L{x + w * 0.4:g} {y - roof_h * 0.6:g}", stroke=WHITE, sw=7, **{"stroke-opacity": "0.6"})
    # ドア
    dw, dh = w * 0.26, h * 0.62
    with a.part(6):
        a.sil(c_rpoly([(x + w * 0.2, y + h), (x + w * 0.2, y + h - dh + dw / 2), (x + w * 0.2 + dw, y + h - dh + dw / 2), (x + w * 0.2 + dw, y + h)], [0, dw / 2, dw / 2, 0]), "#b9794a")
    a.dot(x + w * 0.2 + dw * 0.78, y + h - dh * 0.45, 4, YEL2)
    # まど
    mw = w * 0.26
    mx, my = x + w * 0.58, y + h * 0.22
    with a.part(6):
        a.sil(e2_rr(mx, my, mw, mw, 6), SKY)
    a.path(f"M{mx + mw / 2:g} {my + 3:g} L{mx + mw / 2:g} {my + mw - 3:g} M{mx + 3:g} {my + mw / 2:g} L{mx + mw - 3:g} {my + mw / 2:g}", sw=4)


def build():
    a = Art()
    # 丘（ふもとは平ら）
    hill = "M26 452 C40 350 130 292 256 292 C382 292 472 350 486 452 Q486 470 468 470 L44 470 Q26 470 26 452 Z"
    with a.part():
        a.sil(hill, "#8fd17a")
    a.blob("M26 440 C34 420 44 404 56 392 C120 440 400 440 456 392 C470 408 480 424 486 440 L486 452 Q486 470 468 470 L44 470 Q26 470 26 452 Z", "#74bd62")
    a.path("M110 330 C140 308 180 296 210 294", stroke=WHITE, sw=8, **{"stroke-opacity": "0.5"})
    # 木（左）
    with a.part():
        a.sil(e2_rr(84, 280, 26, 120, 10), "#b9794a")
    with a.part():
        a.sil(c_circ(97, 238, 56), "#58a24a")
        a.sil(c_circ(60, 272, 36), "#58a24a")
        a.sil(c_circ(136, 270, 36), "#58a24a")
    a.blob("M64 224 C66 202 84 186 106 184 C86 192 74 206 72 228 Z", "#7cc36a")
    a.blob("M60 240 C48 250 46 264 52 276 C58 268 62 254 66 244 Z", "#7cc36a", **{"fill-opacity": "0.0"})
    # 小道
    a.blob("M176 396 C176 420 150 428 120 446 L214 446 C214 420 196 414 196 396 Z", "#f6dba6")
    # 家2けん
    house(a, 316, 346, 94, 70, 62, "#4fa8e0", "#3f8fc8", wall="#fff4e2")
    house(a, 152, 296, 124, 100, 80, "#f7a94b", "#e88f2c", chimney=True)
    # はな
    for (x, y, c) in ((300, 440, "#ffd1dc"), (438, 420, "#ffffff"), (330, 452, "#fff3b0")):
        a.dot(x, y, 7, c)
        a.dot(x, y, 3, YEL2)
    # きらきら
    with a.part(7):
        a.sil(e2_star(430, 250, 20, 9, ), YEL2)
    return a


if __name__ == "__main__":
    write(build(), PARTS, "tab-machi")
