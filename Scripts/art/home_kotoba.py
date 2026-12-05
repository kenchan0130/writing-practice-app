#!/usr/bin/env python3
"""ホームの「ことば」のボタンの絵（D216）。絵のついた ことばカードを 2枚、ふりわけて ならべた。
でんしゃのカードと、りんごのカード（絵の下には、ことばの おびだけ。文字は入れない）。
出力: Content/Art/parts/home-kotoba.svg → `Scripts/art/sync_assets.sh part` で part-home-kotoba に。
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.dont_write_bytecode = True
from uiart import (  # noqa: E402
    Art, PARTS, Rot, WHITE, RED, RED_D, YEL, YEL2, BLUE, SKY, GREEN, O, c_circ, e2_rr, e2_star, write,
)

CARD_W, CARD_H = 214, 276


def card_base(r, panel, bar):
    with r.part():
        r.sil(e2_rr(-CARD_W / 2, -CARD_H / 2, CARD_W, CARD_H, 28), "#fffaf0")
    with r.part(7):
        r.sil(e2_rr(-86, -114, 172, 156, 20), panel)
    r.blob(e2_rr(-86, -114, 172, 20, 20), "#ffffff", **{"fill-opacity": "0.3"})
    # ことばの おび（絵の下）
    r.blob(e2_rr(-70, 66, 140, 22, 11), bar)
    r.blob(e2_rr(-46, 100, 92, 16, 8), bar, **{"fill-opacity": "0.55"})


def train(r):
    with r.part(7):
        r.sil(e2_rr(-70, -88, 140, 70, 18), WHITE)
        r.sil("M-14 -86 L-6 -104 L6 -104 L14 -86 Z", "#9aa6b0")
        r.sil(e2_rr(-22, -110, 44, 10, 5), "#9aa6b0")
    r.blob(e2_rr(-70, -48, 140, 16, 0), "#7cc36a")
    for x in (-48, -12, 24):
        with r.part(5):
            r.sil(e2_rr(x, -78, 28, 26, 7), SKY)
    r.blob(e2_rr(-68, -60, 12, 12, 6), YEL2)
    for x in (-40, 40):
        with r.part(6):
            r.sil(c_circ(x, -12, 13), "#5a4a42")
        r.dot(x, -12, 5, "#d8d2cc")


def apple(r):
    body = ("M0 -52 C20 -70 62 -62 66 -18 C70 30 36 62 14 54 C6 51 -6 51 -14 54 C-36 62 -70 30 -66 -18 C-62 -62 -20 -70 0 -52 Z")
    with r.part(7):
        r.sil(body, RED)
        r.sil("M2 -50 C2 -66 8 -80 22 -90 C26 -78 20 -62 8 -50 Z", "#8a5530")
        r.sil("M12 -66 C30 -92 56 -92 68 -86 C64 -64 38 -56 12 -66 Z", GREEN)
    r.blob("M-52 -26 C-54 -48 -40 -58 -26 -56 C-40 -50 -46 -40 -48 -22 Z", WHITE, **{"fill-opacity": "0.6"})
    r.eye(-22, -12, 7.5, 9)
    r.eye(22, -12, 7.5, 9)
    r.cheek(-40, 6, 8, 5)
    r.cheek(40, 6, 8, 5)
    r.smile(0, 4, 9, 5)


def build():
    a = Art()
    left = Rot(a, 168, 268, -11)
    card_base(left, "#bfe6fa", "#4fa8e0")
    train(left)
    right = Rot(a, 338, 258, 9)
    card_base(right, "#ffe6a8", "#f48aa0")
    apple(right)
    for (x, y, r) in ((98, 100, 22), (428, 96, 16), (462, 150, 11)):
        with a.part(7):
            a.sil(e2_star(x, y, r, r * 0.45), YEL2)
    return a


if __name__ == "__main__":
    write(build(), PARTS, "home-kotoba")
