"""Draws the map icons, one per list, into scripts/lib/completionist_icons.luau. They are our own drawings.

A 48 x 48 picture with four levels of black per pixel: three pixels to a character. `frame` is the 64 x 64 pin around them. `--sheet file.png` also saves them all side by side."""
import math, os, sys
from PIL import Image, ImageDraw

N, S = 48, 8
AB = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+-"


class Pen:
    def __init__(s):
        s.im = Image.new("L", (N * S, N * S), 0)
        s.d = ImageDraw.Draw(s.im)

    def k(s, v): return [(x * S, y * S) for x, y in v]
    def poly(s, *p, c=1): s.d.polygon(s.k(p), fill=255 * c)
    def box(s, x0, y0, x1, y1, r=0, c=1): s.d.rounded_rectangle([x0 * S, y0 * S, x1 * S, y1 * S], r * S, fill=255 * c)
    def dot(s, x, y, r, ry=None, c=1): s.d.ellipse([(x - r) * S, (y - (ry or r)) * S, (x + r) * S, (y + (ry or r)) * S], fill=255 * c)

    def line(s, *p, w=4, c=1):
        s.d.line(s.k(p), fill=255 * c, width=int(w * S), joint="curve")
        for x, y in (p[0], p[-1]): s.dot(x, y, w / 2, c=c)

    def ring(s, x, y, r, w=4, a=0, b=360): s.d.arc([(x - r) * S, (y - r) * S, (x + r) * S, (y + r) * S], a, b, fill=255, width=int(w * S))
    def star(s, x, y, r, n=5, q=.45, c=1, t=-90): s.poly(*[(x + (r if i % 2 == 0 else r * q) * math.cos(math.radians(t + i * 180 / n)), y + (r if i % 2 == 0 else r * q) * math.sin(math.radians(t + i * 180 / n))) for i in range(2 * n)], c=c)

    def turned(s, f, a):
        o = Pen(); f(o)
        s.im.paste(255, (0, 0), o.im.rotate(a, resample=Image.BICUBIC)); s.d = ImageDraw.Draw(s.im)


def car(p, y=0):
    p.poly((11, 23 + y), (15, 13 + y), (33, 13 + y), (37, 23 + y)); p.poly((15.5, 22 + y), (18, 16.5 + y), (30, 16.5 + y), (32.5, 22 + y), c=0)
    p.box(6, 22 + y, 42, 33 + y, 3); p.box(9, 31 + y, 15, 38 + y, 2); p.box(33, 31 + y, 39, 38 + y, 2)
    p.dot(12.5, 27 + y, 2.3, c=0); p.dot(35.5, 27 + y, 2.3, c=0)

def card(p):
    p.turned(lambda q: q.box(13, 8, 33, 38, 3), 14)
    p.turned(lambda q: q.box(18, 9, 40, 41, 4), -10); o = Pen(); o.box(20, 11, 38, 39, 3)
    p.im.paste(0, (0, 0), o.im.rotate(-10)); p.d = ImageDraw.Draw(p.im); p.star(28, 25, 8)

def animal(p):
    p.dot(24, 32, 10, 8); p.dot(10, 23, 4, 5); p.dot(38, 23, 4, 5); p.dot(18, 13, 4, 5.5); p.dot(30, 13, 4, 5.5)
def fish(p): p.dot(21, 24, 15, 9); p.poly((32, 24), (43, 14), (43, 34)); p.dot(14, 21, 2, c=0)
def book(p):
    p.poly((5, 12), (22, 15), (22, 39), (5, 35)); p.poly((43, 12), (26, 15), (26, 39), (43, 35))
    for y in (20, 26): p.line((9, y - 1), (18, y + 1), w=2, c=0); p.line((39, y - 1), (30, y + 1), w=2, c=0)
def bookswap(p): p.line((8, 17), (34, 17)); p.poly((32, 9), (43, 17), (32, 25)); p.line((40, 32), (14, 32)); p.poly((16, 24), (5, 32), (16, 40))
def arcade(p): p.line((24, 12), (24, 30), w=5); p.dot(24, 11, 7); p.box(8, 29, 40, 40, 4); p.dot(34, 34, 2.4, c=0)
def base(p): p.d.pieslice([6 * S, 5 * S, 42 * S, 39 * S], 180, 360, fill=255); p.line((8, 22), (24, 38), (40, 22), w=2.5); p.line((24, 22), (24, 38), w=2.5); p.dot(24, 40, 4)
def bridge(p):
    p.box(4, 26, 44, 31); p.box(12, 9, 16, 40); p.box(32, 9, 36, 40); p.ring(24, 8, 16, 2.6, 10, 170); p.line((14, 10), (4, 25), w=2.6); p.line((34, 10), (44, 25), w=2.6)
def drone(p):
    p.box(18, 19, 30, 30, 3); p.line((12, 14), (36, 35), w=3.2); p.line((36, 14), (12, 35), w=3.2)
    for x in (11, 37):
        for y in (13, 35): p.ring(x, y, 7, 2.8)
def golf(p): p.line((20, 7), (20, 38), w=3.4); p.poly((21, 6), (39, 13), (21, 20)); p.dot(22, 39, 15, 3.5); p.dot(35, 31, 3.6)
def gym(p):
    p.box(12, 22, 36, 26)
    for x in (10, 32): p.box(x, 11, x + 6, 37, 2)
    for x in (4.5, 38.5): p.box(x, 16, x + 5, 32, 2)
def jump(p): p.poly((5, 40), (43, 40), (43, 21)); p.line((8, 27), (27, 13), w=5); p.poly((22, 6), (37, 6), (31, 20))
def plane(p): p.poly((24, 4), (27, 9), (27, 19), (44, 29), (44, 33), (27, 28), (27, 37), (32, 41), (32, 44), (24, 42), (16, 44), (16, 41), (21, 37), (21, 28), (4, 33), (4, 29), (21, 19), (21, 9))
def playlist(p): p.dot(14, 35, 7, 5.5); p.dot(35, 31, 7, 5.5); p.poly((17, 10), (42, 5), (42, 13), (17, 18)); p.line((19, 12), (19, 35)); p.line((40, 8), (40, 31))
def pool(p): p.dot(24, 24, 18); p.dot(24, 20, 8.5, c=0); p.dot(24, 17, 2.6); p.dot(24, 23, 3.2); p.dot(24, 17, 1, c=0); p.dot(24, 23, 1.3, c=0)
def race(p):
    p.line((9, 6), (9, 43), w=3.6); p.box(11, 8, 42, 30)
    for i in range(4):
        for j in range(3):
            if (i + j) % 2: p.box(13 + i * 7, 10 + j * 6.2, 20 + i * 7, 16.2 + j * 6.2, c=0)
def trial(p): p.ring(24, 27, 16, 4.5); p.box(20, 4, 28, 9, 1); p.line((24, 27), (31, 19), w=4); p.line((37, 10), (40, 13), w=4)
def target(p): p.ring(24, 24, 17, 4); p.ring(24, 24, 9.5, 3.6); p.dot(24, 24, 3)
def sit(p): p.dot(24, 10, 5.5); p.poly((18, 17), (30, 17), (32, 31), (16, 31)); p.line((18, 19), (9, 31), w=4); p.line((30, 19), (39, 31), w=4); p.line((8, 38), (34, 33), w=6); p.line((40, 38), (14, 33), w=6)
def watch(p): p.box(17, 4, 31, 44, 3); p.dot(24, 24, 14); p.dot(24, 24, 10.3, c=0); p.line((24, 17), (24, 24), (29, 27), w=3)
def bank(p):
    p.poly((24, 5), (43, 17), (5, 17)); p.box(5, 37, 43, 42)
    for x in (9, 21, 33): p.box(x, 20, x + 6, 34)
def coin(p): p.dot(24, 24, 18); p.dot(24, 24, 14.5, c=0); p.dot(24, 24, 12.5); p.star(24, 24, 9, c=0)
def flamingo(p):
    p.dot(27, 25, 11, 7); p.line((18, 24), (14, 18), (20, 13), (17, 7), (11, 9), w=4); p.poly((7, 9), (13, 6), (12, 13), (8, 15)); p.line((27, 30), (27, 44), w=2.6); p.line((31, 30), (35, 37), (27, 38), w=2.6)
def skull(p): p.dot(24, 20, 15, 14); p.box(15, 29, 33, 41, 3); p.dot(18, 21, 4.4, c=0); p.dot(30, 21, 4.4, c=0); p.poly((24, 25), (21, 30), (27, 30), c=0); p.line((21, 36), (21, 42), w=2, c=0); p.line((27, 36), (27, 42), w=2, c=0)
def hoop(p):
    p.dot(24, 24, 18); p.line((24, 6), (24, 42), w=2.4, c=0); p.line((6, 24), (42, 24), w=2.4, c=0)
    for x in (2, 46): p.d.arc([(x - 13) * S, 10 * S, (x + 13) * S, 38 * S], 0, 360, fill=0, width=int(2.4 * S))
def meteorite(p):
    p.dot(17, 31, 12); p.dot(13, 29, 3, c=0); p.dot(21, 34, 2.4, c=0); p.dot(19, 26, 1.8, c=0)
    for a, b in (((24, 18), (38, 5)), ((29, 24), (43, 13)), ((31, 31), (42, 24))): p.line(a, b, w=3.4)
def ship(p): p.poly((4, 29), (44, 29), (37, 40), (11, 40)); p.line((22, 6), (22, 28), w=3); p.poly((24, 7), (39, 25), (24, 25)); p.poly((20, 12), (20, 25), (9, 25))
def dollar(p): p.dot(24, 24, 19); p.ring(24, 18.5, 6.5, 4, 90, 330); p.d = ImageDraw.Draw(p.im); p.dot(24, 24, 15.8, c=0); p.line((30, 17), (26, 14.5), (21, 14.8), (18, 18.5), (21, 22.5), (27, 25.5), (30, 29.5), (27, 33.2), (22, 33.5), (18, 31), w=3.6); p.line((24, 11), (24, 37), w=2.8)
def smash(p): p.turned(lambda q: (q.box(21, 18, 27, 44, 2), q.box(10, 7, 38, 20, 3)), 35)
def pistol(p): p.box(5, 13, 42, 23, 2); p.poly((8, 22), (21, 22), (17, 40), (6, 40)); p.ring(23, 25, 6, 3, 0, 180); p.box(38, 10, 41, 14)
def atm(p): p.box(3, 10, 45, 34, 3); p.box(7, 14, 41, 30, 1, c=0); p.dot(24, 22, 6); p.dot(13, 22, 2.2); p.dot(35, 22, 2.2); p.box(8, 37, 40, 41, 1)
def spray(p):
    p.box(18, 18, 36, 43, 3); p.box(22, 10, 32, 17, 2); p.box(21, 27, 33, 33, c=0)
    for x, y in ((14, 12), (8, 8), (8, 13), (8, 18)): p.dot(x, y, 2)
def brush(p): p.turned(lambda q: (q.box(21, 4, 27, 25, 3), q.box(19, 25, 29, 31), q.poly((18, 32), (30, 32), (28, 40), (24, 46), (20, 40))), -40)
def mural(p): p.box(5, 8, 43, 40, 3); p.box(9, 12, 39, 36, 1, c=0); p.poly((10, 35), (19, 21), (26, 31), (31, 25), (38, 35)); p.dot(32, 18, 3)
def flask(p): p.box(17, 5, 31, 9, 1.5); p.poly((20, 8), (28, 8), (28, 20), (41, 40), (38, 43), (10, 43), (7, 40), (20, 20)); p.poly((23, 11), (25, 11), (25, 21), (30, 29), (18, 29), (23, 21), c=0); p.dot(20, 36, 2.2, c=0); p.dot(28, 34, 1.8, c=0)
def cat(p): p.poly((9, 5), (21, 13), (9, 25)); p.poly((39, 5), (27, 13), (39, 25)); p.dot(24, 26, 16, 14); p.dot(18, 24, 2.6, c=0); p.dot(30, 24, 2.6, c=0); p.poly((21.5, 30), (26.5, 30), (24, 33), c=0)
def magazine(p): p.box(10, 5, 38, 43, 2.5); p.box(14, 9, 34, 15, c=0); p.dot(24, 24, 5, c=0); p.poly((15, 38), (18, 30), (30, 30), (33, 38), c=0)
def mask(p): p.dot(20, 22, 15, 12); p.dot(20, 22, 11, 8, c=0); p.poly((15, 31), (20, 24), (25, 31)); p.line((40, 6), (40, 36), (35, 41), (28, 41), w=4)
def palette(p):
    p.dot(24, 24, 19, 16); p.dot(33, 33, 5, c=0); p.box(33, 33, 44, 43, c=0)
    for x, y in ((13, 24), (18, 15), (28, 14), (36, 20)): p.dot(x, y, 3, c=0)
def deck(p): p.turned(lambda q: (q.box(16, 3, 32, 45, 8), q.box(19, 10, 29, 13, c=0), q.box(19, 35, 29, 38, c=0)), -35)
def flag(p): p.box(5, 10, 43, 38, 2); p.line((6, 11), (42, 37), w=5, c=0)
def effigy(p): p.box(12, 5, 36, 43, 6); p.box(16, 14, 22, 18, 1, c=0); p.box(26, 14, 32, 18, 1, c=0); p.poly((24, 18), (20, 28), (28, 28), c=0); p.box(17, 32, 31, 36, 1, c=0)
def standout(p): car(p, 5); p.star(24, 9, 8)
def variant(p): pistol(p); p.star(34, 34, 9)
def weapon(p):
    p.box(4, 19, 30, 27, 1); p.box(28, 20.5, 45, 24); p.poly((4, 19), (4, 34), (11, 27)); p.poly((20, 27), (27, 27), (30, 39), (23, 39)); p.poly((12, 27), (17, 27), (15, 36), (10, 36)); p.box(12, 14, 24, 17); p.box(16, 16, 20, 20)
def key(p): p.ring(14, 24, 10, 5); p.box(22, 21.5, 44, 26.5); p.box(33, 25, 37, 33); p.box(40, 25, 44, 35)
def egg(p): p.dot(24, 28, 14.5, 15); p.dot(24, 23, 12, 17.5); p.line((11, 27), (17, 22), (24, 28), (31, 22), (37, 27), w=3, c=0)
def garage(p):
    p.poly((24, 4), (44, 17), (44, 42), (4, 42), (4, 17)); p.box(10, 20, 38, 42, c=0)
    for y in (22, 28, 34): p.box(12, y, 36, y + 3.6)
def safe(p): p.box(5, 6, 43, 39, 3); p.box(9, 38, 15, 43); p.box(33, 38, 39, 43); p.box(9, 10, 39, 35, 1, c=0); p.ring(24, 22.5, 9, 3); p.line((24, 14), (24, 31), w=2.4); p.line((15.5, 22.5), (32.5, 22.5), w=2.4)
def safeb(p): p.box(5, 6, 43, 39, 3); p.box(9, 38, 15, 43); p.box(33, 38, 39, 43); p.dot(20, 22.5, 8, c=0); p.dot(20, 22.5, 3); p.box(33, 16, 36, 29, 1, c=0)
def scoop(p):
    p.box(5, 12, 43, 38, 1.5)
    for x in (10, 17, 24, 31, 38): p.box(x - 1.3, 16, x + 1.3, 34, c=0)

ICONS = dict(arcade=arcade, base=base, book=book, bridge=bridge, drone=drone, golf=golf, gym=gym, jump=jump, knife=plane, playlist=playlist, pool=pool, race=race, range=target, sit=sit, trial=trial, watch=watch, animal=animal, fish=fish, bank=bank, bookswap=bookswap, card=card, doubloon=coin, flamingo=flamingo, gang=skull, hoop=hoop, meteorite=meteorite, ocio=ship, payday=dollar, smash=smash, stickup=pistol, towatm=atm, art=brush, drug=flask, kitty=cat, mural=mural, style=magazine, tag=spray, underwater=mask, waink=palette, deck=deck, dive=flag, kirk=effigy, standout=standout, variant=variant, vehicle=car, weapon=weapon, wyman=key, egg=egg, garage=garage, safe=safe, safeb=safeb, scoop=scoop)

# For the menu: its pages, and a few parts. The two ends of a rounded row are half a cell wide.
def near(p): p.dot(24, 18, 14); p.poly((11.5, 24), (36.5, 24), (24, 45)); p.dot(24, 18, 5.5, c=0)
def nextup(p): p.star(24, 25, 21)
def story(p):
    p.box(5, 19, 43, 42, 3); p.turned(lambda q: q.box(5, 8, 43, 16, 2), 8)
    for x in (12, 22, 32): p.poly((x, 19), (x + 5, 19), (x + 1, 25), (x - 4, 25), c=0)
def explore(p): p.ring(24, 24, 20, 4); p.poly((34, 13), (27, 28), (14, 35), (21, 20)); p.dot(24, 24, 2.6, c=0)
def discover(p): p.poly((3, 24), (13, 14), (24, 10), (35, 14), (45, 24), (35, 34), (24, 38), (13, 34)); p.dot(24, 24, 9.5, c=0); p.dot(24, 24, 5.5)
def extras(p): p.box(6, 18, 42, 43, 2); p.box(4, 12, 44, 21, 2); p.box(21.5, 12, 26.5, 43, c=0); p.ring(17, 9, 6, 3.2); p.ring(31, 9, 6, 3.2)
def more(p):
    for x in (8, 24, 40): p.dot(x, 24, 5.5)
def map_(p):
    p.poly((4, 11), (16, 6), (16, 37), (4, 42)); p.poly((18, 6), (30, 11), (30, 42), (18, 37)); p.poly((32, 11), (44, 6), (44, 37), (32, 42))
def gear(p):
    for a in range(0, 180, 45): p.turned(lambda q: q.box(19.5, 3, 28.5, 45, 2), a)
    p.dot(24, 24, 15); p.dot(24, 24, 7, c=0)
def trophy(p):
    p.ring(13, 15, 7.5, 3.4); p.ring(35, 15, 7.5, 3.4); p.box(13, 4, 35, 12); p.d.pieslice([13 * S, -4 * S, 35 * S, 29 * S], 0, 180, fill=255)
    p.box(21.5, 26, 26.5, 37); p.box(16, 33, 32, 38, 1); p.box(12, 38, 36, 44, 1.5); p.star(24, 14, 6, c=0)
def clock(p): p.dot(24, 24, 19.5); p.dot(24, 24, 15, c=0); p.line((24, 13), (24, 25), (32, 30), w=4)
def fold(p): p.line((9, 17), (24, 32), (39, 17), w=6.5)
def unfold(p): p.line((17, 9), (32, 24), (17, 39), w=6.5)
def sort(p): p.line((8, 12), (40, 12), w=6.5); p.line((8, 24), (30, 24), w=6.5); p.line((8, 36), (20, 36), w=6.5)
def search(p): p.ring(20, 20, 15, 5.5); p.line((30.5, 30.5), (41, 41), w=8)
def check(p): p.line((8, 25), (19, 36), (40, 12), w=7)
def back(p): p.poly((36, 6), (36, 42), (8, 24))
def forth(p): p.poly((12, 6), (12, 42), (40, 24))
def left(p): p.box(0, 0, 60, 48, 14)
def right(p): p.box(-12, 0, 48, 48, 14)
def corner(qx, qy): return lambda p: p.dot(48 - 48 * qx, 48 - 48 * qy, 48)
PARTS = dict(c00=corner(0, 0), c10=corner(1, 0), c01=corner(0, 1), c11=corner(1, 1), near=near, nextup=nextup, story=story, explore=explore, activities=trial, discover=discover, stunts=jump, extras=extras, more=more, map=map_, gear=gear, check=check, back=back, forth=forth, left=left, right=right, trophy=trophy, clock=clock, search=search, fold=fold, unfold=unfold, sort=sort)

def art(folder):
    """The menu's picture: every icon in white, 44 x 44 in cells of 46, two rows. On PS5 it goes under the letters (gen.py)."""
    cell, cols = 46, 44
    names = sorted(ICONS) + list(PARTS)
    sheet = Image.new("L", (2048, cell * 2 + 2), 0)
    assert len(names) <= cols * 2
    for i, name in enumerate(names):
        p = Pen(); {**ICONS, **PARTS}[name](p)
        sheet.paste(p.im.resize((44, 44), Image.LANCZOS), (i % cols * cell + 1, i // cols * cell + 1))
    white = Image.new("L", sheet.size, 255)
    Image.merge("RGBA", (white, white, white, sheet)).save(os.path.join(folder, "completionist_art.png"), optimize=True)
    with open(os.path.join(folder, "completionist_art.luau"), "w", encoding="utf8", newline="\n") as f:
        f.write("-- Where each icon is in completionist_art.png: made by tools/build_icons.py, our own drawings.\n"
                "return { w = %d, h = %d, cell = %d, cols = %d, names = {\n" % (*sheet.size, cell, cols)
                + "".join('    "%s",\n' % n for n in names) + "} }\n")


def frame(size=64, half=31, curve=15):
    """The pin around an icon, a character to a pixel: 4 x how solid it is + how dark it is, both 0 to 3."""
    s = ""
    for y in range(size):
        for x in range(size):
            dx, dy = (max(abs(v + .5 - size / 2) - half + curve, 0) for v in (x, y))
            inside = curve - math.hypot(dx, dy)  # pixels from the edge
            s += AB[round(3 * min(max(inside + .5, 0), 1)) * 4 + round(3 * (1 - min(max(inside - 2.5, 0), 1)))]
    return s


if __name__ == "__main__":
    out, pics = ['    frame = "%s",\n' % frame()], {}
    for name in sorted(ICONS):
        p = Pen(); ICONS[name](p)
        im = pics[name] = p.im.resize((N, N), Image.BOX)
        v = [round(a * 3 / 255) for a in im.tobytes()]
        out.append('    %s = "%s",\n' % (name, "".join(AB[v[i] * 16 + v[i + 1] * 4 + v[i + 2]] for i in range(0, N * N, 3))))
    here = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "scripts", "lib", "completionist_icons.luau")
    with open(here, "w", encoding="utf8", newline="\n") as f:
        f.write("-- The map icons, one per list, and the pin around them (frame): made by tools/build_icons.py, our own drawings.\nreturn {\n" + "".join(out) + "}\n")
    art(os.path.dirname(here))
    if len(sys.argv) > 2:
        W = 9
        sh = Image.new("RGB", (W * 110, 6 * 130), (190, 200, 235)); d = ImageDraw.Draw(sh)
        for i, n in enumerate(sorted(pics)):
            x, y = i % W * 110 + 8, i // W * 130 + 6
            for j, (pin, ink) in enumerate((((255, 121, 210), (30, 20, 50)), ((160, 160, 168), (84, 84, 92)))):
                z = 64 if j == 0 else 36
                t = Image.new("RGB", (64, 64), (190, 200, 235)); e = ImageDraw.Draw(t)
                e.rounded_rectangle([1, 1, 62, 62], 16, fill=ink); e.rounded_rectangle([4, 4, 59, 59], 13, fill=pin)
                t.paste(ink, (8, 8), pics[n]); sh.paste(t.resize((z, z), Image.LANCZOS), (x + j * 62 + (6 if j else 0) , y + (28 if j else 0)))
            d.text((x, y + 70), n, fill=(0, 0, 0))
        sh.save(sys.argv[2])
