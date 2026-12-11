"""Bellwater's newer catch: rays, eels, sharks, a sea snake and more, flat-shaded like the first eight fish.

Every model faces +x (head) with its tail toward -x, back up (+y) and its flank toward +z, so the game can lay any of
them on its side the same way. Run: python3 tools/sea_life.py
"""
import sys
from math import cos, sin, pi, atan2
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
from model_bay import Model, unit, cross, sub  # noqa: E402


def lerp(a, b, t):
    return a + (b - a) * t


class Body:
    """A lofted fish body: rings of (x, centre height, half height, half width) and a colour band per angle."""

    def __init__(self, m, profile, back, flank, belly, sides=14, bend=None):
        self.m, self.profile = m, profile
        self.bend = bend or (lambda x: 0.0)
        self.back, self.flank, self.belly = back, flank, belly
        self.sides = sides

    def vertex(self, row, j):
        x, offset, h, w = row
        a = 2 * pi * j / self.sides
        return x, offset + h * cos(a), w * sin(a) + self.bend(x)

    def build(self, pattern=None, variation=.03):
        rows = self.profile
        for i in range(len(rows) - 1):
            a, b = rows[i], rows[i + 1]
            for j in range(self.sides):
                pts = [self.vertex(a, j), self.vertex(a, j + 1), self.vertex(b, j + 1), self.vertex(b, j)]
                t = 2 * pi * (j + .5) / self.sides
                pigment = self.back if cos(t) > .55 else self.belly if cos(t) < -.5 else self.flank
                if pattern:
                    pigment = pattern((a[0] + b[0]) / 2, cos(t), pigment)
                mid = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, self.bend((a[0] + b[0]) / 2))
                self.m.polygon(pts, pigment, sub(pts[0], mid), variation)
        for row, facing in [(rows[0], -1), (rows[-1], 1)]:
            self.m.polygon([self.vertex(row, j) for j in range(self.sides)], self.flank, (facing, 0, 0))

    def at(self, x, fraction, side):
        """A point on the skin: fraction 1 is the top, -1 the belly; side is +1 or -1."""
        rows = self.profile
        a, b = next(((a, b) for a, b in zip(rows, rows[1:]) if a[0] <= x <= b[0]), (rows[-2], rows[-1]))
        t = (x - a[0]) / ((b[0] - a[0]) or 1)
        offset, h, w = [lerp(a[k], b[k], t) for k in (1, 2, 3)]
        return x, offset + fraction * h, side * (w * max(0, 1 - fraction ** 2) ** .5 + .004) + self.bend(x)


def fin(m, outline, root, hue, z=0.0, facing=(0, .03, 1)):
    """A thin fin fanned from its root, like the first eight fish's."""
    shape = [(x, y, z) for x, y in outline]
    for a, b in zip(shape, shape[1:]):
        m.polygon([(root[0], root[1], z + .012), a, b], hue, facing, .08)


def side_fin(m, base, tip, back, hue, side):
    m.polygon([base, tip, back], hue, (0, 0, side), .06)


def eyes(m, body, x, fraction, r, iris='e9d1a0', pupil='1d3139'):
    for s in (-1, 1):
        p = body.at(x, fraction, s)
        m.egg(p, (r * 1.25, r * 1.2, .022), iris, 8)
        m.egg((p[0] + .006, p[1], p[2] + s * .016), (r * .75, r * .8, .015), pupil, 8)


def spots(m, body, places, color, size):
    for s in (-1, 1):
        for x, f in places:
            m.egg(body.at(x, f, s), (size, size * .8, .01), color, 6)


def ray():
    # A thornback ray, built standing on its edge (disc in the x-y plane) so it lies flat wherever fish lie on their side.
    m = Model()
    rim = []
    for i in range(24):
        a = 2 * pi * i / 24
        # A rounded diamond: pointed snout at +x, wing tips above and below, a short trailing edge at -x.
        r = .62 * (1 - .28 * abs(sin(2 * a)) ** 1.4)
        x = .08 + r * cos(a) * (1.05 if cos(a) > 0 else .62)
        y = r * sin(a) * 1.08
        rim.append((x, y))
    top, under = 'a17d55', 'efe3cc'
    for k, (shade, z) in enumerate([(top, .07), (under, -.07)]):
        centre = (.06, 0, z * 1.6)
        for a, b in zip(rim, rim[1:] + rim[:1]):
            m.polygon([centre, (a[0], a[1], z * .15), (b[0], b[1], z * .15)], shade, (0, 0, 1 if k == 0 else -1), .05)
    # Mottling and thorns down the back.
    for i in range(16):
        a = i * 2.4
        r = .14 + .33 * ((i * 37) % 11) / 11
        m.egg((.06 + r * cos(a) * .9, r * sin(a), .105), (.04, .035, .012), '6d5138' if i % 3 else 'd8c08a', 6)
    for i in range(7):
        x = .30 - i * .17
        m.egg((x, 0, .12), (.022, .022, .03), 'e8d6a5', 5)
    # A long thin tail with two small fins.
    m.limb((-.22, 0, .02), (-1.20, 0, .01), .05, .012, '8a6845', 6)
    for x in (-.78, -.98):
        fin(m, [(x - .05, .015), (x - .02, .085), (x + .05, .015)], (x, .01), '8a6845', .02)
    m.egg((.42, .12, .12), (.05, .04, .03), 'e9d1a0', 8)
    m.egg((.42, -.12, .12), (.05, .04, .03), 'e9d1a0', 8)
    m.egg((.43, .12, .145), (.028, .025, .012), '1d3139', 6)
    m.egg((.43, -.12, .145), (.028, .025, .012), '1d3139', 6)
    m.save('ray')


def conger():
    m = Model()
    rows = [(-1.25, 0, .012, .01)] + [(x, 0, .075 + .05 * (1 - abs(x + .1) / 1.2), .06 + .035 * (1 - abs(x + .1) / 1.2)) for x in [-1.1, -.8, -.45, -.1, .25, .55]] + [(.78, -.005, .07, .058), (.92, -.01, .04, .035)]
    bend = lambda x: .09 * sin(x * 3.2)
    body = Body(m, rows, '3b4a55', '6c7c86', 'd9d7cb', 12, bend)
    body.build()
    # One long fin ribbon along the back and belly, joined round the tail.
    for sign in (1, -1):
        pts = [(x, sign * (body.at(x, 1, 1)[1] * sign + .055 + .02 * sin(x * 9)), bend(x)) for x in [i / 10 for i in range(-12, 4)]]
        for a, b in zip(pts, pts[1:]):
            base_a = (a[0], body.at(a[0], sign, 1)[1], a[2])
            base_b = (b[0], body.at(b[0], sign, 1)[1], b[2])
            m.polygon([base_a, a, b, base_b], '546570', (0, 0, 1), .05)
    eyes(m, body, .72, .35, .03)
    for s in (-1, 1):
        p = body.at(.5, -.1, s)
        side_fin(m, p, (p[0] - .08, p[1] - .05, p[2] + s * .1), (p[0] - .13, p[1] + .02, p[2] + s * .02), '7f8f97', s)
    m.save('conger')


def shark(name, length, palette, hammer=False, spotted=False):
    back, flank, belly, fin_hue = palette
    m = Model()
    L = length
    rows = [(-.62 * L, .02, .03, .025), (-.5 * L, .01, .06, .05), (-.3 * L, 0, .11, .09), (-.05 * L, .01, .155, .13),
            (.15 * L, .015, .16, .135), (.32 * L, .0, .13, .11), (.43 * L, -.015, .085, .08), (.5 * L, -.03, .03, .035)]
    body = Body(m, rows, back, flank, belly, 14)

    def pattern(x, up, pigment):
        return pigment
    body.build(pattern)
    if spotted:
        spots(m, body, [((-.45 + .07 * k) * L, (.75, .35, -.05)[k % 3]) for k in range(14)], '5e4c38', .022)
    # Tall first dorsal, small second, a long upper tail lobe and a short lower one.
    d = .05 * L
    fin(m, [(-.02 * L, body.at(-.02 * L, 1, 1)[1] - .01), (.06 * L, .17 + .1 * L), (.14 * L, body.at(.14 * L, 1, 1)[1] - .01)], (d, .08), fin_hue)
    fin(m, [(-.36 * L, .07), (-.31 * L, .07 + .05 * L), (-.27 * L, .08)], (-.31 * L, .06), fin_hue)
    fin(m, [(-.58 * L, .03), (-.86 * L, .16 + .07 * L), (-.80 * L, .06), (-.70 * L, -.05), (-.58 * L, -.02)], (-.56 * L, .01), fin_hue)
    fin(m, [(-.62 * L, -.02), (-.74 * L, -.09 - .03 * L), (-.6 * L, -.04)], (-.58 * L, -.02), fin_hue)
    for s in (-1, 1):
        base = body.at(.16 * L, -.45, s)
        side_fin(m, base, (base[0] - .28 * L * (1.3 if name == 'blue_shark' else 1), base[1] - .12, base[2] + s * .26 * L), (base[0] - .12 * L, base[1], base[2]), fin_hue, s)
        base = body.at(-.25 * L, -.6, s)
        side_fin(m, base, (base[0] - .08 * L, base[1] - .06, base[2] + s * .06), (base[0] - .05 * L, base[1], base[2]), fin_hue, s)
        # Gill slits.
        for k in range(5):
            x = (.27 - .025 * k) * L
            m.limb(body.at(x, .35, s), body.at(x - .01, -.25, s), .006, .006, '2c3940', 4)
    if hammer:
        # The wide flat head (cephalofoil) with an eye on each tip.
        x0 = .46 * L
        wing = .34 * L
        m.box((x0, -.02, 0), (.10 * L, .05, wing * 2), back)
        m.box((x0 - .005, -.045, 0), (.09 * L, .02, wing * 2 - .02), belly)
        for s in (-1, 1):
            m.egg((x0, -.02, s * wing), (.03, .035, .03), 'e8d6a5', 8)
            m.egg((x0 + .005, -.02, s * (wing + .018)), (.02, .022, .012), '161f25', 6)
    else:
        eyes(m, body, .42 * L, .25, .028, 'c9d2c9', '161f25')
        # A pale curved mouth underneath.
        for s in (-1, 1):
            m.limb(body.at(.44 * L, -.7, s), body.at(.40 * L, -.85, s * .3), .008, .008, 'f2e6d0', 4)
    m.save(name)


def gurnard():
    m = Model()
    rows = [(-.62, 0, .035, .03), (-.45, .01, .08, .065), (-.15, .03, .15, .13), (.15, .04, .2, .17), (.36, .03, .18, .17), (.48, -.01, .1, .11)]
    body = Body(m, rows, 'b33f32', 'dd6c4e', 'f4d2b3')
    body.build()
    fin(m, [(-.6, .02), (-.85, .17), (-.78, .0), (-.86, -.15), (-.6, -.02)], (-.58, .0), 'c5553f')
    fin(m, [(-.05, .15), (.0, .36), (.06, .26), (.11, .40), (.17, .27), (.24, .34), (.28, .2)], (.1, .17), 'e07d5c')
    fin(m, [(-.45, .07), (-.40, .18), (-.20, .2), (-.05, .16)], (-.25, .1), 'd06a4f')
    # The great fan pectorals, olive with a blue edge, and the three finger rays beneath.
    for s in (-1, 1):
        root = body.at(.18, -.25, s)
        tips = [(.0, -.28), (-.18, -.20), (-.30, -.05), (-.28, .10)]
        for (ax, ay), (bx, by) in zip(tips, tips[1:]):
            m.polygon([root, (root[0] + ax, root[1] + ay, root[2] + s * .11), (root[0] + bx, root[1] + by, root[2] + s * .11)], '7d8a5a', (0, 0, s), .05)
        m.limb((root[0] - .25, root[1] - .02, root[2] + s * .113), (root[0] - .3, root[1] + .1, root[2] + s * .113), .012, .012, '5ea3c4', 4)
        for k in range(3):
            m.limb(body.at(.33 - .04 * k, -.8, s), (.36 - .05 * k, -.24, s * .12), .01, .008, 'e7a585', 4)
    eyes(m, body, .36, .5, .042)
    m.save('gurnard')


def dory():
    m = Model()
    rows = [(-.42, 0, .06, .03), (-.3, .0, .22, .055), (-.08, .0, .36, .075), (.16, .0, .37, .075), (.34, -.02, .24, .065), (.44, -.04, .09, .045)]
    body = Body(m, rows, '7d7a55', 'b9ad78', 'd9d3b0')
    body.build()
    fin(m, [(-.42, .03), (-.62, .17), (-.6, -.17), (-.42, -.03)], (-.40, 0), '8d8459')
    # Long dorsal spines trailing filaments, and a spiny anal fin.
    for k in range(7):
        x = .26 - k * .06
        top = body.at(x, 1, 1)[1]
        m.limb((x, top - .02, 0), (x - .08, top + .42 - .03 * k, 0), .012, .004, '6f6b4b', 4)
        m.polygon([(x, top - .01, 0), (x - .08, top + .4 - .03 * k, 0), (x - .06, top - .01, 0)], 'a59d6d', (0, 0, 1), .05)
    fin(m, [(-.32, -.2), (-.3, -.36), (-.12, -.42), (.06, -.34)], (-.12, -.3), 'a59d6d')
    for s in (-1, 1):
        # The black thumbprint spot with its pale ring.
        p = body.at(.02, .05, s)
        m.egg(p, (.085, .085, .012), 'e9d9a2', 10)
        m.egg((p[0], p[1], p[2] + s * .006), (.06, .06, .012), '23241f', 10)
        m.limb(body.at(.42, -.25, s), body.at(.46, -.05, s), .015, .015, '8f8560', 4)
    eyes(m, body, .34, .4, .045)
    m.save('dory')


def cod():
    m = Model()
    rows = [(-.68, 0, .03, .03), (-.55, .0, .08, .06), (-.28, .02, .17, .13), (.05, .02, .23, .18), (.32, .01, .2, .16), (.52, -.01, .13, .12), (.62, -.03, .07, .06)]
    body = Body(m, rows, '6f6a44', 'a49c6a', 'ece2c4')

    def mottle(x, up, pigment):
        if up > -.2 and int(x * 31 + up * 5) % 4 == 0:
            return '847a4c'
        return pigment
    body.build(mottle)
    fin(m, [(-.66, .02), (-.86, .19), (-.88, -.17), (-.66, -.02)], (-.64, 0), '7d754d')
    for x0, x1, h in [(.25, .02, .17), (-.03, -.27, .14), (-.31, -.52, .1)]:
        fin(m, [(x0, body.at(x0, 1, 1)[1] - .01), ((x0 + x1) / 2 + .03, body.at((x0 + x1) / 2, 1, 1)[1] + h), (x1, body.at(x1, 1, 1)[1] - .01)], ((x0 + x1) / 2, body.at((x0 + x1) / 2, 1, 1)[1] - .04), '857c50')
    for x0, x1 in [(.0, -.26), (-.3, -.52)]:
        fin(m, [(x0, body.at(x0, -1, 1)[1] + .01), ((x0 + x1) / 2, body.at((x0 + x1) / 2, -1, 1)[1] - .1), (x1, body.at(x1, -1, 1)[1] + .01)], ((x0 + x1) / 2, body.at((x0 + x1) / 2, -1, 1)[1] + .04), '9a9064')
    for s in (-1, 1):
        # The pale lateral line, a pectoral fin and the chin barbel.
        m.limb(body.at(.45, .45, s), body.at(-.55, .15, s), .008, .006, 'efe6c8', 4)
        b = body.at(.32, -.2, s)
        side_fin(m, b, (b[0] - .2, b[1] - .07, b[2] + s * .09), (b[0] - .12, b[1] + .04, b[2]), '8f8657', s)
    m.limb((.58, -.09, 0), (.55, -.17, 0), .008, .005, 'd8c99a', 4)
    eyes(m, body, .5, .45, .04)
    m.save('cod')


def monkfish():
    m = Model()
    # A huge flat head and a tapering tail; wider than tall.
    rows = [(-.7, 0, .03, .04), (-.55, .0, .06, .08), (-.3, .0, .1, .16), (-.05, .0, .13, .3), (.2, .0, .15, .38), (.42, .0, .13, .36), (.55, -.01, .07, .26)]
    body = Body(m, rows, '6b5442', '8c7055', 'd9c3a5', 16)

    def mottle(x, up, pigment):
        return '574333' if up > 0 and int(x * 17 + up * 9) % 3 == 0 else pigment
    body.build(mottle)
    fin(m, [(-.68, .02), (-.9, .15), (-.92, -.14), (-.68, -.02)], (-.66, 0), '5e4a3a')
    fin(m, [(-.25, .09), (-.2, .25), (-.05, .14)], (-.15, .1), '6c5644')
    # A wide mouth lined with teeth, and the fishing lure on the head.
    for s in (-1, 1):
        for k in range(7):
            z = s * (.04 + .045 * k)
            m.limb((.55, -.02, z), (.57, .03, z * .98), .007, .002, 'f2ead2', 4)
        m.polygon([(-.05, -.02, s * .28), (-.25, -.08, s * .48), (.12, -.05, s * .44)], '7a604a', (0, -.2, s), .05)
        m.egg((.32, .13, s * .12), (.035, .03, .03), 'e9d1a0', 8)
        m.egg((.335, .15, s * .13), (.02, .018, .012), '1d3139', 6)
        # A fringe of skin flaps round the jaw.
        for k in range(5):
            p = body.at(.2 - .12 * k, -.1, s)
            m.polygon([p, (p[0] - .04, p[1] - .02, p[2] + s * .05), (p[0] + .02, p[1] - .03, p[2] + s * .04)], 'a4876a', (0, 0, s), .05)
    m.limb((.45, .13, 0), (.62, .42, 0), .009, .006, '6b5442', 4)
    m.egg((.63, .44, 0), (.035, .035, .035), 'f6e3a3', 8)
    m.save('monkfish')


def sea_snake():
    m = Model()
    n = 30
    pts = []
    for i in range(n + 1):
        t = i / n
        x = lerp(-1.05, .95, t)
        pts.append((x, 0, .2 * sin(t * 2 * pi * 1.15 + .4) * (.4 + .6 * t)))
    for i in range(n):
        a, b = pts[i], pts[i + 1]
        t = i / n
        ra = .028 + .05 * sin(pi * min(1, t * 1.25)) if t > .05 else .045
        rb = .028 + .05 * sin(pi * min(1, (i + 1) / n * 1.25))
        color = '22262b' if (i // 2) % 2 == 0 else 'b7cfd2'
        if i < 2:
            # A flat paddle tail, banded like the rest.
            m.polygon([(a[0], .11, a[2]), (b[0], .06, b[2]), (b[0], -.06, b[2]), (a[0], -.1, a[2])], color, (0, 0, 1), .03)
        m.limb(a, b, ra, rb, color, 8)
    head = pts[-1]
    m.egg((head[0] + .04, 0, head[2]), (.08, .045, .05), '22262b', 10)
    for s in (-1, 1):
        m.egg((head[0] + .07, .02, head[2] + s * .035), (.012, .012, .01), 'd9c26f', 6)
    m.limb((head[0] + .11, -.01, head[2]), (head[0] + .16, -.012, head[2] + .015), .004, .002, 'c45045', 3)
    m.save('sea_snake')


def octopus():
    m = Model()
    # Mantle behind the head, eyes on the head, arms curling forward.
    mantle = Body(m, [(-.6, .03, .03, .03), (-.55, .04, .12, .11), (-.42, .05, .2, .18), (-.25, .04, .21, .19), (-.1, .02, .15, .15), (.02, .0, .12, .13)], 'b04f39', 'c9664a', 'e59a7c', 14)

    def freckles(x, up, pigment):
        return 'df8a63' if int(x * 29 + up * 7) % 4 == 0 else pigment
    mantle.build(freckles)
    for s in (-1, 1):
        m.egg((-.02, .1, s * .1), (.045, .04, .035), 'efd6a0', 8)
        m.limb((-.0, .1, s * .128), (.01, .1, s * .13), .022, .006, '2b1d18', 4)
    for k in range(8):
        a = (k - 3.5) / 3.5
        start = (.05, -.02, a * .1)
        p = start
        heading = a * .9
        r = .045
        for j in range(8):
            heading += .14 * (1 if k % 2 else -1) * (1 + j * .1)
            nxt = (p[0] + .09 * cos(heading), p[1] - .01 * sin(j + k), p[2] + .09 * sin(heading))
            m.limb(p, nxt, r, r * .85, 'c45c42' if j % 2 else 'b65038', 7)
            if j % 2 == 0:
                m.egg((nxt[0], nxt[1] - r * .6, nxt[2]), (r * .5, r * .3, r * .5), 'f1c0a0', 6)
            p = nxt
            r *= .82
    m.save('octopus')


def sunfish():
    m = Model()
    rows = [(-.6, 0, .42, .07), (-.5, .0, .56, .1), (-.2, .0, .64, .13), (.18, .0, .6, .14), (.42, .0, .44, .12), (.58, .0, .2, .08), (.63, .0, .08, .05)]
    body = Body(m, rows, '7d8b92', 'b3bfc2', 'dfe4e0', 16)

    def mottle(x, up, pigment):
        return 'cfd7d6' if int(x * 13 + up * 11) % 5 == 0 else pigment
    body.build(mottle)
    # The tall dorsal and anal fins and the scalloped clavus where a tail would be.
    fin(m, [(-.42, .5), (-.56, 1.0), (-.32, .95), (-.18, .56)], (-.3, .45), '6f7d84')
    fin(m, [(-.42, -.5), (-.56, -1.0), (-.32, -.95), (-.18, -.56)], (-.3, -.45), '6f7d84')
    rim = [(-.6 - .12 * (1 + .25 * cos(k * 1.9)) * cos(a), .44 * sin(a)) for k, a in enumerate([pi / 2 + pi * i / 10 for i in range(11)])]
    fin(m, rim, (-.56, 0), '8a979c')
    for s in (-1, 1):
        b = body.at(.25, .05, s)
        side_fin(m, b, (b[0] - .05, b[1] + .1, b[2] + s * .05), (b[0] - .04, b[1] - .02, b[2]), '8a979c', s)
        m.egg(body.at(.62, -.1, s * .3), (.03, .03, .03), 'd4d9d5', 6)
    eyes(m, body, .46, .25, .05)
    m.save('sunfish')


def tuna():
    """A giant bluefin: a deep torpedo, steel-blue back over silver, short pectorals, a yellow anal fin, rows of
    yellow black-edged finlets to a crescent tail, and keels on the slim tail stalk (references: NOAA, FLMNH)."""
    m = Model()
    rows = [(-1.55, 0, .05, .045), (-1.38, 0, .11, .09), (-1.05, .0, .28, .2), (-.55, .01, .45, .32), (-.05, .02, .52, .37),
            (.45, .01, .47, .34), (.9, -.01, .33, .25), (1.18, -.03, .17, .14), (1.3, -.05, .05, .05)]
    body = Body(m, rows, '1d2f4d', '8ea2b4', 'eef0ea', 16)

    def shine(x, up, pigment):
        # A steel-blue band below the back, and faint rows of pale dots on the lower flank.
        if .25 < up <= .55:
            return '35557a'
        if -.45 < up < -.15 and int(x * 9) % 2 == 0:
            return 'c9d4dc'
        return pigment
    body.build(shine, .02)
    # First dorsal low and blue-grey, folding into its groove; the second taller, red-brown; the anal fin yellow.
    top = lambda x: body.at(x, 1, 1)[1] - .01
    bottom = lambda x: body.at(x, -1, 1)[1] + .01
    fin(m, [(.35, top(.35)), (.22, top(.22) + .2), (.05, top(.05) + .14), (-.18, top(-.18) + .05), (-.25, top(-.25))], (.05, top(.05) - .05), '2c4466')
    fin(m, [(-.38, top(-.38)), (-.55, top(-.55) + .34), (-.62, top(-.62) + .3), (-.62, top(-.62))], (-.5, top(-.5) - .05), '8a4a32')
    fin(m, [(-.42, bottom(-.42)), (-.6, bottom(-.6) - .3), (-.67, bottom(-.67) - .26), (-.67, bottom(-.67))], (-.55, bottom(-.55) + .05), 'e3b23c')
    # Finlets: little yellow flags with dark edges, top and bottom, down to the tail.
    for k in range(8):
        x = -.72 - k * .09
        for up, edge in ((1, top), (-1, bottom)):
            y = edge(x)
            m.polygon([(x + .04, y, 0), (x - .05, y + up * .08, 0), (x - .04, y, 0)], 'e8c040', (0, .03, 1), .05)
            m.limb((x - .05, y + up * .08, 0), (x - .04, y, 0), .004, .004, '1d2f4d', 3)
    # The crescent tail, tall and stiff.
    fin(m, [(-1.53, .05), (-1.85, .55), (-2.0, .92), (-2.05, .88), (-1.86, .3), (-1.8, 0), (-1.86, -.3), (-2.05, -.88), (-2.0, -.92), (-1.85, -.55), (-1.53, -.05)], (-1.5, 0), '22344f')
    for s in (-1, 1):
        # Keels on the tail stalk: the long black middle one and two small ones behind it.
        m.polygon([(-1.12, -.005, s * .17), (-1.45, 0, s * .1), (-1.3, .0, s * .1)], '14161a', (0, .2, s), .02)
        for dy in (.05, -.05):
            m.polygon([(-1.45, dy, s * .07), (-1.6, dy, s * .03), (-1.52, dy, s * .055)], '14161a', (0, dy, s), .02)
        # The short pectoral fin, a narrow blade behind the gill cover.
        b = body.at(.62, .05, s)
        side_fin(m, b, (b[0] - .42, b[1] - .12, b[2] + s * .12), (b[0] - .1, b[1] - .04, b[2]), '1f324e', s)
        b = body.at(.55, -.85, s)
        side_fin(m, b, (b[0] - .2, b[1] - .08, b[2] + s * .05), (b[0] - .08, b[1], b[2]), 'c8ccc8', s)
        # The gill cover's curved edge.
        for k in range(4):
            m.limb(body.at(.82 - .02 * k, .5 - .3 * k, s), body.at(.8 - .02 * (k + 1), .5 - .3 * (k + 1), s), .008, .008, '5a6d80', 4)
    eyes(m, body, 1.0, .2, .045, 'c9b884', '101820')
    m.save('tuna')


def giant_squid():
    """A giant squid: a long red mantle with small fins at its tip, a head with huge eyes, eight thick arms and two
    long feeding tentacles ending in sucker-lined clubs (references: Wikipedia, Te Papa, Smithsonian)."""
    m = Model()
    mantle = Body(m, [(-2.15, 0, .015, .015), (-1.95, 0, .12, .12), (-1.55, 0, .23, .23), (-1.0, .0, .29, .29), (-.5, 0, .3, .3), (-.22, 0, .27, .27)],
                  '8e2f2a', 'b8483c', 'e19a86', 14)

    def freckles(x, up, pigment):
        return 'a13a33' if int(x * 21 + up * 9) % 5 == 0 else pigment
    mantle.build(freckles)
    # The small paired fins at the rear tip, spread flat to the sides.
    for s in (-1, 1):
        m.polygon([(-2.15, 0, 0), (-1.85, 0, s * .32), (-1.5, 0, s * .1), (-1.6, 0, s * .02)], '9c3a31', (0, 1, 0), .04)
        m.polygon([(-2.15, -.01, 0), (-1.6, -.01, s * .02), (-1.5, -.01, s * .1), (-1.85, -.01, s * .32)], '9c3a31', (0, -1, 0), .04)
    # The collar where the mantle opens over the head.
    head = Body(m, [(-.24, 0, .23, .25), (0, 0, .25, .28), (.2, 0, .19, .21), (.32, 0, .13, .15)], '9a3530', 'c25a4b', 'e5a28e', 14)
    head.build()
    for s in (-1, 1):
        p = head.at(.02, .1, s)
        m.egg(p, (.13, .13, .03), 'e9e2cf', 10)
        m.egg((p[0] + .01, p[1], p[2] + s * .02), (.09, .09, .02), '2a3a44', 10)
        m.egg((p[0] + .025, p[1] + .03, p[2] + s * .03), (.025, .025, .01), 'f6f2e6', 6)
    # Eight arms in a ring, thick at the base and tapering, sweeping back in loose curves.
    for k in range(8):
        a = 2 * pi * (k + .5) / 8
        spread_y, spread_z = cos(a), sin(a) * .35
        p = (.3, .1 * spread_y, .1 * spread_z)
        heading = .3 * spread_y
        r = .065
        for j in range(9):
            heading += (.05 if k % 2 else -.05) * (1 + j * .15)
            nxt = (p[0] + .16 * cos(heading), p[1] + .16 * sin(heading), p[2] + .016 * spread_z / .35 * (1 if j < 5 else -.5))
            m.limb(p, nxt, r, r * .86, 'b04a3e' if j % 2 else 'a2403a', 7)
            if j % 2 == 0:
                side = 1 if spread_y < 0 else -1
                m.egg((nxt[0], nxt[1] + side * r * .55, nxt[2]), (r * .4, r * .25, r * .4), 'f0c6b0', 6)
            p = nxt
            r *= .85
    # The two long feeding tentacles, thin stalks out past the arms to broad clubs lined with suckers.
    for s in (-1, 1):
        p = (.3, s * .03, 0)
        pts = [p] + [(.3 + .3 * t, s * (.03 + .05 * sin(t * 1.3)), .02 * s * t) for t in range(1, 8)]
        for a, b in zip(pts, pts[1:]):
            m.limb(a, b, .03, .026, 'b85244', 6)
        end = pts[-1]
        club = [(end[0] + .12 * t, end[1] + s * .015 * sin(t * 2), end[2]) for t in range(4)]
        for t, (a, b) in enumerate(zip(club, club[1:])):
            m.limb(a, b, .06 - t * .012, .05 - t * .015, 'a2403a', 7)
            m.egg((b[0], b[1] - s * .045, b[2]), (.03, .018, .03), 'f0c6b0', 6)
            m.egg(((a[0] + b[0]) / 2, (a[1] + b[1]) / 2 - s * .05, b[2] + .02), (.022, .014, .022), 'f0c6b0', 6)
    m.save('giant_squid')


if __name__ == '__main__':
    ray()
    conger()
    shark('catshark', 1.45, ('b39a6c', 'c9b387', 'ece2c6', 'a88f62'), spotted=True)
    gurnard()
    dory()
    cod()
    monkfish()
    sea_snake()
    octopus()
    shark('blue_shark', 2.1, ('3d6f9e', '5f8fbe', 'eef0ea', '3a6895'))
    shark('hammerhead', 2.3, ('6f7f86', '8e9ca2', 'e9ece6', '66767d'), hammer=True)
    sunfish()
    tuna()
    giant_squid()
