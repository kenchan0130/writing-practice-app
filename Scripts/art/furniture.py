#!/usr/bin/env python3
"""おうちの 家具 2つ（D216）。いまは SF Symbol や ボタンで出している「クローゼット」と「おもちゃばこ」を、
おうちの部屋（HouseScene）に ならべられる 家具の絵にした。あとで タップできる家具にするとき、そのまま置ける。
  closet-tansu            : 観音開きの たんす（ふくの そでが すこし はみ出している）
  house-toybox-furniture  : おもちゃの はこ（ふたが あいて、あひる・ボール・つみきが のぞく）
どちらも 床に足が付く向き。足の下の線は、ことばの絵の「地面の線」と同じ高さ（y=473）にそろえた（まちの下ぞろえ）。
描き方は ことばの絵と同じ（D176）。
出力: Content/Art/parts/<名前>.svg → `Scripts/art/sync_assets.sh part` で part-<名前> に。
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.dont_write_bytecode = True
from uiart import (  # noqa: E402
    Art, PARTS, WHITE, RED, YEL, YEL2, O, c_circ, c_rpoly, e2_rr, e2_star, write,
)

GROUND = 473


def tansu():
    a = Art()
    BODY, BODY_D, PANEL, PANEL_L = "#7ec8ee", "#5aaede", "#9bd6f3", "#bfe6fa"
    LEG = "#c97f3e"
    for x in (140, 332):            # あし
        with a.part():
            a.sil(e2_rr(x, 424, 44, 44, 12), LEG)
    with a.part():                  # 本体
        a.sil(e2_rr(116, 78, 280, 358, 20), BODY)
        a.sil(e2_rr(96, 46, 320, 52, 18), BODY_D)        # てんばんの出っぱり
    a.blob(e2_rr(116, 410, 280, 26, 0), BODY_D, **{"fill-opacity": "0.55"})
    a.blob(e2_rr(104, 56, 304, 12, 6), WHITE, **{"fill-opacity": "0.35"})
    # 観音びらきの とびら（まん中に すきま。中は くらい）
    with a.part(7):
        a.sil(e2_rr(240, 112, 32, 290, 6), "#3f7fa6")
    for x in (138, 274):
        with a.part(7):
            a.sil(e2_rr(x, 112, 100, 290, 12), PANEL)
        a.blob(e2_rr(x + 14, 128, 72, 104, 8), PANEL_L)           # 上のいた
        a.blob(e2_rr(x + 14, 248, 72, 134, 8), PANEL_L)           # 下のいた
        a.blob(e2_rr(x + 14, 224, 72, 8, 0), "#7ec8ee", **{"fill-opacity": "0.0"})
    # とって（金色）と ハートの シール
    for x in (224, 288):
        with a.part(6):
            a.sil(c_circ(x, 262, 13), YEL)
        a.dot(x - 4, 258, 4, WHITE)
    heart = "M0 22 C-34 -4 -22 -34 0 -16 C22 -34 34 -4 0 22 Z"
    from uiart import Rot
    r = Rot(a, 188, 170, -8)
    with r.part(6):
        r.sil(heart, "#f7778f")
    r.blob("M-16 -14 C-18 -24 -10 -28 -6 -24 C-12 -22 -14 -18 -13 -12 Z", WHITE, **{"fill-opacity": "0.7"})
    with a.part(6):
        a.sil(e2_star(336, 170, 30, 14), YEL2)
    return a


def toybox():
    a = Art()
    PK, PK_D, PK_L = "#f7778f", "#e45c78", "#ffc2d1"
    INSIDE, INSIDE_D = "#c9456a", "#a8365a"
    with a.part():                  # ふた（うしろに ひらいて、中が見える）
        a.sil(c_rpoly([(92, 262), (66, 84), (446, 84), (420, 262)], [0, 24, 24, 0]), PK_D)
        a.blob(c_rpoly([(116, 262), (96, 112), (416, 112), (396, 262)], [0, 14, 14, 0]), INSIDE)
    a.blob(c_rpoly([(116, 262), (110, 212), (402, 212), (396, 262)], 0), INSIDE_D, **{"fill-opacity": "0.5"})
    # ボール
    with a.part():
        a.sil(c_circ(146, 232, 58), "#4fa8e0")
    a.blob("M94 204 C126 220 164 220 198 206 C202 216 204 224 204 232 C166 246 124 246 90 232 C90 222 92 212 94 204 Z", WHITE)
    a.blob("M104 196 C108 184 120 174 132 170 C124 182 120 190 120 200 Z", WHITE, **{"fill-opacity": "0.55"})
    # つみき
    from words import d_tf
    with a.part():
        a.sil(d_tf(e2_rr(-44, -44, 88, 88, 12), 1, 262, 224, -12), "#7cc36a")
    a.dot(262, 222, 17, WHITE)
    # あひる（あたまだけ）
    with a.part():
        a.sil(c_circ(372, 204, 58), YEL)
        a.sil("M404 210 C432 198 462 204 462 224 C462 242 432 248 406 238 Z", "#ff9a3c")
    a.eye(374, 190, 9, 11)
    a.cheek(346, 222, 11, 7)
    a.path('M418 222 C430 226 442 226 450 222', sw=4, stroke='#c9701f')
    # はこ本体
    with a.part():
        a.sil(e2_rr(56, 250, 400, 206, 22), PK)
        a.sil(e2_rr(46, 236, 420, 48, 18), PK_L)         # ふちの だんさ
    a.blob(e2_rr(56, 418, 400, 38, 18), PK_D)
    a.blob(e2_rr(420, 288, 36, 130, 0), PK_D, **{"fill-opacity": "0.5"})
    a.path("M74 262 L260 262", stroke=WHITE, sw=7, **{"stroke-opacity": "0.6"})
    # 大きな 星と 小さな ほし・水玉
    with a.part(8):
        a.sil(e2_star(256, 356, 60, 28), YEL2)
    for (x, y) in ((106, 330), (154, 394), (406, 330), (358, 394), (108, 396)):
        a.dot(x, y, 10, WHITE, **{"fill-opacity": "0.85"})
    for x in (84, 388):             # あし
        with a.part():
            a.sil(e2_rr(x, 448, 50, 26, 10), "#c97f3e")
    return a


def main():
    for name, fn in (("closet-tansu", tansu), ("house-toybox-furniture", toybox)):
        art = fn()
        write(art, PARTS, name, params=art.ground_params(GROUND))


if __name__ == "__main__":
    main()
