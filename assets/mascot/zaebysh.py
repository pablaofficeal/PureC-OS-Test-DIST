#!/usr/bin/env python3
"""Заёбыш, маскот ядра PureC OS. Рисует спрайты 40x40, лист, анимации и общую картинку.

zaebysh.py                    всё в папку рядом со скриптом
zaebysh.py --header ФАЙЛ      спрайт паники для ядра (panic/drm/zaebysh.h)
zaebysh.py --frames ФАЙЛ      походка и kill для videod (compositor/zaebysh_art.h)
"""
import os
import sys
from PIL import Image, ImageDraw

S = 40
K = (27, 22, 48, 255)       # контур
F = (112, 92, 214, 255)     # шерсть
D = (80, 63, 166, 255)      # тень
L = (152, 134, 240, 255)    # блик
W = (245, 243, 255, 255)
B = (58, 44, 122, 255)      # мешки под глазами
P = (240, 140, 170, 255)    # нос, язык
M = (240, 236, 224, 255)    # кружка
MD = (200, 190, 172, 255)
C = (110, 66, 38, 255)      # кофе
J = (190, 132, 84, 255)     # лужа, светлее, чтоб было видно на любом фоне
R = (232, 76, 76, 255)
G = (150, 150, 165, 255)
Y = (250, 208, 90, 255)
A = (120, 200, 250, 255)


class Pic:
    def __init__(self):
        self.im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.im)

    def r(self, x, y, w, h, c):
        self.d.rectangle((x, y, x + w - 1, y + h - 1), fill=c)

    def p(self, c, *pts):
        for x, y in pts:
            if 0 <= x < S and 0 <= y < S:
                self.im.putpixel((x, y), c)

    def outline(self):
        src = self.im.copy()
        for y in range(S):
            for x in range(S):
                if src.getpixel((x, y))[3]:
                    continue
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    a, b = x + dx, y + dy
                    if 0 <= a < S and 0 <= b < S and src.getpixel((a, b))[3]:
                        self.im.putpixel((x, y), K)
                        break


TUFTS = [(10, 3), (13, 5), (16, 3), (19, 6), (22, 4), (25, 2)]


def body(q, y, wild=0):
    q.r(9, y + 1, 20, 17, F)
    q.r(8, y + 3, 22, 13, F)
    for i, (x, h) in enumerate(TUFTS):
        h += wild if i % 2 == 0 else wild // 2
        lean = -1 if i < 3 else 1
        q.r(x, y - 1, 3, 2, F)
        for k in range(h):
            q.p(F, (x + 1 + (lean if k > 1 else 0) + (lean if k > 4 else 0), y - 2 - k))
            if k < 2:
                q.p(F, (x + 1 + lean, y - 2 - k))
    q.p(F, (7, y + 6), (7, y + 11), (30, y + 5), (30, y + 10))
    q.r(9, y + 16, 20, 2, D)
    q.r(27, y + 4, 2, 12, D)
    q.p(D, (12, y + 14), (13, y + 15), (24, y + 14), (23, y + 15), (29, y + 8))
    q.p(L, (10, y + 2), (11, y + 1), (12, y + 1), (9, y + 4), (9, y + 5), (18, y + 1))


def feet(q, y, a=0, b=0):
    q.r(11, y - a, 5, 3, D)
    q.r(22, y - b, 5, 3, D)
    q.r(10, y + 2 - a, 6, 1, F)
    q.r(22, y + 2 - b, 6, 1, F)


def eye(q, x, y, lid, look=(0, 0), twitch=False):
    """Глаз 6x6, lid: сколько строк закрыто веком."""
    q.r(x, y, 6, 6, W)
    q.r(x + 2 + look[0], y + 2 + look[1], 2, 3, K)
    if lid:
        q.r(x, y, 6, lid, D)
        q.r(x, y + lid - 1, 6, 1, K)
    if twitch:
        q.p(R, (x + 5, y + 4), (x + 4, y + 5))
    q.r(x, y + 6, 6, 1, B)
    q.r(x + 1, y + 7, 4, 1, B)


def mug(q, x, y, steam=0):
    q.r(x, y, 6, 7, M)
    q.r(x + 5, y, 1, 7, MD)
    q.r(x + 1, y, 4, 1, C)
    q.p(M, (x + 6, y + 1), (x + 7, y + 2), (x + 7, y + 3), (x + 7, y + 4), (x + 6, y + 5))
    q.p(R, (x + 2, y + 3), (x + 2, y + 4), (x + 3, y + 3), (x + 3, y + 5))


def steam(q, x, y, n):
    for k in range(4):
        q.p(G, (x + (k + n) % 2, y - k))


def boot(n):
    q = Pic()
    tw = n in (3, 5)
    y = 13
    body(q, y)
    feet(q, 31)
    q.r(5, y + 9, 4, 3, F)
    q.r(28, y + 10, 4, 3, F)
    mug(q, 31, y + 5)
    q.outline()
    eye(q, 11, y + 4, 2)
    eye(q, 21, y + 4, 4 if tw else 3, twitch=True)
    q.r(16, y + 13, 5, 1, K)
    q.p(K, (15, y + 12), (21, y + 12), (22, y + 11))
    if tw:
        q.p(Y, (28, y + 2), (29, y + 1), (30, y + 3))
    steam(q, 33, y + 3, n)
    return q.im


def walk(n, side):
    """Идёт с кофе. side: 1 вправо, -1 влево. Не зеркалим, а то задёргается не тот глаз."""
    q = Pic()
    y = 13 - n % 2
    body(q, y)
    feet(q, 31, 2 if n == 1 else 0, 2 if n == 3 else 0)
    q.r(5, y + 9 + (n == 1) - (n == 3), 4, 3, F)
    q.r(28, y + 10, 4, 3, F)
    mug(q, 31, y + 5)
    q.outline()
    eye(q, 11, y + 4, 1, (side, 0))
    eye(q, 21, y + 4, 2, (side, 0), True)
    q.r(16, y + 13, 5, 1, K)
    steam(q, 33 - side * (n % 2), y + 3, n)
    return q.im


def sip(n):
    q = Pic()
    y = 13
    body(q, y)
    feet(q, 31)
    q.r(5, y + 9, 4, 3, F)
    q.r(25, y + 13, 6, 3, F)
    q.outline()
    eye(q, 11, y + 4, 3)
    eye(q, 21, y + 4, 4 if n else 3, twitch=True)
    mug(q, 17, y + 10)
    for k in range(7):
        q.p(K, (16, y + 10 + k))
    q.r(17, y + 17, 6, 1, K)
    return q.im


def order(n):
    """Палец вверх, рот открыт: зачитывает приговор."""
    q = Pic()
    y = 13
    body(q, y)
    feet(q, 31)
    q.r(4, y + 5, 4, 7, F)
    q.r(3, y + 2, 4, 4, F)
    q.r(4, y - 2, 2, 4, F)
    q.r(28, y + 10, 4, 3, F)
    mug(q, 31, y + 5)
    q.outline()
    eye(q, 11, y + 4, 2)
    eye(q, 21, y + 4, 3, twitch=True)
    q.r(16, y + 12, 5, 2 + n, K)
    q.r(17, y + 12 + n, 3, 1, P)
    steam(q, 33, y + 3, n)
    return q.im


def ok(n):
    q = Pic()
    y = 13 - (n % 4 == 1)
    body(q, y)
    feet(q, 31)
    q.r(5, y + 10, 4, 3, F)
    q.r(29, y + 8, 4, 3, F)
    q.r(31, y + 4, 5, 5, F)
    q.r(32, y + 1, 2, 4, F)
    q.outline()
    q.p(D, (34, y + 5), (35, y + 5), (34, y + 7), (35, y + 7))
    eye(q, 11, y + 4, 1)
    eye(q, 21, y + 4, 3 if n == 5 else 2, twitch=True)
    q.r(14, y + 12, 9, 1, K)
    q.r(15, y + 13, 7, 1, W)
    q.r(16, y + 14, 5, 1, K)
    return q.im


def busy(n):
    q = Pic()
    y = 13 + n % 2
    body(q, y, 2)
    feet(q, y + 18, n % 2, 1 - n % 2)
    up = n % 2
    q.r(4, y + 5 + 3 * up, 5, 3, F)
    q.r(29, y + 8 - 3 * up, 5, 3, F)
    q.outline()
    eye(q, 11, y + 4, 0, (-1 + 2 * up, 0))
    eye(q, 21, y + 4, 2 * up, (-1 + 2 * up, 0), True)
    q.r(16, y + 12, 5, 4, K)
    q.r(17, y + 14, 3, 1, P)
    q.p(A, (6, y + 1 + n % 3), (6, y + 2 + n % 3), (32, y + n % 3), (32, y + 1 + n % 3))
    for x, o in ((5, 0), (33, 2), (19, 1)):
        h = 5 - (n + o) % 4
        q.r(x, h, 3, 2, G)
        q.p(G, (x + 1, h - 1), (x - 1, h + 3))
    return q.im


def panic(n):
    """Рухнул набок: тушка повёрнута, рядом разлитый кофе."""
    q = Pic()
    y = 13
    body(q, y, 1)
    feet(q, 31)
    q.r(5, y + 5, 4, 3, F)
    q.r(29, y + 12, 4, 3, F)
    q.outline()
    for x in (11, 21):
        q.r(x, y + 10, 6, 1, B)
        for k in range(5):
            q.p(K, (x + k, y + 4 + k), (x + 4 - k, y + 4 + k))
            q.p(K, (x + 1 + k, y + 4 + k), (x + 5 - k, y + 4 + k))
    q.r(15, y + 13, 8, 1, K)
    q.r(18, y + 14, 3, 2, P)
    fallen = q.im.rotate(-90)
    box = fallen.getbbox()
    fallen = fallen.crop(box)
    q = Pic()
    q.im.paste(fallen, (1, 37 - fallen.height), fallen)
    q.d = ImageDraw.Draw(q.im)
    q.r(29, 37, 10, 1, J)
    q.r(26, 38, 11, 1, J)
    for k, (x, t) in enumerate(((10, 7), (17, 4), (24, 7))):
        c = Y if (k + n) % 3 else W
        q.p(c, (x, t), (x - 1, t), (x + 1, t), (x, t - 1), (x, t + 1))
    return q.im


def off(n):
    q = Pic()
    y = 14 + (n // 3) % 2
    body(q, y)
    feet(q, 32)
    q.r(6, y + 11, 4, 3, F)
    q.r(28, y + 11, 4, 3, F)
    q.outline()
    for x in (11, 21):
        q.r(x, y + 8, 6, 1, K)
        q.p(K, (x, y + 7), (x + 5, y + 7))
        q.r(x + 1, y + 10, 4, 1, B)
    q.r(17, y + 13, 3, 2, K)
    q.p(A, (20, y + 14), (20, y + 15))
    for i in range(1 + (n // 2) % 3):
        x, t = 28 + i * 4, 11 - i * 5
        q.r(x, t, 4, 1, W)
        q.p(W, (x + 2, t + 1), (x + 1, t + 2))
        q.r(x, t + 3, 4, 1, W)
    return q.im


POSES = [("boot", boot, 8, 160), ("ok", ok, 8, 160), ("busy", busy, 4, 90),
         ("panic", panic, 3, 220), ("off", off, 6, 260)]


def main():
    here = os.path.dirname(os.path.abspath(__file__))
    sheet = Image.new("RGBA", (S * 8, S * len(POSES)), (0, 0, 0, 0))
    for row, (name, draw, count, ms) in enumerate(POSES):
        frames = [draw(n) for n in range(count)]
        for i, f in enumerate(frames):
            sheet.paste(f, (i * S, row * S))
        frames[0].save(os.path.join(here, "zaebysh-%s.png" % name))
        big = [f.resize((S * 8, S * 8), Image.NEAREST) for f in frames]
        big[0].save(os.path.join(here, "zaebysh-%s.gif" % name), save_all=True,
                    append_images=big[1:], duration=ms, loop=0, disposal=2)
    sheet.save(os.path.join(here, "zaebysh-sheet.png"))
    side = S * 8
    group = Image.new("RGBA", (side * len(POSES), side + 20), (30, 30, 46, 255))
    for i, (name, draw, count, ms) in enumerate(POSES):
        f = draw(4 if name == "off" else 0).resize((side, side), Image.NEAREST)
        group.paste(f, (i * side, 10), f)
    group.save(os.path.join(here, "zaebysh-all.png"))


def header(path):
    names = {K: "K", F: "F", D: "D", L: "L", W: "W", B: "B", P: "P", C: "C", J: "J", Y: "Y"}
    im = panic(0)
    top, bottom = im.getbbox()[1], im.getbbox()[3]
    rows = []
    used = set()
    for y in range(top, bottom):
        row = ""
        for x in range(S):
            px = im.getpixel((x, y))
            row += names[px] if px[3] else "."
        used |= set(row)
        rows.append(row)
    out = ["#pragma once", "#include <stdint.h>", "",
           "/* Дохлый Заёбыш для экрана паники. Руками не править, рисует",
           " * assets/mascot/zaebysh.py --header из PureC-OS-Test-DIST",
           " */",
           "#define ZAEBYSH_W %d" % S, "#define ZAEBYSH_H %d" % len(rows), "",
           "static inline uint32_t zaebysh_color(char c)", "{", "  switch (c)", "  {"]
    for color, name in names.items():
        if name in used:
            out.append("  case '%s': return 0x%02X%02X%02X;" % ((name,) + color[:3]))
    out += ["  default: return 0;", "  }", "}", "",
            "static const char zaebysh_rows[ZAEBYSH_H][ZAEBYSH_W + 1] = {"]
    out += ['    "%s",' % r for r in rows] + ["};"]
    with open(path, "w") as fh:
        fh.write("\n".join(out) + "\n")


ALL = {K: "K", F: "F", D: "D", L: "L", W: "W", B: "B", P: "P", M: "M", MD: "m", C: "C", R: "R", G: "G", Y: "Y"}


def frames(path):
    poses = [("ZAEBYSH_RIGHT", [walk(n, 1) for n in range(4)]), ("ZAEBYSH_LEFT", [walk(n, -1) for n in range(4)]),
             ("ZAEBYSH_SIP", [sip(n) for n in range(2)]), ("ZAEBYSH_ORDER", [order(n) for n in range(2)])]
    out = ["#pragma once", "#include <stdint.h>", "",
           "/* Кадры Заёбыша. Руками не править, рисует assets/mascot/zaebysh.py --frames */",
           "#define ZAEBYSH_SIZE %d" % S, ""]
    art, at = [], 0
    for name, ims in poses:
        out.append("#define %s %d" % (name, at))
        for im in ims:
            rows = ["".join(ALL[px] if px[3] else "." for px in (im.getpixel((x, y)) for x in range(S)))
                    for y in range(S)]
            art.append("    {\n" + "".join('        "%s",\n' % r for r in rows) + "    },")
            at += 1
    out += ["", "static inline uint32_t zaebysh_color(char c)", "{", "    switch (c) {"]
    out += ["    case '%s': return 0x%02X%02X%02X;" % ((n,) + c[:3]) for c, n in ALL.items()]
    out += ["    default: return 0;", "    }", "}", "",
            "static const char *const zaebysh_art[%d][ZAEBYSH_SIZE] = {" % at] + art + ["};"]
    with open(path, "w") as fh:
        fh.write("\n".join(out) + "\n")


if __name__ == "__main__":
    if len(sys.argv) == 3 and sys.argv[1] == "--frames":
        frames(sys.argv[2])
    elif len(sys.argv) == 3 and sys.argv[1] == "--header":
        header(sys.argv[2])
    else:
        main()
