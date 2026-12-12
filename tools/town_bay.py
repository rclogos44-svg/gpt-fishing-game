"""Brindlemouth: an old Italian-style (Ligurian) fishing town on the mainland, with a stone quay, a large timber jetty and a few shops.

Builds assets/brindlemouth.glb in world units (the game places it unscaled) and assets/town_walk.json, the street and
jetty surfaces in the harbor's model units, so the walker and the boat treat them like the islands.
Run: python3 tools/town_bay.py
"""
import json
import random
import sys
from math import cos, sin, pi
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
import model_bay  # noqa: E402
from model_bay import Model, OUT  # noqa: E402

model_bay.rng = random.Random(1907)
rng = model_bay.rng
SCALE = (2.5, 1.9, 2.5)
QUAY_Y = 1.7
QUAY_FRONT = -64.0
STREET_BACK = -73.0
WEST, EAST = 34.0, 98.0
PIER = (55.0, 63.0)        # the jetty's stem, x from and to
PIER_END = -40.0           # its seaward edge
HEAD = (45.0, 73.0, -45.0)  # the T-head: x from, x to, landward edge

m = Model()
walk_faces = []
blockers = []


def walk_rect(x0, z0, x1, z1, y):
    """A flat walking surface, split into small triangles so the game's cell index stays light."""
    xs = [x0 + (x1 - x0) * i / max(1, round((x1 - x0) / 2)) for i in range(max(1, round((x1 - x0) / 2)) + 1)]
    zs = [z0 + (z1 - z0) * i / max(1, round((z1 - z0) / 2)) for i in range(max(1, round((z1 - z0) / 2)) + 1)]
    for a, b in zip(xs, xs[1:]):
        for c, d in zip(zs, zs[1:]):
            quad = [(a, y, c), (b, y, c), (b, y, d), (a, y, d)]
            for tri in ([quad[0], quad[1], quad[2]], [quad[0], quad[2], quad[3]]):
                walk_faces.append([[round(p[0] / SCALE[0], 4), round(p[1] / SCALE[1], 4), round(p[2] / SCALE[2], 4)] for p in tri])


def walk_slope(x0, x1, z0, y0, z1, y1):
    """A walking surface that tilts from height y0 at z0 to y1 at z1."""
    rows = max(1, round(abs(z1 - z0) / 1.0))
    for i in range(rows):
        za, zb = z0 + (z1 - z0) * i / rows, z0 + (z1 - z0) * (i + 1) / rows
        ya, yb = y0 + (y1 - y0) * i / rows, y0 + (y1 - y0) * (i + 1) / rows
        quad = [(x0, ya, za), (x1, ya, za), (x1, yb, zb), (x0, yb, zb)]
        for tri in ([quad[0], quad[1], quad[2]], [quad[0], quad[2], quad[3]]):
            walk_faces.append([[round(p[0] / SCALE[0], 4), round(p[1] / SCALE[1], 4), round(p[2] / SCALE[2], 4)] for p in tri])


def solid(x, z, rx, rz, round_shape=False, top=4.0):
    blockers.append([round(x / SCALE[0], 4), round(z / SCALE[2], 4), round(rx / SCALE[0], 4), round(rz / SCALE[2], 4), int(round_shape), round(top / SCALE[1], 4)])


def box(c, s, color, var=.02):
    x, y, z = c
    a, b, d = [v / 2 for v in s]
    m.loft([[(x + i * a, y + j * b, z + k * d) for i, k in [(-1, -1), (1, -1), (1, 1), (-1, 1)]] for j in (-1, 1)], [color], var)


def quad(pts, color, out, var=.02):
    m.polygon(pts, color, out, var)


def plate(x, y, z, w, h, color, var=.02):
    """A flat painted panel facing +z: two triangles where a box would take twelve."""
    quad([(x - w / 2, y - h / 2, z), (x + w / 2, y - h / 2, z), (x + w / 2, y + h / 2, z), (x - w / 2, y + h / 2, z)], color, (0, 0, 1), var)


# ---------------------------------------------------------------- the quay, the street and the land behind
def quay():
    # Cobbled street in rows of setts, with a granite kerb along the edge.
    for i in range(int((EAST - WEST) / 1.0)):
        x = WEST + i * 1.0
        for j in range(9):
            z = QUAY_FRONT - .55 - j
            shade = rng.choice(['8f8d86', '9b968b', 'a39d90', '868780', '958f84'])
            quad([(x + .03, QUAY_Y + .01, z - .47), (x + .97, QUAY_Y + .01, z - .47), (x + .97, QUAY_Y + .01, z + .47), (x + .03, QUAY_Y + .01, z + .47)], shade, (0, 1, 0), .04)
    # The quay is solid stone right down to the sea bed, so no edge of it shows a hollow inside.
    box(((WEST + EAST) / 2, (QUAY_Y - .05 - 2.6) / 2, QUAY_FRONT - 4.6), (EAST - WEST, QUAY_Y - .05 + 2.6, 9.2), '6f6c66')
    box(((WEST + EAST) / 2, QUAY_Y + .02, QUAY_FRONT - .2), (EAST - WEST, .16, .42), 'c2bcae')
    # The harbour wall: courses of big dressed stones, darker and weedy at the tide line.
    for row in range(7):
        y = QUAY_Y - .4 - row * .55
        off = .9 * (row % 2)
        x = WEST - off
        while x < EAST:
            w = rng.uniform(1.4, 2.2)
            a, b = max(WEST, x), min(EAST, x + w)
            if b - a > .2:
                tone = 'b5ad9d' if row < 3 else '9a9385' if row < 4 else '5f6650' if row == 4 else '4c5446'
                box(((a + b) / 2, y, QUAY_FRONT + .05), (b - a - .06, .5, .3), tone, .05)
            x += w
    # Granite steps down to the water by the jetty: each tread is the top of a solid block down to the sea bed,
    # with a dressed stone cheek wall on the open side, so the flight sits on the bottom instead of floating.
    for k in range(6):
        top = QUAY_Y - .17 - k * .36
        box((PIER[0] - 2.2, (top - 2.6) / 2, QUAY_FRONT + .45 + k * .42), (2.4, top + 2.6, .44), 'b7b0a2', .03)
        box((PIER[0] - 2.2, top - .02, QUAY_FRONT + .45 + k * .42 + .2), (2.36, .05, .1), 'cfc8b8', .02)
    for k in range(6):
        top = QUAY_Y - .17 - k * .36
        box((PIER[0] - 3.48, (top + .14 - 2.6) / 2, QUAY_FRONT + .45 + k * .42), (.24, top + .14 + 2.6, .44), 'a8a092', .04)
        box((PIER[0] - 3.48, -.05, QUAY_FRONT + .45 + k * .42), (.26, .5, .45), '5f6650', .03)
    # The quay's two ends get a return wall of the same dressed stone, down into the water.
    for x_end, side in ((WEST, -1), (EAST, 1)):
        for row in range(8):
            y = QUAY_Y - .2 - row * .55
            z = QUAY_FRONT - (.9 * (row % 2))
            while z > STREET_BACK - 1.0:
                w = rng.uniform(1.4, 2.2)
                a, b = max(STREET_BACK - 1.0, z - w), min(QUAY_FRONT + .2, z)
                if b - a > .2:
                    tone = 'b5ad9d' if row < 3 else '9a9385' if row < 4 else '5f6650' if row == 4 else '4c5446'
                    box((x_end + side * .12, y, (a + b) / 2), (.3, .5, b - a - .06), tone, .05)
                z -= w
        box((x_end + side * .02, QUAY_Y + .02, (QUAY_FRONT + STREET_BACK) / 2), (.42, .16, QUAY_FRONT - STREET_BACK), 'c2bcae')
    # Land behind the houses rising to the hills, and rocky shoulders where the quay ends.
    box(((WEST + EAST) / 2, QUAY_Y - .6, -95), (EAST - WEST + 8, 1.2, 44), '6a6656')
    for side, x0 in ((-1, WEST), (1, EAST)):
        for i in range(16):
            r = rng.uniform(1.0, 2.6)
            x = x0 + side * rng.uniform(.2, 7)
            z = rng.uniform(-84, QUAY_FRONT - .3)
            m.egg((x, rng.uniform(-.6, 1.2), z), (r, r * .75, r * .9), rng.choice(['a39a8b', '8f877a', 'b4ab9a', '7d7669']), 7)
        for i in range(10):
            x = x0 + side * rng.uniform(1.5, 9)
            z = rng.uniform(-90, -76)
            r = rng.uniform(1.4, 2.6)
            m.egg((x, 1.8 + rng.uniform(0, 1.5), z), (r, r * .6, r), rng.choice(['7e9a5c', '6f8f57', '8aa565']), 7)
    walk_rect(WEST + .4, STREET_BACK + .6, EAST - .4, QUAY_FRONT, QUAY_Y)
    # The kerb is a real little step up; the walker hops onto it and down the other side.
    walk_rect(WEST + .4, QUAY_FRONT - .41, EAST - .4, QUAY_FRONT + .01, QUAY_Y + .1)
    # The granite steps make a slope down towards the water.
    walk_slope(PIER[0] - 3.35, PIER[0] - 1.05, QUAY_FRONT + .02, QUAY_Y, QUAY_FRONT + .45 + 3 * .42 + .2, QUAY_Y - .32 - 3 * .36 + .15)


# ---------------------------------------------------------------- the jetty
def jetty():
    deck_y = QUAY_Y
    # Thick piles, braced, with a green weed line, under a plank deck running along the jetty.
    def piles(x0, x1, z0, z1, step):
        x = x0
        while x <= x1 + .01:
            z = z0
            while z <= z1 + .01:
                m.limb((x, -2.5, z), (x, deck_y - .2, z), .2, .18, '6b5440', 7)
                m.limb((x, -.35, z), (x, .25, z), .215, .215, '4d5a3f', 7)
                z += step
            x += step
    piles(PIER[0] + .3, PIER[1] - .3, QUAY_FRONT + .4, HEAD[2] - .3, 3.9)
    piles(HEAD[0] + .3, HEAD[1] - .3, HEAD[2] + .3, PIER_END - .3, 3.5)
    for x0, x1, z0, z1 in [(PIER[0], PIER[1], QUAY_FRONT, HEAD[2]), (HEAD[0], HEAD[1], HEAD[2], PIER_END)]:
        box(((x0 + x1) / 2, deck_y - .38, (z0 + z1) / 2), (x1 - x0, .3, z1 - z0), '5a4535')
        # Planks laid across the walking direction.
        if z1 - z0 > x1 - x0:
            z = z0
            while z < z1 - .05:
                box(((x0 + x1) / 2, deck_y - .06, z + .17), (x1 - x0, .12, .3), rng.choice(['b48a5e', 'a57d55', 'bf9668', '9d7550']), .03)
                z += .34
        else:
            x = x0
            while x < x1 - .05:
                box((x + .17, deck_y - .06, (z0 + z1) / 2), (.3, .12, z1 - z0), rng.choice(['b48a5e', 'a57d55', 'bf9668', '9d7550']), .03)
                x += .34
    walk_rect(PIER[0] + .15, HEAD[2], PIER[1] - .15, QUAY_FRONT + .05, deck_y)
    walk_rect(HEAD[0] + .15, HEAD[2], HEAD[1] - .15, PIER_END - .15, deck_y)
    # Cast iron bollards, a rope coil and lamp posts; the posts and bollards stand at the edges, out of the way.
    for x, z in [(HEAD[0] + .6, PIER_END - .6), (HEAD[1] - .6, PIER_END - .6), (PIER[0] + .55, -52), (PIER[1] - .55, -52),
                 (HEAD[0] + .6, HEAD[2] + .6), (HEAD[1] - .6, HEAD[2] + .6), (PIER[0] + .55, -60), (PIER[1] - .55, -60)]:
        m.stack(x, deck_y - .05, z, [(0, .2, .2), (.35, .16, .16), (.45, .22, .22), (.55, .2, .2)], ['2c3134', '33393c', '2a2f31'], 10)
        solid(x, z, .26, .26, True, deck_y + .6)
    for j in range(3):
        for i in range(16):
            a, b = 2 * pi * i / 16, 2 * pi * (i + 1) / 16
            r = .42 - j * .1
            m.limb((HEAD[1] - 2.2 + r * cos(a), deck_y + .02, PIER_END - 1.2 + r * sin(a)), (HEAD[1] - 2.2 + r * cos(b), deck_y + .02, PIER_END - 1.2 + r * sin(b)), .05, .05, 'c9a46b', 5)
    for x, z in [(PIER[0] + .35, -48), (PIER[1] - .35, -56), (HEAD[0] + .35, PIER_END - 2.5)]:
        lamp_post(x, deck_y, z)
    # Fenders of old tyres and rope along the head's seaward face, and a ladder down to the water.
    for x in range(int(HEAD[0]) + 2, int(HEAD[1]) - 1, 3):
        m.limb((x, deck_y - .5, PIER_END + .12), (x, .1, PIER_END + .12), .14, .14, '3a2f29', 7)
    for k in range(7):
        y = deck_y - .3 - k * .3
        box((PIER[1] - 1.5, y, PIER_END + .1), (.8, .06, .06), '7a6a55')
    for dx in (-.4, .4):
        m.limb((PIER[1] - 1.5 + dx, -.4, PIER_END + .1), (PIER[1] - 1.5 + dx, deck_y + .5, PIER_END + .1), .04, .04, '7a6a55', 5)


def lamp_post(x, y, z):
    m.stack(x, y, z, [(0, .16, .16), (.22, .12, .12), (.3, .07, .07), (3.0, .055, .055), (3.1, .09, .09)], ['262b2e', '2d3336', '262b2e', '2d3336'], 8)
    m.stack(x, y + 3.1, z, [(0, .16, .16), (.42, .2, .2), (.5, .08, .08), (.62, .02, .02)], ['f0d58f', '30373a', '262b2e'], 6)
    solid(x, z, .2, .2, True, y + 3)
    LAMPS.append((x, y + 3.32, z))


LAMPS = []


# ---------------------------------------------------------------- houses and shops
FLOOR = 2.7


DOORWAY_HALF = .56
DOORWAY_DEEP = 1.3
DOOR = {}


DOOR_INSET = .13     # the hinge sits this far in from the doorway's side, so the open door lies inside the lobby
DOOR_RECESS = .16    # and this far back from the wall face, behind the painted frame


def door_leaf():
    """The tackle shop's door on its own, hinged at the origin and running along +x, closed facing +z.
    Built as one slab with its panels standing well proud on both faces: no two faces closer than 2 cm, so nothing
    shimmers, and it is narrow enough that, swung open, it lies wholly inside the lobby instead of through its wall."""
    d = Model()
    w, h, color = 2 * DOORWAY_HALF - DOOR_INSET - .03, 2.26, DOOR['color']
    t = .07
    d.box((w / 2, h / 2, -t / 2), (w, h, t), color)
    raised = tint_hex(color, 1.15)
    for face, zc in ((1, .012), (-1, -t - .012)):
        for k in range(2):
            d.box((w / 2, .45 + k * .62, zc), (w * .68, .5, .024), raised)
        d.box((w / 2, 1.78, zc), (w * .66, .62, .024), '2f4950')
        d.box((w / 2, 1.78, zc + face * .02), (.04, .62, .02), raised)
        d.egg((w - .12, 1.0, face * .045 + (-t if face < 0 else 0)), (.04, .04, .035), 'd9b25a', 6)
    d.box((w / 2, 1.4, .03), (.34, .09, .02), 'd9b25a')
    d.save('tackle_door')


SHUTTERS = ['3f6b4a', '4b7a55', '35614a', '587f5c']


def window(x, y, z, w=.9, h=1.3, frame='f3efe4', glass='2f4950', shutters='open', balcony=False, shutter=None, simple=False):
    """A Ligurian window: a painted stucco surround, a dark glazed sash, louvred green shutters and a stone sill.
    Flat details are single panels standing a little proud of the one behind, so no two faces share a plane."""
    shutter = shutter or rng.choice(SHUTTERS)
    slat = tint_hex(shutter, .78)
    # The painted surround (trompe-l'oeil frame) with a small cornice over it.
    box((x, y, z + .025), (w + .36, h + .36, .07), frame)
    if not simple:
        box((x, y + h / 2 + .26, z + .05), (w + .5, .12, .12), frame)
    plate(x, y, z + .065, w, h, glass, .01)
    if not simple:
        plate(x, y, z + .075, .05, h, 'efe9dc', 0)
        plate(x, y + h * .12, z + .076, w, .05, 'efe9dc', 0)
    if shutters == 'closed':
        for side in (-1, 1):
            plate(x + side * w / 4, y, z + .085, w / 2 - .02, h - .02, shutter)
            if not simple:
                for k in range(4):
                    plate(x + side * w / 4, y - h / 2 + .2 + k * (h - .4) / 3, z + .095, w / 2 - .12, .05, slat, 0)
    elif shutters == 'open':
        for side in (-1, 1):
            cx = x + side * (w / 2 + .2 + w / 4)
            if simple:
                plate(cx, y, z + .03, w / 2, h, shutter)
                continue
            box((cx, y, z + .03), (w / 2, h, .05), shutter)
            if not simple:
                for k in range(4):
                    plate(cx, y - h / 2 + .2 + k * (h - .4) / 3, z + .065, w / 2 - .12, .05, slat, 0)
    if balcony:
        # A small wrought-iron balcony on a stone slab, with pots of geraniums.
        sy = y - h / 2 - .06
        box((x, sy, z + .3), (w + .7, .1, .6), 'd8d2c2')
        for side in (-1, 1):
            m.limb((x + side * (w / 2 + .3), sy, z + .57), (x + side * (w / 2 + .3), sy + .85, z + .57), .018, .018, '2c3134', 3)
            m.limb((x + side * (w / 2 + .3), sy + .85, z + .57), (x + side * (w / 2 + .3), sy + .85, z + .06), .018, .018, '2c3134', 3)
        m.limb((x - w / 2 - .3, sy + .85, z + .57), (x + w / 2 + .3, sy + .85, z + .57), .02, .02, '2c3134', 3)
        # The railing's bars as one see-through grille of thin panels, front and sides.
        n = int((w + .6) / .16)
        for k in range(1, n):
            bx = x - w / 2 - .3 + k * (w + .6) / n
            plate(bx, sy + .45, z + .57, .025, .8, '2c3134', 0)
        for dx in (-w / 2 + .05, w / 2 - .05):
            m.stack(x + dx, sy + .05, z + .32, [(0, .1, .1), (.18, .13, .13), (.2, .13, .13)], ['b5653f', 'c47450'], 6)
            m.egg((x + dx, sy + .3, z + .32), (.16, .12, .16), '4f7d45', 5)
            for j in range(3):
                m.egg((x + dx + .09 * cos(j * 2.1), sy + .37, z + .32 + .09 * sin(j * 2.1)), (.055, .05, .055), rng.choice(['d23a4a', 'e05a6a', 'f2efe6']), 4)
    else:
        box((x, y - h / 2 - .12, z + .12), (w + .34, .08, .24), 'd8d2c2')


def tint_hex(color, f):
    r, g, b = (int(color[i:i + 2], 16) for i in (0, 2, 4))
    return '%02x%02x%02x' % tuple(max(0, min(255, int(v * f))) for v in (r, g, b))


def door(x, y, z, color, w=1.0, h=2.1):
    # A stone doorcase with a little cornice, a panelled door and a glazed fanlight.
    box((x, y + h / 2 + .1, z + .03), (w + .36, h + .3, .07), 'd9d1bf')
    box((x, y + h + .32, z + .06), (w + .6, .14, .14), 'd9d1bf')
    box((x, y + h / 2 - .05, z + .07), (w, h - .1, .06), color)
    for k in range(2):
        box((x, y + .5 + k * .9, z + .11), (w * .7, .6, .04), tint_hex(color, 1.12), .06)
    box((x, y + h + .05, z + .085), (w - .1, .3, .04), '2f4950')
    m.egg((x + w * .3, y + 1.0, z + .14), (.04, .04, .03), 'd9b25a', 6)


TILES = ['b65a3c', 'a9533a', 'c0674a', '9c4c35', 'b8623f']


def gable_roof(x0, x1, z_front, depth, eave, rise, roof=None, wall='e8c7a0', ribs=True, rib_step=.38):
    """A low Italian roof of terracotta pan-and-cover tiles (coppi): sun-faded bands, with the cover tiles drawn as ribs
    running down the slope, and a projecting stucco cornice under the eaves."""
    zf, zb = z_front + .45, z_front - depth - .45
    zm = (zf + zb) / 2
    ridge = eave + rise
    over = .35
    base = roof or rng.choice(TILES)
    bands = 5
    for k in range(bands):
        t0, t1 = k / bands, (k + 1) / bands
        tone = tint_hex(base, rng.uniform(.9, 1.08))
        for z_edge in (zf, zb):
            za, zc = z_edge + (zm - z_edge) * t0, z_edge + (zm - z_edge) * t1
            ya, yc = eave + rise * t0, eave + rise * t1
            out = (0, 1, 1 if z_edge == zf else -1)
            quad([(x0 - over, ya, za), (x1 + over, ya, za), (x1 + over, yc, zc), (x0 - over, yc, zc)], tone, out, .03)
            quad([(x0 - over, ya - .12, za), (x1 + over, ya - .12, za), (x1 + over, yc - .12, zc), (x0 - over, yc - .12, zc)], '6b4a3a', (0, -1, 0), .01)
    if ribs:
        n = int((x1 - x0 + 2 * over) / rib_step)
        for z_edge in (zf, zb):
            for i in range(n + 1):
                x = x0 - over + (x1 - x0 + 2 * over) * i / n
                tone = tint_hex(base, rng.uniform(.82, .95))
                quad([(x - .07, eave + .005, z_edge), (x, eave + .07, z_edge), (x, ridge + .07, zm), (x - .07, ridge + .005, zm)], tone, (-1, 1, 0), 0)
                quad([(x + .07, eave + .005, z_edge), (x, eave + .07, z_edge), (x, ridge + .07, zm), (x + .07, ridge + .005, zm)], tint_hex(tone, 1.1), (1, 1, 0), 0)
            # The eave's row of tile ends, a darker line along the edge.
            box(((x0 + x1) / 2, eave - .03, z_edge), (x1 - x0 + 2 * over, .1, .12), tint_hex(base, .75))
    m.limb((x0 - over, ridge + .05, zm), (x1 + over, ridge + .05, zm), .1, .1, tint_hex(base, .85), 6)
    for x, side in ((x0, -1), (x1, 1)):
        quad([(x, eave, z_front), (x, eave, z_front - depth), (x, ridge - .05, zm)], wall, (side, 0, 0), .02)
    # The cornice: a moulded stucco band under the eaves, front and back.
    for zc, out in ((z_front + .1, 1), (z_front - depth - .1, -1)):
        box(((x0 + x1) / 2, eave - .25, zc), (x1 - x0 + .1, .3, .3), 'efe6d2')
        box(((x0 + x1) / 2, eave - .45, zc - out * .02), (x1 - x0 + .04, .12, .22), 'e2d8c2')
    return ridge, zm


def chimney(x, z, base, top, wall='e8c7a0'):
    # A small rendered chimney with a tiled cap on four little posts (a Ligurian comignolo).
    top = min(top, base + (top - base) * .7)
    box((x, (base + top) / 2, z), (.6, top - base, .5), wall, .03)
    box((x, top + .03, z), (.7, .06, .6), 'efe6d2')
    box((x, top + .2, z), (.42, .3, .32), '3a302a')
    m.stack(x, top + .35, z, [(0, .5, .42), (.18, .05, .05)], [rng.choice(TILES)], 4, .02, pi / 4)


def house(x0, x1, floors, wall, trim, door_color, roof=None, shop=None, bay=False, z_front=STREET_BACK, depth=7.0, base=QUAY_Y, extras=True, simple=False):
    w = x1 - x0
    top = base + floors * FLOOR
    if shop == 'tackle':
        # A real doorway: the wall is built round a small lobby, so the door can swing in and you walk through it.
        dx, half, deep, high = (x0 + x1) / 2, DOORWAY_HALF, DOORWAY_DEEP, base + 2.3
        box(((x0 + x1) / 2, (base + top) / 2, z_front - deep - (depth - deep) / 2), (w, top - base, depth - deep), wall, .015)
        for a, b in ((x0, dx - half), (dx + half, x1)):
            box(((a + b) / 2, (base + top) / 2, z_front - deep / 2), (b - a, top - base, deep), wall, .015)
        box((dx, (high + top) / 2, z_front - deep / 2), (2 * half, top - high, deep), wall, .015)
        # The lobby inside: warm dark panelling and a lit inner door, and a worn threshold.
        # Each lining stands 1.5 cm in front of the wall it covers: lying in the wall's own plane it shimmered.
        e = .015
        for side in (-1, 1):
            quad([(dx + side * (half - e), base, z_front), (dx + side * (half - e), base, z_front - deep), (dx + side * (half - e), high, z_front - deep), (dx + side * (half - e), high, z_front)], '5a4535', (-side, 0, 0), .02)
        quad([(dx - half, base + .012, z_front - .01), (dx + half, base + .012, z_front - .01), (dx + half, base + .012, z_front - deep), (dx - half, base + .012, z_front - deep)], '6b5440', (0, 1, 0), .02)
        quad([(dx - half, high - e, z_front), (dx + half, high - e, z_front), (dx + half, high - e, z_front - deep), (dx - half, high - e, z_front - deep)], '3a2e26', (0, -1, 0), .01)
        quad([(dx - half, base, z_front - deep + e), (dx + half, base, z_front - deep + e), (dx + half, high, z_front - deep + e), (dx - half, high, z_front - deep + e)], 'e8c98a', (0, 0, 1), .01)
        for k in range(3):
            box((dx, base + .5 + k * .7, z_front - deep + .04), (2 * half - .3, .05, .03), 'c9a46b')
    else:
        box(((x0 + x1) / 2, (base + top) / 2, z_front - depth / 2), (w, top - base, depth), wall, .015)
    # A plinth, string courses between floors and quoins on the corners.
    box(((x0 + x1) / 2, base + .2, z_front + .03), (w + .04, .4, .12), '8c877c')
    for f in range(1, floors):
        box(((x0 + x1) / 2, base + f * FLOOR, z_front + .04), (w + .02, .1, .1), trim)
    for x in (x0 + .16, x1 - .16):
        for k in range(int((top - base) / .55)):
            plate(x, base + .3 + k * .55, z_front + .02, .3 if k % 2 else .22, .45, 'ddd6c6', .03)
    cols = max(1, int(w / 2.3))
    xs = [x0 + w * (i + .5) / cols for i in range(cols)]
    door_x = xs[0] if shop is None else (x0 + x1) / 2
    shutter = rng.choice(SHUTTERS)
    for f in range(floors):
        y = base + f * FLOOR + 1.45
        for i, x in enumerate(xs):
            if f == 0 and (shop is not None or abs(x - door_x) < .1):
                continue
            state = rng.choice(['open', 'open', 'open', 'closed', 'half']) if f else 'open'
            balcony = extras and f >= 1 and f == floors - 1 - (i % 2) and rng.random() < .55
            window(x, y, z_front, .82, 1.4 if f else 1.35, shutters='open' if state == 'half' else state, balcony=balcony and not simple, shutter=shutter, simple=simple)
    # Washing hung out on a line between two upper windows, on some houses.
    if extras and floors >= 3 and len(xs) >= 2 and rng.random() < .5:
        f = floors - 2
        ly = base + f * FLOOR + 2.35
        a, b = xs[0] + .75, xs[1] - .75
        if b - a > .5:
            m.limb((a, ly, z_front + .35), (b, ly, z_front + .35), .01, .01, 'e8e4da', 3)
            for k in range(int((b - a) / .42)):
                cx = a + .25 + k * .42
                cloth = rng.choice(['f2efe6', 'e9d27a', '7fa7c9', 'd9786a', 'f2efe6', 'a6c39a'])
                hgt = rng.uniform(.35, .6)
                box((cx, ly - hgt / 2, z_front + .35), (.3, hgt, .02), cloth, .03)
    # Bougainvillea climbing beside the door of some houses.
    if extras and shop is None and rng.random() < .45:
        bx = door_x + (.95 if door_x < (x0 + x1) / 2 else -.95)
        m.limb((bx, base, z_front + .18), (bx, base + 2.6, z_front + .18), .04, .03, '6b5440', 4)
        for k in range(9):
            yy = base + .8 + k * .25
            m.egg((bx + rng.uniform(-.45, .45) * (1 + yy - base) * .35, yy + rng.uniform(.1, .4), z_front + .2 + rng.uniform(0, .12)), (rng.uniform(.25, .38), rng.uniform(.18, .26), .14), rng.choice(['c2337a', 'd94a8c', 'b02a6a', '5f8a4f']), 5)
        solid(bx, z_front + .2, .4, .25, False, base + 2)
    if shop is None:
        door(door_x, base, z_front, door_color)
        box((door_x, base + .06, z_front + .35), (1.3, .12, .5), 'b9b2a3')
    else:
        shopfront(x0, x1, base, z_front, shop, door_color, bay)
    ridge, zm = gable_roof(x0, x1, z_front, depth, top, 1.0 + w * .07, roof, wall, rib_step=.75 if simple else .38)
    chimney(x0 + .8, zm - .6, top, ridge + .9, wall)
    if w > 6:
        chimney(x1 - .8, zm + .5, top, ridge + .9, wall)
    return top


def shopfront(x0, x1, base, zf, sign, color, bay):
    w = x1 - x0
    # Painted timber shopfront: pilasters, a stall riser, big display panes and a fascia board for the name.
    dx = (x0 + x1) / 2
    for a, b in ((x0 + .25, dx - .7), (dx + .7, x1 - .25)):
        box(((a + b) / 2, base + .4, zf + .12), (b - a, .8, .16), color)
    for x in (x0 + .3, x1 - .3):
        box((x, base + 1.5, zf + .15), (.36, 3.0, .24), color)
        box((x, base + 3.05, zf + .2), (.5, .3, .34), 'e8dfc8')
    box(((x0 + x1) / 2, base + 2.85, zf + .2), (w - .3, .55, .16), color)
    box(((x0 + x1) / 2, base + 2.85, zf + .29), (w - .9, .4, .04), '1e2b2b')
    panes = max(2, int((w - 2.4) / 1.3))
    left, right = x0 + .55, x1 - .55
    dx = (x0 + x1) / 2
    for side in (-1, 1):
        a, b = (left, dx - .75) if side < 0 else (dx + .75, right)
        if bay:
            # A shallow bow window, angled in three panes.
            mid = (a + b) / 2
            for p0, p1, push in [((a, 0), (mid - .7, .45), 0), ((mid - .7, .45), (mid + .7, .45), 0), ((mid + .7, .45), (b, 0), 0)]:
                quad([(p0[0], base + .85, zf + .12 + p0[1]), (p1[0], base + .85, zf + .12 + p1[1]), (p1[0], base + 2.5, zf + .12 + p1[1]), (p0[0], base + 2.5, zf + .12 + p0[1])], '2f4950', (0, 0, 1), .01)
                quad([(p0[0], base + 2.5, zf + .12 + p0[1]), (p1[0], base + 2.5, zf + .12 + p1[1]), (p1[0], base + 2.62, zf + .12 + p1[1] + .1), (p0[0], base + 2.62, zf + .12 + p0[1] + .1)], color, (0, 1, 1))
                m.limb((p1[0], base + .85, zf + .14 + p1[1]), (p1[0], base + 2.5, zf + .14 + p1[1]), .04, .04, 'efe9dc', 4)
            quad([(a, base + .85, zf + .12), (b, base + .85, zf + .12), (mid + .7, base + .85, zf + .57), (mid - .7, base + .85, zf + .57)], color, (0, 1, 0))
        else:
            box(((a + b) / 2, base + 1.7, zf + .14), (b - a, 1.7, .04), '2f4950', .01)
            n = max(1, panes // 2)
            for k in range(n + 1):
                x = a + (b - a) * k / n
                box((x, base + 1.7, zf + .18), (.07, 1.7, .05), 'efe9dc')
            box(((a + b) / 2, base + 2.2, zf + .18), (b - a, .05, .05), 'efe9dc')
    if sign == 'tackle':
        # Only the frame and fanlight here: the door itself swings open in the game.
        # The frame posts are wide enough to hide the gaps at the hinge and the latch.
        box((dx - DOORWAY_HALF - .08 + (DOOR_INSET + .02) / 2, base + 1.2, zf + .09), (.16 + DOOR_INSET + .02, 2.42, .08), 'efe9dc')
        box((dx + DOORWAY_HALF + .08 - .05, base + 1.2, zf + .09), (.26, 2.42, .08), 'efe9dc')
        box((dx, base + 2.36, zf + .09), (2 * DOORWAY_HALF + .32, .12, .08), 'efe9dc')
        box((dx, base + 2.55, zf + .1), (1.1, .3, .06), '2f4950')
        DOOR.update(color=color, hinge=(dx - DOORWAY_HALF + DOOR_INSET, base, zf - DOOR_RECESS), middle=dx)
    else:
        door(dx, base, zf + .05, color, 1.1, 2.3)
    box((dx, base + .06, zf + .45), (1.6, .12, .6), 'b9b2a3')


def boatyard():
    # A tall timber boat shed with big double doors, a hoist beam and an upturned hull on trestles outside.
    x0, x1 = 41.5, 50.5
    base = QUAY_Y
    zf = STREET_BACK
    w = x1 - x0
    box(((x0 + x1) / 2, base + 2.6, zf - 4), (w, 5.2, 8), '6f4a35')
    for i in range(int(w / .4)):
        x = x0 + .2 + i * .4
        box((x, base + 2.6, zf + .02), (.36, 5.2, .06), rng.choice(['7a5039', '6b4532', '82573e']), .04)
    # Double doors, green with cream bracing.
    for side in (-1, 1):
        cx = (x0 + x1) / 2 + side * 1.05
        box((cx, base + 1.7, zf + .1), (2.0, 3.4, .08), '2f5a4f')
        quad([(cx - .9, base + .2, zf + .16), (cx - .8, base + .2, zf + .16), (cx + .9, base + 3.2, zf + .16), (cx + .8, base + 3.2, zf + .16)], 'e8dfc8', (0, 0, 1))
        box((cx, base + 1.7, zf + .16), (1.9, .12, .03), 'e8dfc8')
    box(((x0 + x1) / 2, base + 3.6, zf + .1), (4.6, .2, .2), 'e8dfc8')
    for x in (x0 + 1.2, x1 - 1.2):
        window(x, base + 3.9, zf, .8, 1.0)
    # The gable faces the street.
    top = base + 5.2
    quad([(x0 - .3, top, zf + .3), (x1 + .3, top, zf + .3), ((x0 + x1) / 2, top + 3.0, zf + .3)], '7a5039', (0, 0, 1))
    for side in (-1, 1):
        xa, xb = (x0 - .4, (x0 + x1) / 2) if side < 0 else ((x0 + x1) / 2, x1 + .4)
        ya, yb = (top - .1, top + 3.0) if side < 0 else (top + 3.0, top - .1)
        for k in range(6):
            t0, t1 = k / 6, (k + 1) / 6
            quad([(xa + (xb - xa) * t0, ya + (yb - ya) * t0, zf + .45), (xa + (xb - xa) * t1, ya + (yb - ya) * t1, zf + .45),
                  (xa + (xb - xa) * t1, ya + (yb - ya) * t1, zf - 8.4), (xa + (xb - xa) * t0, ya + (yb - ya) * t0, zf - 8.4)],
                 rng.choice(TILES), (side * 1.5, 1, 0), .03)
    box(((x0 + x1) / 2, top + 2.5, zf + 1.1), (.25, .25, 2.2), '5a4535')
    m.limb(((x0 + x1) / 2, top + 2.4, zf + 2.1), ((x0 + x1) / 2, base + 1.2, zf + 2.1), .015, .015, 'd9c9a0', 4)
    m.egg(((x0 + x1) / 2, base + 1.1, zf + 2.1), (.1, .14, .1), '6e7478', 6)
    # A clinker hull upside down on trestles by the shed, out of the walkway at the street's back edge.
    hx = x0 - 3.2
    for x in (hx - 1.2, hx + 1.2):
        for z in (zf + .3, zf + 1.5):
            m.limb((x, base, z), (x, base + .8, z), .06, .06, '7a6a55', 5)
        box((x, base + .82, zf + .9), (.14, .1, 1.5), '7a6a55')
    for k in range(5):
        r = .75 - k * .12
        m.stack(hx, base + .9 + k * .1, zf + .9, [(0, 1.8 * (1 - k * .1), r), (.1, 1.75 * (1 - k * .1), r * .97)], [['3d6f6a', 'e8dfc8', 'b9553e', '3d6f6a', 'e8dfc8'][k]], 12)
    solid(hx, zf + .9, 2.0, .9, False, base + 2)
    return top


def fish_house():
    # An open fish market hall: stone piers, a slate roof and a deep canopy over the cleaning bench on the street.
    x0, x1 = 54.5, 63.5
    base = QUAY_Y
    zf = STREET_BACK
    w = x1 - x0
    box(((x0 + x1) / 2, base + 2.0, zf - 4.5), (w, 4.0, 7), 'e8e2d2')
    for x in (x0 + .4, (x0 + x1) / 2, x1 - .4):
        box((x, base + 1.8, zf + .1), (.7, 3.6, .5), 'cfc7b4')
    # Open arches show tiled slabs and hanging scales inside.
    for side in (-1, 1):
        cx = (x0 + x1) / 2 + side * w / 4
        box((cx, base + 1.6, zf - .3), (w / 2 - 1.2, 3.0, .1), '3a4b4c')
        box((cx, base + .9, zf - 1.2), (w / 2 - 1.4, .2, 1.3), 'f0ede5')
        box((cx, base + .45, zf - 1.2), (w / 2 - 1.5, .7, 1.1), '6f8a86')
    ridge, zm = gable_roof(x0, x1, zf, 7, base + 4.0, 1.6, None, 'e8e2d2')
    chimney(x1 - .9, zm, base + 4.0, ridge + .7, 'e8e2d2')
    # A striped canopy on posts, and under it the cleaning bench: a thick board on a scrubbed table.
    cz = zf + 2.8
    for x in (x0 + .3, x1 - .3):
        m.limb((x, base, cz), (x, base + 3.0, cz), .07, .07, '2f5a4f', 6)
        solid(x, cz, .15, .15, True, base + 3)
    for k in range(10):
        a, b = x0 + w * k / 10, x0 + w * (k + 1) / 10
        quad([(a, base + 3.4, zf + .1), (b, base + 3.4, zf + .1), (b, base + 2.95, cz + .15), (a, base + 2.95, cz + .15)], 'e9e2cf' if k % 2 else '3f6f8a', (0, 1, 1), .02)
        quad([(a, base + 2.95, cz + .15), (b, base + 2.95, cz + .15), (b, base + 2.75, cz + .16), (a, base + 2.75, cz + .16)], 'e9e2cf' if k % 2 else '3f6f8a', (0, 0, 1), .02)
    # A navy signboard hung from the canopy's front rail, between the posts.
    box(((x0 + x1) / 2, base + 2.5, cz + .1), (3.2, .5, .07), '2b4459')
    box(((x0 + x1) / 2, base + 2.5, cz + .08), (3.35, .6, .04), 'e8dfc8')
    for dx in (-1.3, 1.3):
        m.limb(((x0 + x1) / 2 + dx, base + 2.75, cz + .1), ((x0 + x1) / 2 + dx, base + 2.95, cz + .12), .012, .012, '30373a', 4)
    bx, bz = BENCH
    for dx in (-1.0, 1.0):
        for dz in (-.35, .35):
            m.limb((bx + dx, base, bz + dz), (bx + dx, base + .86, bz + dz), .05, .05, '8a6a4c', 5)
    box((bx, base + .9, bz), (2.3, .08, .9), 'c9b38e')
    box((bx, base + .99, bz), (1.7, .1, .62), 'e2cfa4', .02)
    box((bx + .3, base + .35, bz), (2.0, .05, .7), '8a6a4c')
    solid(bx, bz, 1.2, .5, False, base + 1)
    # A bucket for scraps and a crate of ice beside the bench.
    m.stack(bx + 1.6, base, bz - .1, [(0, .2, .2), (.45, .25, .25), (.47, .25, .25)], ['6e7478', '8a9094'], 10)
    box((bx - 1.6, base + .25, bz - .1), (.6, .5, .5), '9c7a55')
    box((bx - 1.6, base + .52, bz - .1), (.5, .06, .4), 'e6f2f2')
    solid(bx + 1.6, bz - .1, .3, .3, True, base + .6)
    solid(bx - 1.6, bz - .1, .35, .3, False, base + .6)


BENCH = (59.0, STREET_BACK + 2.6)


def street_life():
    # Lamp posts along the quay edge, benches, barrels, stacked lobster pots and a net drying on poles.
    cafe()
    for x in (42.6, 45.4, 84.6, 87.4):
        lemon_tree(x, QUAY_FRONT - 1.0)
    for x in (38.0, 50.0, 68.0, 80.0, 92.0):
        lamp_post(x, QUAY_Y, QUAY_FRONT - .45)
    for x in (44.0, 86.0):
        box((x, QUAY_Y + .45, QUAY_FRONT - 1.1), (1.8, .08, .45), 'a57d55')
        box((x, QUAY_Y + .75, QUAY_FRONT - .9), (1.8, .4, .06), 'a57d55')
        for dx in (-.8, .8):
            box((x + dx, QUAY_Y + .22, QUAY_FRONT - 1.05), (.08, .45, .5), '2c3134')
        solid(x, QUAY_FRONT - 1.0, .95, .3, False, QUAY_Y + 1)
    for x, z in [(94.6, STREET_BACK + .7), (95.5, STREET_BACK + .6), (96.4, STREET_BACK + 1.0)]:
        m.stack(x, QUAY_Y, z, [(0, .3, .3), (.4, .36, .36), (.8, .3, .3)], ['8a5f3c', '9c6c45'], 10)
        for y in (.15, .65):
            m.stack(x, QUAY_Y + y, z, [(0, .335, .335), (.06, .335, .335)], ['3a3a38'], 10)
        solid(x, z, .38, .38, True, QUAY_Y + .8)
    for k, (x, z) in enumerate([(85.0, STREET_BACK + .8), (86.1, STREET_BACK + .8), (85.5, STREET_BACK + .8)]):
        y = QUAY_Y + (.55 if k == 2 else 0)
        box((x, y + .25, z), (1.0, .5, .7), '6f6a4e')
        for j in range(4):
            m.limb((x - .5, y + .5, z - .35 + j * .23), (x + .5, y + .5, z - .35 + j * .23), .03, .03, 'c9a46b', 4)
    solid(85.5, STREET_BACK + .8, 1.1, .45, False, QUAY_Y + 1.1)
    for x in (88.5, 92.5):
        m.limb((x, QUAY_Y, STREET_BACK + .35), (x, QUAY_Y + 2.2, STREET_BACK + .35), .05, .05, '7a6a55', 5)
        solid(x, STREET_BACK + .35, .12, .12, True, QUAY_Y + 2)
    for i in range(12):
        a = 88.5 + 4 * i / 11
        b = 88.5 + 4 * (i + 1) / 11
        sag = lambda t: QUAY_Y + 2.1 - .5 * sin(pi * (t - 88.5) / 4)
        quad([(a, sag(a), STREET_BACK + .36), (b, sag(b), STREET_BACK + .36), (b, QUAY_Y + .7, STREET_BACK + .38), (a, QUAY_Y + .7, STREET_BACK + .38)], '6f8a7a' if i % 2 else '647f70', (0, 0, 1), .05)


# Ligurian wall colours: ochre, apricot, terracotta, rose, cream, sienna, sand and a pale sage.
WALLS = ['e7b45a', 'dd9a62', 'c96a4a', 'e6a9a0', 'f0d9a8', 'c27a4e', 'e8c7a0', 'eebf86', 'd98f7e', 'b9c4a4', 'f2e3c6', 'e3b073']


def stone_wall(x0, x1, z, y0, y1, out=1):
    """A retaining wall of rough dressed stone courses facing out (+z or -z) at z, from y0 up to y1."""
    rows = max(1, int((y1 - y0) / .6))
    rh = (y1 - y0) / rows
    for row in range(rows):
        y = y1 - rh / 2 - row * rh
        x = x0 - .8 * (row % 2)
        while x < x1:
            w = rng.uniform(1.1, 2.0)
            a, b = max(x0, x), min(x1, x + w)
            if b - a > .15:
                tone = rng.choice(['b5ad9d', 'a8a092', 'bdb4a2', '9d9586'])
                zz = z + out * .03
                quad([(a + .03, y - rh / 2 + .03, zz), (b - .03, y - rh / 2 + .03, zz), (b - .03, y + rh / 2 - .03, zz), (a + .03, y + rh / 2 - .03, zz)], tone, (0, 0, out), .04)
            x += w
    box(((x0 + x1) / 2, y1 + .06, z + out * .1), (x1 - x0, .14, .4), 'cfc8b8')


def cypress(x, y, z, h):
    m.limb((x, y, z), (x, y + .6, z), .1, .08, '5a4535', 5)
    m.stack(x, y + .3, z, [(0, .25, .25), (h * .2, .55, .55), (h * .5, .5, .5), (h * .8, .3, .3), (h, .06, .06)], ['2f4a32', '34523a', '2b4630', '33503a'], 8)


def umbrella_pine(x, y, z, h):
    m.limb((x, y, z), (x + .5, y + h, z + .2), .22, .15, '6b5440', 6)
    for k in range(5):
        a = k * 2 * pi / 5
        m.egg((x + .5 + 1.4 * cos(a), y + h + .2, z + .2 + 1.4 * sin(a)), (1.6, .55, 1.6), rng.choice(['3f5f3a', '4a6b42', '37553a']), 8)
    m.egg((x + .5, y + h + .5, z + .2), (1.8, .6, 1.8), '46663f', 9)


def olive(x, y, z):
    m.limb((x, y, z), (x + .2, y + 1.3, z), .16, .1, '6f6a5a', 5)
    for k in range(4):
        a = k * 1.6
        m.egg((x + .2 + .6 * cos(a), y + 1.6 + .2 * sin(k), z + .6 * sin(a)), (.8, .55, .8), rng.choice(['8a9a6a', '7d8f63', '97a578']), 7)


# Terraces climbing the hill behind the square, each a stone-walled shelf of houses; the church stands on the top one.
TERRACES = [(-113.0, QUAY_Y + 3.6, 30.0, 102.0), (-122.0, QUAY_Y + 7.4, 34.0, 98.0), (-131.0, QUAY_Y + 11.2, 39.0, 93.0)]
CHURCH_X = 64.0


def harbour_light():
    """A small round harbour light at the end of the jetty head: white and red bands, a lantern and a gallery rail."""
    x, z, y = HEAD[1] - .9, PIER_END - 2.5, QUAY_Y
    m.stack(x, y - .05, z, [(0, .75, .75), (.3, .7, .7)], ['b9b2a3', 'cfc8b8'], 14)
    bands = ['f3efe6', 'b8463c', 'f3efe6', 'b8463c']
    for k in range(4):
        r0, r1 = .55 - k * .05, .55 - (k + 1) * .05
        m.stack(x, y + .25 + k * .75, z, [(0, r0, r0), (.75, r1, r1)], [bands[k]], 14)
    top = y + 3.25
    m.stack(x, top, z, [(0, .62, .62), (.1, .62, .62)], ['2c3134'], 14)
    for k in range(10):
        a = 2 * pi * k / 10
        m.limb((x + .58 * cos(a), top + .1, z + .58 * sin(a)), (x + .58 * cos(a), top + .5, z + .58 * sin(a)), .015, .015, '2c3134', 3)
    m.stack(x, top + .5, z, [(0, .59, .59), (.04, .59, .59)], ['2c3134'], 14)
    m.stack(x, top + .1, z, [(0, .3, .3), (.6, .3, .3)], ['f0d58f'], 10)
    m.stack(x, top + .7, z, [(0, .4, .4), (.35, .05, .05)], ['b8463c'], 10)
    solid(x, z, .8, .8, True, y + 3)
    LIGHTS.append((x, top + .4, z))


LIGHTS = []


def cafe():
    """Tables and parasols outside the inn, close to its front so the street stays clear."""
    for i, tx in enumerate((77.6, 80.9)):
        tz = STREET_BACK + 1.8
        m.stack(tx, QUAY_Y, tz, [(0, .25, .25), (.04, .05, .05), (.72, .04, .04), (.74, .38, .38), (.78, .38, .38)], ['2c3134', '2c3134', '2c3134', 'f3efe6'], 10)
        for k in range(2):
            a = k * pi + .4
            chx, chz = tx + .7 * cos(a), tz + .7 * sin(a)
            box((chx, QUAY_Y + .45, chz), (.4, .05, .4), '3f6b4a')
            for dx in (-.16, .16):
                for dz in (-.16, .16):
                    m.limb((chx + dx, QUAY_Y, chz + dz), (chx + dx, QUAY_Y + .45, chz + dz), .015, .015, '2c3134', 3)
            box((chx + .2 * cos(a), QUAY_Y + .75, chz + .2 * sin(a)), (.06 + .34 * abs(sin(a)), .55, .06 + .34 * abs(cos(a))), '3f6b4a')
        # The parasol stays under the inn's name board.
        m.limb((tx, QUAY_Y + .78, tz), (tx, QUAY_Y + 2.15, tz), .03, .03, 'd8d2c2', 4)
        for k in range(8):
            a, b = 2 * pi * k / 8, 2 * pi * (k + 1) / 8
            quad([(tx, QUAY_Y + 2.42, tz), (tx + 1.3 * cos(a), QUAY_Y + 2.0, tz + 1.3 * sin(a)), (tx + 1.3 * cos(b), QUAY_Y + 2.0, tz + 1.3 * sin(b))], 'f3efe6' if k % 2 else '3f6b4a', (0, 1, 0), .02)
        m.stack(tx - .15, QUAY_Y + .78, tz, [(0, .04, .04), (.1, .045, .045)], ['f3efe6'], 6)
        solid(tx, tz, 1.0, .9, True, QUAY_Y + 1)


def lemon_tree(x, z):
    m.stack(x, QUAY_Y, z, [(0, .3, .3), (.55, .4, .4), (.6, .4, .4)], ['b5653f', 'c47450'], 10)
    m.limb((x, QUAY_Y + .55, z), (x, QUAY_Y + 1.4, z), .05, .04, '6b5440', 5)
    m.egg((x, QUAY_Y + 1.7, z), (.6, .55, .6), '4f7d45', 9)
    for j in range(9):
        a = j * 2.3
        m.egg((x + .5 * cos(a), QUAY_Y + 1.55 + .35 * sin(j * 1.7), z + .5 * sin(a)), (.08, .1, .08), 'f0d24a', 5)
    solid(x, z, .45, .45, True, QUAY_Y + 1)


def hill_houses():
    for level, (zf, top, x0, x1) in enumerate(TERRACES):
        # The shelf: solid ground behind a retaining wall, grass along its lip.
        box(((x0 + x1) / 2, (top + QUAY_Y - 1.0) / 2, zf - 5.5), (x1 - x0, top - QUAY_Y + 1.0, 11.0), '7d7a5e')
        stone_wall(x0, x1, zf, QUAY_Y - .6, top, 1)
        for side, xe in ((-1, x0), (1, x1)):
            box((xe + side * .1, (top + QUAY_Y - 1.0) / 2, zf - 5.5), (.3, top - QUAY_Y + 1.0, 11.0), '9d9586')
        box(((x0 + x1) / 2, top + .02, zf - .6), (x1 - x0, .06, 1.1), '8fa860')
        x = x0 + .6
        while x < x1 - 4:
            w = rng.uniform(4.6, 6.6)
            if level == len(TERRACES) - 1 and x + w > CHURCH_X - 6.5 and x < CHURCH_X + 9.5:
                x = CHURCH_X + 9.5
                continue
            if x + w > x1 - .4:
                break
            floors = rng.choice([2, 3, 3, 4])
            house(x, x + w, floors, rng.choice(WALLS), 'efe6d2', rng.choice(['2f5a4f', '7a4a32', '2b4459', '5a3a2a']), z_front=zf - 1.3, depth=6.2, base=top, simple=True)
            x += w
            gap = rng.choice([0, 0, 0, .8, 2.2])
            if gap > 2:
                cypress(x + 1.1, top, zf - 2.0, rng.uniform(5.5, 7.5))
            x += gap
        # Cypresses and lemon pots along the terrace lip.
        for k in range(5):
            cx = x0 + 2 + (x1 - x0 - 4) * (k + .5) / 5 + rng.uniform(-2, 2)
            m.stack(cx, top, zf - .5, [(0, .25, .25), (.4, .32, .32), (.42, .32, .32)], ['b5653f', 'c47450'], 8)
            m.egg((cx, top + .85, zf - .5), (.45, .5, .45), '4f7d45', 8)
            for j in range(6):
                m.egg((cx + .3 * cos(j * 1.1), top + .8 + .25 * sin(j * 2.3), zf - .5 + .3 * sin(j * 1.1)), (.07, .08, .07), 'f0d24a', 5)
    church()
    # The hillside above the top terrace: olive groves, cypresses and stone pines.
    zf, top, x0, x1 = TERRACES[-1]
    hill_back = zf - 11
    profile = [(hill_back + 1.5, top - .5), (hill_back - 6, top + 2.5), (hill_back - 16, top + 5.5), (hill_back - 30, top + 7.0)]
    for (za, ya), (zb, yb) in zip(profile, profile[1:]):
        quad([(x0 - 10, ya, za), (x1 + 10, ya, za), (x1 + 10, yb, zb), (x0 - 10, yb, zb)], rng.choice(['7f9a5a', '86a061', '789556']), (0, 1, 1), .04)
        quad([(x0 - 10, ya, za), (x0 - 10, yb, zb), (x0 - 10, -1, zb), (x0 - 10, -1, za)], '6f8a50', (-1, 0, 0), .04)
        quad([(x1 + 10, ya, za), (x1 + 10, yb, zb), (x1 + 10, -1, zb), (x1 + 10, -1, za)], '6f8a50', (1, 0, 0), .04)

    def hill_y(zz):
        for (za, ya), (zb, yb) in zip(profile, profile[1:]):
            if zb <= zz <= za:
                return ya + (yb - ya) * (za - zz) / (za - zb)
        return profile[-1][1]
    for k in range(30):
        zz = rng.uniform(profile[-1][0] + 2, profile[0][0] - 1)
        xx = rng.uniform(x0 - 8, x1 + 8)
        if abs(xx - CHURCH_X) < 9 and zz > hill_back - 4:
            continue
        kind = rng.random()
        if kind < .45:
            olive(xx, hill_y(zz) - .2, zz)
        elif kind < .8:
            cypress(xx, hill_y(zz) - .2, zz, rng.uniform(5, 8))
        else:
            umbrella_pine(xx, hill_y(zz) - .2, zz, rng.uniform(3.5, 5))
    # The flanks: two shelves of houses on each side, stepping up the rocky shoulders beyond the quay's ends.
    for side in (-1, 1):
        for k, (zf2, base) in enumerate(((-77.0, QUAY_Y + 1.6), (-88.0, QUAY_Y + 4.4))):
            xa, xb = (10.0 + 4 * k, 31.0) if side < 0 else (101.0, 122.0 - 4 * k)
            box(((xa + xb) / 2, (base - 2.0) / 2, zf2 - 5.5), (xb - xa, base + 2.0, 11.0), '7d7a5e')
            stone_wall(xa, xb, zf2, -1.0, base, 1)
            for xe, out in ((xa, -1), (xb, 1)):
                box((xe + out * .1, (base - 2.0) / 2, zf2 - 5.5), (.3, base + 2.0, 11.0), '9d9586')
            x = xa + .5
            while x < xb - 4.4:
                w = rng.uniform(4.4, 6.2)
                house(x, min(x + w, xb - .4), rng.choice([2, 3, 3]), rng.choice(WALLS), 'efe6d2', rng.choice(['2f5a4f', '7a4a32', '2b4459']), z_front=zf2 - 1.3, depth=6.0, base=base, simple=True)
                x += w + rng.choice([0, 0, .6])
        for k in range(3):
            cypress((32.6 if side < 0 else 99.4) + side * k * .2, QUAY_Y - .4 + k * .3, -78.5 - k * 2.2, 6.5 + k)


def church():
    """The parish church on the top terrace: a striped stone front with a rose window, and a campanile beside it."""
    zf, top, _, _ = TERRACES[-1]
    cx, z0 = CHURCH_X, zf - 1.6
    w, d, h = 9.0, 13.0, 9.5
    box((cx, top + h / 2, z0 - d / 2), (w, h, d), 'efe2c4')
    # Grey and white bands across the front, as on Ligurian churches.
    for k in range(int(h / .7)):
        if k % 2 == 0:
            box((cx, top + .35 + k * .7, z0 + .03), (w + .02, .35, .08), '8e9494')
    quad([(cx - w / 2 - .2, top + h, z0 + .1), (cx + w / 2 + .2, top + h, z0 + .1), (cx, top + h + 2.6, z0 + .1)], 'efe2c4', (0, 0, 1))
    box((cx, top + h + .05, z0 + .15), (w + .5, .25, .3), 'e2d8c2')
    for side in (-1, 1):
        m.limb((cx + side * (w / 2 + .2), top + h + .1, z0 + .2), (cx, top + h + 2.75, z0 + .2), .12, .12, 'e2d8c2', 4)
    # The roof: terracotta, low.
    gable_roof_side(cx - w / 2, cx + w / 2, z0, d, top + h, 2.4)
    # A round rose window, a tall arched door with steps and a pair of pilasters.
    for k in range(16):
        a, b = 2 * pi * k / 16, 2 * pi * (k + 1) / 16
        r = 1.05
        quad([(cx, top + h - 2.2, z0 + .12), (cx + r * cos(a), top + h - 2.2 + r * sin(a), z0 + .12), (cx + r * cos(b), top + h - 2.2 + r * sin(b), z0 + .12)], '2f4950' if k % 2 else '6b8aa0', (0, 0, 1))
        m.limb((cx + (r + .1) * cos(a), top + h - 2.2 + (r + .1) * sin(a), z0 + .14), (cx + (r + .1) * cos(b), top + h - 2.2 + (r + .1) * sin(b), z0 + .14), .09, .09, 'e2d8c2', 4)
    box((cx, top + 1.6, z0 + .1), (1.8, 3.2, .1), '5a3a2a')
    for k in range(9):
        a, b = pi * k / 9, pi * (k + 1) / 9
        m.limb((cx + 1.05 * cos(a), top + 3.2 + 1.05 * sin(a), z0 + .14), (cx + 1.05 * cos(b), top + 3.2 + 1.05 * sin(b), z0 + .14), .14, .14, 'e2d8c2', 4)
    quad([(cx - .9, top + 3.2, z0 + .13), (cx + .9, top + 3.2, z0 + .13), (cx, top + 4.1, z0 + .13)], '5a3a2a', (0, 0, 1))
    for side in (-1, 1):
        box((cx + side * 1.3, top + 2.1, z0 + .12), (.35, 4.2, .2), 'e2d8c2')
        box((cx + side * (w / 2 - .3), top + h / 2, z0 + .12), (.5, h, .2), 'e2d8c2')
    for k in range(3):
        box((cx, top + .08 + k * .12 - .3, z0 + .5 + (2 - k) * .3), (3.6 - k * .3, .14, .4), 'cfc8b8')
    # The campanile: a tall square bell tower with arched openings, a bell, a clock and a little pyramid roof.
    tx, tz, tw, th = cx + w / 2 + 2.3, z0 - 3.0, 3.0, 17.0
    box((tx, top + th / 2, tz), (tw, th, tw), 'e7c88f')
    for k in range(int(th / 3.4)):
        box((tx, top + 3.4 * (k + 1), tz), (tw + .16, .18, tw + .16), 'efe6d2')
    for face in range(4):
        ang = face * pi / 2
        ox, oz = sin(ang), cos(ang)
        def at(u, y, out=0.0):
            return (tx + ox * (tw / 2 + out) + oz * u, y, tz + oz * (tw / 2 + out) - ox * u)
        # The belfry arch: a dark opening with a stone arch over it.
        quad([at(-.75, top + th - 3.2, .02), at(.75, top + th - 3.2, .02), at(.75, top + th - 1.2, .02), at(-.75, top + th - 1.2, .02)], '2a2522', (ox, 0, oz))
        for k in range(8):
            a, b = pi * k / 8, pi * (k + 1) / 8
            quad([at(.75 * cos(a), top + th - 1.2 + .75 * sin(a), .02), at(.75 * cos(b), top + th - 1.2 + .75 * sin(b), .02), at(0, top + th - 1.2, .02)], '2a2522', (ox, 0, oz))
        # A clock face below the belfry.
        for k in range(12):
            a, b = 2 * pi * k / 12, 2 * pi * (k + 1) / 12
            quad([at(0, top + th - 4.4, .03), at(.6 * cos(a), top + th - 4.4 + .6 * sin(a), .03), at(.6 * cos(b), top + th - 4.4 + .6 * sin(b), .03)], 'f3efe4', (ox, 0, oz))
        m.limb(at(0, top + th - 4.4, .06), at(0, top + th - 3.95, .06), .03, .03, '2c3134', 3)
        m.limb(at(0, top + th - 4.4, .06), at(.3, top + th - 4.4, .06), .03, .03, '2c3134', 3)
    m.stack(tx, top + th - 2.4, tz, [(0, .1, .1), (.2, .45, .45), (.8, .5, .5), (.95, .1, .1)], ['b8892f', 'c99a52', 'a37a2a'], 10)
    box((tx, top + th + .1, tz), (tw + .5, .2, tw + .5), 'efe6d2')
    m.stack(tx, top + th + .2, tz, [(0, 2.2, 2.2), (2.6, .08, .08)], [rng.choice(TILES)], 4, .02, pi / 4)
    m.limb((tx, top + th + 2.7, tz), (tx, top + th + 3.6, tz), .04, .04, '2c3134', 3)
    m.limb((tx - .3, top + th + 3.3, tz), (tx + .3, top + th + 3.3, tz), .04, .04, '2c3134', 3)


def gable_roof_side(x0, x1, z_front, depth, eave, rise):
    """A roof whose gable faces the front (+z): two slopes falling to the sides."""
    base = rng.choice(TILES)
    xm = (x0 + x1) / 2
    zf, zb = z_front + .3, z_front - depth - .3
    for side in (-1, 1):
        xe = x0 - .4 if side < 0 else x1 + .4
        quad([(xe, eave, zf), (xm, eave + rise, zf), (xm, eave + rise, zb), (xe, eave, zb)], base, (side, 1, 0), .03)
        n = int(depth / .38)
        for i in range(n + 1):
            z = zf + (zb - zf) * i / n
            quad([(xe, eave + .005, z - .07), (xe, eave + .07, z), (xm, eave + rise + .07, z), (xm, eave + rise + .005, z - .07)], tint_hex(base, .88), (0, 1, -1), 0)
            quad([(xe, eave + .005, z + .07), (xe, eave + .07, z), (xm, eave + rise + .07, z), (xm, eave + rise + .005, z + .07)], tint_hex(base, .95), (0, 1, 1), 0)
    quad([(x1, eave, z_front - depth), (x0, eave, z_front - depth), (xm, eave + rise, z_front - depth)], 'efe2c4', (0, 0, -1))


SQUARE = (66.0, -93.0)
SQUARE_R = 12.5


def lane():
    # A cobbled lane between the fish house and the tackle shop, under a stone arch, up to the square.
    x0, x1 = 63.5, 68.0
    for j in range(9):
        for i in range(4):
            box((x0 + .55 + i * 1.12, QUAY_Y - .04, STREET_BACK - .5 - j), (1.05, .1, .94), rng.choice(['8f8d86', '9b968b', 'a39d90', '868780']), .04)
    for x in (x0 + .25, x1 - .25):
        box((x, QUAY_Y + 2.2, STREET_BACK - .2), (.5, 4.4, .6), 'c9c1ae')
    box(((x0 + x1) / 2, QUAY_Y + 4.65, STREET_BACK - .2), (x1 - x0, .6, .7), 'c9c1ae')
    quad([(x0, QUAY_Y + 4.95, STREET_BACK + .15), (x1, QUAY_Y + 4.95, STREET_BACK + .15), ((x0 + x1) / 2, QUAY_Y + 5.8, STREET_BACK + .15)], 'c9c1ae', (0, 0, 1))
    walk_rect(x0 + .15, SQUARE[1] + SQUARE_R - 1.5, x1 - .15, STREET_BACK + .7, QUAY_Y)


def placed(build, angle, radius):
    """Build into a fresh model facing +z at the origin, then turn it to face the square's centre from `angle`."""
    global m
    keep = m
    m = Model()
    build()
    part = m
    m = keep
    turn = angle + pi
    ca, sa = cos(turn), sin(turn)
    cx, cz = SQUARE[0] + radius * sin(angle), SQUARE[1] + radius * cos(angle)
    for p, n in zip(part.pos, part.norm):
        m.pos.append((cx + p[0] * ca + p[2] * sa, p[1], cz - p[0] * sa + p[2] * ca))
        m.norm.append((n[0] * ca + n[2] * sa, n[1], -n[0] * sa + n[2] * ca))
    m.col.extend(part.col)


def square():
    cx, cz = SQUARE
    # Cobbles laid in rings round the fountain, a kerb at the edge, and the walkable disc.
    def at(r, a, y):
        return (cx + r * sin(a), y, cz + r * cos(a))
    for ring in range(2, 12):
        r0, r1 = ring * 1.05 - .5 + .03, ring * 1.05 + .55 - .03
        n = int(2 * pi * ring * 1.05 / 1.05)
        for i in range(n):
            a0 = 2 * pi * (i + .5 * (ring % 2)) / n
            a1 = 2 * pi * (i + 1 + .5 * (ring % 2)) / n
            g0, g1 = a0 + .03 / r0, a1 - .03 / r0
            corners = [(r0, g1), (r0, g0), (r1, g0), (r1, g1)]
            quad([at(r, a, QUAY_Y + .03) for r, a in corners], rng.choice(['8f8d86', '9b968b', 'a39d90', '868780', '958f84']), (0, 1, 0), .04)
    pts = [(cx + (SQUARE_R - .9) * sin(2 * pi * i / 40), QUAY_Y, cz + (SQUARE_R - .9) * cos(2 * pi * i / 40)) for i in range(40)]
    for a, b in zip(pts, pts[1:] + pts[:1]):
        for tri in ([(cx, QUAY_Y, cz), a, b],):
            walk_faces.append([[round(p[0] / SCALE[0], 4), round(p[1] / SCALE[1], 4), round(p[2] / SCALE[2], 4)] for p in tri])
    # The fountain: a round stone basin with water, a pedestal and two tiers of bowls spilling over.
    m.stack(cx, QUAY_Y, cz, [(0, 2.0, 2.0), (.55, 2.0, 2.0), (.62, 2.15, 2.15), (.7, 2.1, 2.1), (.72, 1.85, 1.85), (.3, 1.85, 1.85)], ['b9b2a3', 'cfc8b8', 'd8d2c2', 'cfc8b8', 'b9b2a3'], 24)
    m.stack(cx, QUAY_Y + .5, cz, [(0, 1.85, 1.85), (.02, 1.85, 1.85)], ['7fb8bf'], 24)
    m.stack(cx, QUAY_Y + .5, cz, [(0, .35, .35), (1.3, .25, .25), (1.45, .9, .9), (1.6, 1.0, 1.0), (1.65, .85, .85)], ['cfc8b8', 'c2bba9', 'd8d2c2', 'cfc8b8'], 16)
    m.stack(cx, QUAY_Y + 2.12, cz, [(0, .82, .82), (.02, .82, .82)], ['8cc3c9'], 16)
    m.stack(cx, QUAY_Y + 2.1, cz, [(0, .15, .15), (.8, .11, .11), (.9, .45, .45), (1.0, .5, .5), (1.05, .4, .4)], ['cfc8b8', 'c2bba9', 'd8d2c2', 'cfc8b8'], 12)
    m.egg((cx, QUAY_Y + 3.35, cz), (.16, .22, .16), 'd8d2c2', 10)
    solid(cx, cz, 2.2, 2.2, True, QUAY_Y + 1)
    FOUNTAIN.append((cx, QUAY_Y + 3.3, cz))
    # Four lamps, two benches and tubs of flowers round the edge.
    for k in range(4):
        a = pi / 4 + k * pi / 2
        lamp_post(cx + (SQUARE_R - 1.6) * sin(a), QUAY_Y, cz + (SQUARE_R - 1.6) * cos(a))
    for a in (pi * .5, pi * 1.5):
        bx, bz = cx + (SQUARE_R - 1.5) * sin(a), cz + (SQUARE_R - 1.5) * cos(a)
        box((bx, QUAY_Y + .45, bz), (.45, .08, 1.8), 'a57d55')
        box((bx + .2 * sin(a), QUAY_Y + .75, bz), (.06, .4, 1.8), 'a57d55')
        solid(bx, bz, .3, .95, False, QUAY_Y + 1)
    for k in range(6):
        a = pi / 6 + k * pi / 3 + .3
        tx, tz = cx + (SQUARE_R - 1.4) * sin(a), cz + (SQUARE_R - 1.4) * cos(a)
        m.stack(tx, QUAY_Y, tz, [(0, .35, .35), (.5, .45, .45), (.55, .42, .42)], ['8a5f3c', '9c6c45'], 10)
        for j in range(5):
            b = j * 2 * pi / 5
            m.egg((tx + .22 * cos(b), QUAY_Y + .7, tz + .22 * sin(b)), (.18, .15, .18), rng.choice(['c94f5e', 'e8b34f', 'f2efe6', 'b46aa8']), 6)
        m.egg((tx, QUAY_Y + .62, tz), (.38, .14, .38), '5f8a4f', 8)
        solid(tx, tz, .45, .45, True, QUAY_Y + 1)
    # Market booths round the fountain: just for looking at, nothing for sale.
    for kind, angle in BOOTHS:
        placed(lambda kind=kind: booth(kind), angle, BOOTH_R)
        solid(cx + BOOTH_R * sin(angle), cz + BOOTH_R * cos(angle), 1.45, 1.45, True, QUAY_Y + 3)
    # A ring of the same houses round the square, every one facing the fountain; the lane comes in from the south.
    walls = ['e7b45a', 'e6a9a0', 'dd9a62', 'f0d9a8', 'c96a4a', 'b9c4a4', 'eebf86', 'd98f7e', 'e8c7a0', 'c27a4e']
    doors = ['2f5a4f', '9c3b32', '2b4459', '7a4a62', '2f3a3c']
    count = 10
    for k in range(count):
        a = radians_from_south(k, count)
        w = 6.2 + (k % 3) * .4
        floors = 3 + (k % 2)
        placed(lambda w=w, floors=floors, k=k: house(-w / 2, w / 2, floors, walls[k], 'efe9dc', doors[k % 5], z_front=0.0, depth=7.0), a, SQUARE_R + .2)


BOOTH_R = 7.4
BOOTHS = [('flowers', 1.05), ('rock', 2.05), ('puppets', pi), ('fruit', 4.23), ('whelks', 5.23)]


def booth(kind):
    """A market booth facing +z: timber frame, striped canopy, a counter and its goods."""
    stripes = {'flowers': ('e9e2cf', '5f8a4f'), 'rock': ('f3efe6', 'c94f5e'), 'puppets': ('e8c35a', '9c3b32'),
               'fruit': ('e9e2cf', 'd97a3a'), 'whelks': ('e9e2cf', '3f6f8a')}[kind]
    y = QUAY_Y
    if kind == 'puppets':
        # A tall striped puppet booth with a little stage window and a red curtain.
        for k in range(8):
            a, b = -.8 + 1.6 * k / 8, -.8 + 1.6 * (k + 1) / 8
            box(((a + b) / 2, y + 1.15, .4), (b - a, 2.3, .06), stripes[k % 2], .01)
            box(((a + b) / 2, y + 1.15, -.4), (b - a, 2.3, .06), stripes[k % 2], .01)
        for x in (-.8, .8):
            box((x, y + 1.15, 0), (.06, 2.3, .8), stripes[0], .01)
        box((0, y + 2.65, .44), (1.4, .7, .05), '9c3b32')
        box((0, y + 2.65, .47), (1.0, .5, .02), '2a2320')
        for dx in (-.35, .35):
            box((dx, y + 2.65, .48), (.28, .55, .02), 'b8463c')
        box((0, y + 3.05, 0), (1.7, .12, .9), stripes[1])
        m.stack(0, y + 3.1, 0, [(0, .55, .32), (.35, .05, .05)], [stripes[0]], 4, .02, pi / 4)
        # Two small puppets leaning out of the window.
        for dx, coat, hat in ((-.18, 'b8463c', 'e8c35a'), (.2, '3f6f8a', '2a2320')):
            m.limb((dx, y + 2.38, .47), (dx, y + 2.6, .5), .07, .06, coat)
            m.egg((dx, y + 2.7, .52), (.08, .09, .08), 'e8b58e')
            m.egg((dx, y + 2.8, .51), (.07, .05, .07), hat)
        return
    # Four posts, a counter across the front and a striped canopy that slopes down to the front.
    for x in (-1.25, 1.25):
        for z in (-.65, .65):
            m.limb((x, y, z), (x, y + 2.3 + (.25 if z < 0 else 0), z), .045, .045, '7a5c40', 5)
    box((0, y + .5, .55), (2.5, 1.0, .3), '8a6a4c')
    box((0, y + 1.03, .55), (2.62, .06, .42), 'c9a46b')
    box((0, y + .02, 0), (2.5, .04, 1.3), '7a6a55')
    for k in range(8):
        a, b = -1.4 + 2.8 * k / 8, -1.4 + 2.8 * (k + 1) / 8
        quad([(a, y + 2.6, -.8), (b, y + 2.6, -.8), (b, y + 2.25, .85), (a, y + 2.25, .85)], stripes[k % 2], (0, 1, .2), .02)
        for c in range(2):
            # A scalloped valance along the front edge.
            u0, u1 = a + (b - a) * c / 2, a + (b - a) * (c + 1) / 2
            quad([(u0, y + 2.25, .86), (u1, y + 2.25, .86), ((u0 + u1) / 2, y + 2.02, .87)], stripes[k % 2], (0, 0, 1), .02)
    top = y + 1.06
    if kind == 'flowers':
        for i, x in enumerate((-.9, -.45, 0, .45, .9)):
            m.stack(x, top, .55, [(0, .15, .15), (.25, .18, .18), (.26, .18, .18)], ['6e7478', '8a9094'], 10)
            hue = ['c94f5e', 'e8b34f', 'f2efe6', 'b46aa8', 'e07a5f'][i]
            for j in range(6):
                b = j * 2 * pi / 6
                m.limb((x, top + .2, .55), (x + .12 * cos(b), top + .5, .55 + .12 * sin(b)), .012, .012, '5f8a4f', 4)
                m.egg((x + .13 * cos(b), top + .54, .55 + .13 * sin(b)), (.07, .06, .07), hue, 6)
        for x in (-.8, .8):
            m.stack(x, y, -.2, [(0, .2, .2), (.4, .24, .24), (.42, .24, .24)], ['6e7478', '8a9094'], 10)
            for j in range(5):
                m.egg((x + .1 * cos(j * 1.3), y + .55, -.2 + .1 * sin(j * 1.3)), (.08, .07, .08), rng.choice(['c94f5e', 'e8b34f', 'f2efe6']), 6)
    elif kind == 'rock':
        # Jars of striped seaside rock and a tray of humbugs.
        for i, x in enumerate((-.85, -.3, .3, .85)):
            m.stack(x, top, .5, [(0, .15, .15), (.42, .15, .15), (.45, .1, .1), (.5, .1, .1)], ['c9dde0', 'c9dde0', '9c3b32'], 10)
            for j in range(4):
                b = j * 2 * pi / 4 + .4
                m.limb((x + .07 * cos(b), top + .05, .5 + .07 * sin(b)), (x + .07 * cos(b), top + .55, .5 + .07 * sin(b)), .025, .025, ['f2a7b8', 'f3efe6', '9fd3c7', 'f2c46b'][i], 6)
        box((0, top + .03, .3), (1.4, .06, .25), 'a57d55')
        for j in range(10):
            m.egg((-.6 + j * .13, top + .09, .3), (.05, .04, .05), 'e9e2cf' if j % 2 else '2a2320', 5)
    elif kind == 'fruit':
        # Tilted crates of apples, oranges and pears.
        for i, x in enumerate((-.85, 0, .85)):
            box((x, top + .1, .5), (.75, .2, .38), 'b48a5e')
            hue = ['b8463c', 'e8912f', 'a9b84a'][i]
            for j in range(9):
                m.egg((x - .26 + (j % 3) * .26, top + .25, .4 + (j // 3) * .1), (.09, .085, .09), hue, 6)
        for x in (-.7, .7):
            box((x, y + .25, -.25), (.8, .5, .5), 'a57d55')
    else:  # whelks and cockles
        box((0, top + .04, .55), (2.3, .08, .36), 'f3efe6')
        for i, x in enumerate((-.85, -.3, .3, .85)):
            m.stack(x, top + .08, .55, [(0, .17, .14), (.12, .19, .16), (.13, .19, .16)], ['f3efe6', 'e9e2cf'], 10)
            for j in range(5):
                m.egg((x - .1 + j * .05, top + .2, .55 + (j % 2) * .05 - .03), (.05, .04, .05), ['8a7a62', 'd8c7a2', '7a8a7a', 'c99a6a'][i], 5)
        m.stack(.95, y, -.3, [(0, .22, .22), (.6, .25, .25), (.62, .25, .25)], ['6e7478', '8a9094'], 10)
        # A chalk board on an easel at the side.
        box((-1.55, y + .8, .5), (.6, .8, .05), '2a2f2c')
        box((-1.55, y + .8, .53), (.5, .7, .01), '3b433f')
        for k in range(3):
            box((-1.55, y + 1.0 - k * .2, .54), (.36 - k * .06, .03, .01), 'e8e4da')


def radians_from_south(k, count):
    # Spread over the ring, leaving the south open for the lane.
    gap = .75
    return gap + (2 * pi - 2 * gap) * (k + .5) / count


FOUNTAIN = []


def town():
    quay()
    jetty()
    house(34.5, 41.5, 3, 'e7b45a', 'efe6d2', '2f5a4f')
    boatyard()
    house(50.5, 54.5, 4, 'e6a9a0', 'efe6d2', '7a4a32')
    fish_house()
    lane()
    house(68.0, 76.0, 3, 'f0d9a8', 'efe6d2', '9c3b32', shop='tackle', bay=True)
    house(76.0, 82.5, 4, 'dd9a62', 'efe6d2', '2f3a3c', shop='pub')
    house(82.5, 88.0, 3, 'c96a4a', 'efe6d2', '2f5a4f')
    house(88.0, 97.5, 4, 'eebf86', 'efe6d2', '2b4459')
    street_life()
    harbour_light()
    square()
    hill_houses()
    m.save('brindlemouth')
    door_leaf()
    (OUT / 'town_walk.json').write_text(json.dumps({'faces': walk_faces, 'obstacles': blockers, 'lamps': LAMPS, 'fountain': FOUNTAIN, 'tackle_door': DOOR['hinge'], 'lights': LIGHTS}, separators=(',', ':')))
    print('town: %d triangles, %d walk faces, %d obstacles' % (len(m.pos) // 3, len(walk_faces), len(blockers)))


if __name__ == '__main__':
    town()
