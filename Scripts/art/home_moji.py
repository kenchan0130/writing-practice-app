#!/usr/bin/env python3
"""ホームの「もじ」のボタンの絵（D216）。紙のカードに、大きな「あ」をえんぴつで書いているところ。
「あ」は、アプリの字のデータ（Content/Packs/hira/hira.3042.json）の線をそのまま太い線にした（文字は使わない）。
出力: Content/Art/parts/home-moji.svg → `Scripts/art/sync_assets.sh part` で part-home-moji に。
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.dont_write_bytecode = True
from uiart import (  # noqa: E402
    Art, PARTS, WHITE, RED, YEL, YEL2, O, c_rpoly, c_circ, e2_smile, kana_strokes, stroke_d, write,
)
import re  # noqa: E402

CARD = (234, 246, -4)     # カードの中心 (x, y) と かたむき（度）


def tf(x, y, cx, cy, deg):
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return cx + (x - cx) * c - (y - cy) * s, cy + (x - cx) * s + (y - cy) * c


def rot_path(d, cx, cy, deg):
    def f(m):
        x, y = tf(float(m.group(1)), float(m.group(2)), cx, cy, deg)
        return f"{x:.1f} {y:.1f}"
    return re.sub(r"(-?\d+\.?\d*) (-?\d+\.?\d*)", f, d)


def box(x0, y0, x1, y1, deg, cx, cy):
    return [tf(x, y, cx, cy, deg) for x, y in ((x0, y0), (x1, y0), (x1, y1), (x0, y1))]


def pencil(a, tip, deg, L=330, w=70):
    """えんぴつ。先が tip、のびる向きが deg（度。0 = 右、-90 = 上）。"""
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    P = lambda u, v: (tip[0] + u * c - v * s, tip[1] + u * s + v * c)
    h = w / 2
    cone = [P(0, 0), P(76, -h), P(76, h)]
    body = [P(66, -h), P(L - 62, -h), P(L - 62, h), P(66, h)]
    ferr = [P(L - 66, -h - 2), P(L - 30, -h - 2), P(L - 30, h + 2), P(L - 66, h + 2)]
    eras = [P(L - 36, -h + 4), P(L, -h + 4), P(L, h - 4), P(L - 36, h - 4)]
    # 木の先・本体・金具・けしゴムは ひとかたまり（外がわだけ線）
    with a.part():
        a.sil(c_rpoly(cone, [5, 18, 18]), "#f3d3a4")
        a.sil(c_rpoly(body, [0, 0, 8, 8]), YEL)
        a.sil(c_rpoly(ferr, 6), "#c9d3dc")
        a.sil(c_rpoly(eras, [0, 22, 22, 0]), "#f48aa0")
    # 木の先のかげ・しん
    lead = [P(0, 0), P(24, -h * 0.32), P(24, h * 0.32)]
    a.blob(c_rpoly(lead, [4, 8, 8]), O)
    a.blob(c_rpoly([P(66, -h), P(76, -h), P(76, h), P(66, h)], 0), "#f3d3a4")
    # 本体のしま（下がわ）
    a.blob(c_rpoly([P(76, h * 0.22), P(L - 62, h * 0.22), P(L - 62, h), P(76, h)], 0), "#f2b930")
    a.blob(c_rpoly([P(L - 36, -h + 4), P(L - 24, -h + 4), P(L - 24, h - 4), P(L - 36, h - 4)], 0), "#e86f8a")
    # 金具の線
    for u in (L - 56, L - 44):
        p, q = P(u, -h - 2), P(u, h + 2)
        a.path(f"M{p[0]:.1f} {p[1]:.1f} L{q[0]:.1f} {q[1]:.1f}", stroke="#9aa6b0", sw=4)
    # つや
    p, q = P(110, -h * 0.55), P(L - 90, -h * 0.55)
    a.path(f"M{p[0]:.1f} {p[1]:.1f} L{q[0]:.1f} {q[1]:.1f}", stroke=WHITE, sw=8, **{"stroke-opacity": "0.7"})
    # かお（本体の まん中。体が かたむいていても、かおは かたむきに沿う）
    fc = P(170, -2)
    for sd in (-1, 1):
        ex, ey = P(186, sd * 14)
        a.eye(ex, ey, 7.5, 9)
    for sd in (-1, 1):
        cx_, cy_ = P(170, sd * 26)
        a.cheek(cx_, cy_, 8, 5.5)
    m0, m1 = P(168, -7), P(168, 7)
    mid = P(152, 0)
    a.path(f"M{m0[0]:.1f} {m0[1]:.1f} Q{mid[0]:.1f} {mid[1]:.1f} {m1[0]:.1f} {m1[1]:.1f}", sw=5)


def build():
    a = Art()
    cx, cy, deg = CARD
    # うしろの黄いろい紙
    with a.part():
        a.sil(c_rpoly(box(96, 62, 412, 406, 9, cx + 30, cy - 4), 30), "#ffd35c")
    # 紙のカード
    with a.part():
        a.sil(c_rpoly(box(76, 74, 392, 418, deg, cx, cy), 30), "#fffaf0")
    # てほんの ます（十字の てんせん）
    for (x0, y0, x1, y1) in ((234, 110, 234, 384), (108, 246, 360, 246)):
        p, q = tf(x0, y0, cx, cy, deg), tf(x1, y1, cx, cy, deg)
        a.path(f"M{p[0]:.1f} {p[1]:.1f} L{q[0]:.1f} {q[1]:.1f}", stroke="#f6c3cb", sw=7, **{"stroke-dasharray": "1 18"})
    # 「あ」
    S = 0.35
    ox, oy = cx - S * 485, cy - S * 482
    strokes = [rot_path(stroke_d(s, ox, oy, S), cx, cy, deg) for s in kana_strokes(0x3042)]
    for d in strokes:
        a.path(d, stroke=O, sw=46)
    for d in strokes:
        a.path(d, stroke=RED, sw=30)
    # 書き終わりの点（さいごの線の おわり）にえんぴつの先
    end = tf(ox + S * 458, oy + S * 929, cx, cy, deg)
    pencil(a, (end[0] + 6, end[1] - 2), -38)
    # きらきら
    from words import e2_star
    for (x, y, r) in ((420, 118, 22), (446, 158, 13)):
        with a.part(7):
            a.sil(e2_star(x, y, r, r * 0.45), YEL2)
    return a


if __name__ == "__main__":
    write(build(), PARTS, "home-moji")
