"""子どもの画面の絵（D216）を描く generator で共有する小さな道具。
描き方は ことばの絵と同じ（D176。`Content/Art/style-guide.md`）。ここには、パーツの出し先と、字のデータの読み込みだけを置く。
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.dont_write_bytecode = True
from lib import Art, fit_params, O, EYE  # noqa: E402,F401
from words import (  # noqa: E402,F401
    c_bar, c_circ, c_line, c_rpoly, e2_cap, e2_poly, e2_rr, e2_seg, e2_smile, e2_star,
    RED, RED_D, YEL, YEL2, BLUE, BLUE_D, SKY, WOOD, WOOD_D, PINK, GREEN, CREAM, WHITE,
)

ROOT = os.path.join(HERE, "..", "..")
PARTS = os.path.join(ROOT, "Content", "Art", "parts")


def write(art, folder, name, params=None):
    os.makedirs(folder, exist_ok=True)
    path = os.path.join(folder, name + ".svg")
    open(path, "w").write(art.svg(params=params))
    print("wrote", os.path.normpath(path))


def kana_strokes(code):
    """アプリの字のデータ（Content/Packs/hira）の、書く線の中心線。[(start, [cubic...]), ...]（0〜1000 の座標、y は下向き）"""
    d = json.load(open(os.path.join(ROOT, "Content", "Packs", "hira", f"hira.{code:x}.json")))
    return [(tuple(s["start"]), [tuple(seg) for seg in s["segments"]]) for s in d["strokes"]]


def stroke_d(stroke, sx, sy, s=1.0):
    """字の線を、(sx, sy) を 0,0 の位置にして s 倍した path に。"""
    (x0, y0), segs = stroke
    f = lambda x, y: f"{sx + s * x:.1f} {sy + s * y:.1f}"
    return f"M{f(x0, y0)} " + " ".join(f"C{f(*seg[0:2])} {f(*seg[2:4])} {f(*seg[4:6])}" for seg in segs)


# ---- かたむけて描く（Art の形は あとから回せないので、path を先に回す） ----
import math  # noqa: E402
import re  # noqa: E402


def tf(x, y, cx, cy, deg):
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return cx + (x - cx) * c - (y - cy) * s, cy + (x - cx) * s + (y - cy) * c


def rot_path(d, cx, cy, deg):
    """絶対座標の path（M L C Q Z だけ）を (cx, cy) のまわりに回す。"""
    def f(m):
        x, y = tf(float(m.group(1)), float(m.group(2)), cx, cy, deg)
        return f"{x:.1f} {y:.1f}"
    return re.sub(r"(-?\d+\.?\d*) (-?\d+\.?\d*)", f, d)


class Rot:
    """内がわの座標（0,0 が中心）で描いて、(ox, oy) に置いて deg 回す。a.part() の中でも外でも使える。"""

    def __init__(self, a, ox, oy, deg):
        self.a, self.ox, self.oy, self.deg = a, ox, oy, deg

    def _d(self, d):
        return rot_path(_shift_d(d, self.ox, self.oy), self.ox, self.oy, self.deg)

    def pt(self, x, y):
        return tf(x + self.ox, y + self.oy, self.ox, self.oy, self.deg)

    def sil(self, d, fill):
        self.a.sil(self._d(d), fill)

    def blob(self, d, fill, **kw):
        self.a.blob(self._d(d), fill, **kw)

    def path(self, d, **kw):
        self.a.path(self._d(d), **kw)

    def dot(self, x, y, r, fill=EYE, ry=None):
        self.a.blob(self._d(c_circ(x, y, r, ry)), fill)

    def eye(self, x, y, r=9, ry=None):
        ry = ry or r * 1.2
        self.dot(x, y, r, EYE, ry)
        self.dot(x + r * 0.32, y - ry * 0.38, r * 0.42, WHITE)
        self.dot(x - r * 0.38, y + ry * 0.38, r * 0.2, WHITE)

    def cheek(self, x, y, rx=9, ry=5.5, col="#ff9aa8"):
        self.a.blob(self._d(c_circ(x, y, rx, ry)), col, **{"fill-opacity": "0.65"})

    def smile(self, x, y, w=9, sw=5):
        self.path(f"M{x - w} {y} C{x - w / 2} {y + w * 0.75} {x + w / 2} {y + w * 0.75} {x + w} {y}", sw=sw)

    def part(self, ow=11):
        return self.a.part(ow)


def _shift_d(d, dx, dy):
    def f(m):
        return f"{float(m.group(1)) + dx:.1f} {float(m.group(2)) + dy:.1f}"
    return re.sub(r"(-?\d+\.?\d*) (-?\d+\.?\d*)", f, d)
