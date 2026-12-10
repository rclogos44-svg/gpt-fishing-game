"""Brindlemouth: an old British seaside town on the mainland, with a stone quay, a large timber jetty and a few shops.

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


def solid(x, z, rx, rz, round_shape=False, top=4.0):
    blockers.append([round(x / SCALE[0], 4), round(z / SCALE[2], 4), round(rx / SCALE[0], 4), round(rz / SCALE[2], 4), int(round_shape), round(top / SCALE[1], 4)])


def box(c, s, color, var=.02):
    x, y, z = c
    a, b, d = [v / 2 for v in s]
    m.loft([[(x + i * a, y + j * b, z + k * d) for i, k in [(-1, -1), (1, -1), (1, 1), (-1, 1)]] for j in (-1, 1)], [color], var)


def quad(pts, color, out, var=.02):
    m.polygon(pts, color, out, var)


# ---------------------------------------------------------------- the quay, the street and the land behind
def quay():
    # Cobbled street in rows of setts, with a granite kerb along the edge.
    for i in range(int((EAST - WEST) / 1.0)):
        x = WEST + i * 1.0
        for j in range(9):
            z = QUAY_FRONT - .55 - j
            shade = rng.choice(['8f8d86', '9b968b', 'a39d90', '868780', '958f84'])
            box((x + .5, QUAY_Y - .04, z), (.94, .1, .94), shade, .04)
    box(((WEST + EAST) / 2, QUAY_Y - .3, QUAY_FRONT - 4.6), (EAST - WEST, .5, 9.2), '6f6c66')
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
    # Granite steps down to the water by the jetty.
    for k in range(6):
        box((PIER[0] - 2.2, QUAY_Y - .32 - k * .36, QUAY_FRONT + .45 + k * .42), (2.4, .3, .5), 'b7b0a2', .03)
    # Land behind the houses rising to the hills, and rocky shoulders where the quay ends.
    box(((WEST + EAST) / 2, QUAY_Y - .6, -95), (EAST - WEST + 8, 1.2, 44), '6a6656')
    # Green hills climbing behind the square, in terraces.
    for k, (y, z, tone) in enumerate([(2.8, -116, '7f9a5c'), (4.6, -121, '73905a'), (6.4, -126, '6b8a57'), (8.2, -131, '769457')]):
        box(((WEST + EAST) / 2, y, z), (EAST - WEST + 40, 2.2 + k * .4, 6), tone, .06)
    for side, x0 in ((-1, WEST - 4), (1, EAST + 4)):
        for k in range(4):
            box((x0 + side * k * 4, 2.6 + k * 1.6, -98), (5, 2.2 + k * 1.6, 40), ['7f9a5c', '73905a', '6b8a57', '769457'][k], .06)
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
                box(((x0 + x1) / 2, deck_y - .1, z + .17), (x1 - x0, .12, .3), rng.choice(['b48a5e', 'a57d55', 'bf9668', '9d7550']), .03)
                z += .34
        else:
            x = x0
            while x < x1 - .05:
                box((x + .17, deck_y - .1, (z0 + z1) / 2), (.3, .12, z1 - z0), rng.choice(['b48a5e', 'a57d55', 'bf9668', '9d7550']), .03)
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
    for x, z in [(PIER[0] + .35, -48), (PIER[1] - .35, -56), (HEAD[0] + .35, PIER_END - 2.5), (HEAD[1] - .35, PIER_END - 2.5)]:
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


def window(x, y, z, w=.9, h=1.3, frame='f3efe4', glass='2f4950'):
    box((x, y, z + .05), (w + .14, h + .14, .08), frame)
    box((x, y, z + .08), (w, h, .04), glass, .01)
    box((x, y, z + .11), (w, .06, .04), frame)
    box((x, y, z + .11), (.05, h, .04), frame)
    box((x, y - h / 2 - .1, z + .14), (w + .3, .08, .2), 'd8d2c2')


def door(x, y, z, color, w=1.0, h=2.1):
    box((x, y + h / 2, z + .04), (w + .2, h + .12, .08), 'efe9dc')
    box((x, y + h / 2 - .05, z + .07), (w, h - .1, .06), color)
    for k in range(2):
        box((x, y + .5 + k * .9, z + .11), (w * .7, .6, .03), color, .06)
    # Fanlight over the door, and a brass knob.
    box((x, y + h + .25, z + .05), (w, .35, .06), '2f4950')
    m.egg((x + w * .3, y + 1.0, z + .13), (.04, .04, .03), 'd9b25a', 6)


def gable_roof(x0, x1, z_front, depth, eave, rise, roof, wall):
    zf, zb = z_front + .35, z_front - depth - .35
    zm = (zf + zb) / 2
    ridge = eave + rise
    over = .3
    # Slate courses: thin bands in slightly different greys, front and back.
    bands = 7
    for k in range(bands):
        t0, t1 = k / bands, (k + 1) / bands
        tone = rng.choice([roof, roof, '4d5862', '5d6872', '505b66'])
        for z_edge in (zf, zb):
            za, zc = z_edge + (zm - z_edge) * t0, z_edge + (zm - z_edge) * t1
            ya, yc = eave + rise * t0, eave + rise * t1
            out = (0, 1, 1 if z_edge == zf else -1)
            quad([(x0 - over, ya, za), (x1 + over, ya, za), (x1 + over, yc, zc), (x0 - over, yc, zc)], tone, out, .03)
            quad([(x0 - over, ya - .1, za), (x1 + over, ya - .1, za), (x1 + over, yc - .1, zc), (x0 - over, yc - .1, zc)], '3b444c', (0, -1, 0), .01)
    box(((x0 + x1) / 2, ridge + .05, zm), (x1 - x0 + 2 * over, .14, .3), '7c5a48')
    for x, side in ((x0, -1), (x1, 1)):
        quad([(x, eave, z_front), (x, eave, z_front - depth), (x, ridge - .05, zm)], wall, (side, 0, 0), .02)
    return ridge, zm


def chimney(x, z, base, top):
    box((x, (base + top) / 2, z), (.9, top - base, .6), 'a8664e', .05)
    box((x, top + .05, z), (1.0, .1, .7), 'c9b9a5')
    for dx in (-.22, .22):
        m.stack(x + dx, top + .1, z, [(0, .1, .1), (.35, .08, .08), (.4, .1, .1)], ['b9734f', 'a5623f'], 8)


def house(x0, x1, floors, wall, trim, door_color, roof='55606a', shop=None, bay=False, z_front=STREET_BACK, depth=7.0, base=QUAY_Y):
    w = x1 - x0
    top = base + floors * FLOOR
    box(((x0 + x1) / 2, (base + top) / 2, z_front - depth / 2), (w, top - base, depth), wall, .015)
    # A plinth, string courses between floors and quoins on the corners.
    box(((x0 + x1) / 2, base + .2, z_front + .03), (w + .04, .4, .12), '8c877c')
    for f in range(1, floors):
        box(((x0 + x1) / 2, base + f * FLOOR, z_front + .04), (w + .02, .1, .1), trim)
    for x in (x0 + .12, x1 - .12):
        for k in range(int((top - base) / .55)):
            box((x, base + .3 + k * .55, z_front + .03), (.3 if k % 2 else .22, .45, .1), 'ddd6c6', .03)
    cols = max(1, int(w / 2.3))
    xs = [x0 + w * (i + .5) / cols for i in range(cols)]
    door_x = xs[0] if shop is None else (x0 + x1) / 2
    for f in range(floors):
        y = base + f * FLOOR + 1.45
        for x in xs:
            if f == 0 and (shop is not None or abs(x - door_x) < .1):
                continue
            window(x, y, z_front, .85, 1.25 if f else 1.35)
    if shop is None:
        door(door_x, base, z_front, door_color)
        box((door_x, base + .06, z_front + .35), (1.3, .12, .5), 'b9b2a3')
    else:
        shopfront(x0, x1, base, z_front, shop, door_color, bay)
    ridge, zm = gable_roof(x0, x1, z_front, depth, top, 2.0 + w * .08, roof, wall)
    chimney(x0 + .7, zm, top, ridge + .9)
    if w > 6:
        chimney(x1 - .7, zm, top, ridge + .9)
    # A dormer in the front slope of the wider roofs.
    if w > 6.5:
        dx = (x0 + x1) / 2
        box((dx, top + .75, z_front - 1.2), (1.5, 1.3, 1.6), wall)
        window(dx, top + .8, z_front - .4, .7, .8)
        quad([(dx - 1, top + 1.4, z_front - .2), (dx + 1, top + 1.4, z_front - .2), (dx + 1, top + 2.0, z_front - 2.0), (dx - 1, top + 2.0, z_front - 2.0)], roof, (0, 1, 1))
    return top


def shopfront(x0, x1, base, zf, sign, color, bay):
    w = x1 - x0
    # Painted timber shopfront: pilasters, a stall riser, big display panes and a fascia board for the name.
    box(((x0 + x1) / 2, base + .4, zf + .12), (w - .5, .8, .16), color)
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
                 rng.choice(['3f5f63', '466a6c', '395659']), (side * 1.5, 1, 0), .03)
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
    ridge, zm = gable_roof(x0, x1, zf, 7, base + 4.0, 2.6, '55606a', 'e8e2d2')
    chimney(x1 - .9, zm, base + 4.0, ridge + .7)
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


def hill_houses():
    # A second row up the hill, seen over the roofs of the street.
    x = 33.0
    while x < 99:
        w = rng.uniform(5, 8)
        wall = rng.choice(['efe4c8', 'e8b9a8', 'a9c6cf', 'f3efe6', 'e9cf8f', 'cdd8be'])
        top = 4.0 + 2 * FLOOR
        box((x + w / 2, (2.5 + top) / 2, -88), (w - .2, top - 2.5, 6), wall)
        for k in range(max(1, int(w / 2.3))):
            window(x + w * (k + .5) / max(1, int(w / 2.3)), top - 1.3, -85, .8, 1.1)
        ridge, zm = gable_roof(x, x + w - .2, -85, 6, top, 2.3, rng.choice(['55606a', '5d6872', '4d5862']), wall)
        chimney(x + .6, zm, top, ridge + .8)
        x += w + rng.uniform(.2, 1.5)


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
    for ring in range(1, 12):
        r = ring * 1.05
        n = int(2 * pi * r / 1.05)
        for i in range(n):
            a = 2 * pi * (i + .5 * (ring % 2)) / n
            box((cx + r * sin(a), QUAY_Y - .04, cz + r * cos(a)), (.95, .1, .95), rng.choice(['8f8d86', '9b968b', 'a39d90', '868780', '958f84']), .04)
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
    # A ring of the same houses round the square, every one facing the fountain; the lane comes in from the south.
    walls = ['efe4c8', 'e8b9a8', 'a9c6cf', 'f3efe6', 'e9cf8f', 'cdd8be', 'efe4c8', 'a9c6cf', 'e8b9a8', 'f3efe6']
    doors = ['2f5a4f', '9c3b32', '2b4459', '7a4a62', '2f3a3c']
    count = 10
    for k in range(count):
        a = radians_from_south(k, count)
        w = 6.2 + (k % 3) * .4
        floors = 2 + (k % 2)
        placed(lambda w=w, floors=floors, k=k: house(-w / 2, w / 2, floors, walls[k], 'efe9dc', doors[k % 5], z_front=0.0, depth=7.0), a, SQUARE_R + .2)


def radians_from_south(k, count):
    # Spread over the ring, leaving the south open for the lane.
    gap = .75
    return gap + (2 * pi - 2 * gap) * (k + .5) / count


FOUNTAIN = []


def town():
    quay()
    jetty()
    house(34.5, 41.5, 2, 'efe4c8', 'd2c7a8', '2f5a4f')
    boatyard()
    house(50.5, 54.5, 3, 'e8b9a8', 'efe9dc', '9c3b32')
    fish_house()
    lane()
    house(68.0, 76.0, 2, 'f3efe6', 'd8d2c2', '9c3b32', shop='tackle', bay=True)
    house(76.0, 82.5, 3, 'e9cf8f', 'efe9dc', '2f3a3c', shop='pub')
    house(82.5, 88.0, 2, 'cdd8be', 'efe9dc', '7a4a62')
    house(88.0, 97.5, 2, 'f3efe6', 'd8d2c2', '2b4459')
    street_life()
    square()
    m.save('brindlemouth')
    (OUT / 'town_walk.json').write_text(json.dumps({'faces': walk_faces, 'obstacles': blockers, 'lamps': LAMPS, 'fountain': FOUNTAIN}, separators=(',', ':')))
    print('town: %d triangles, %d walk faces, %d obstacles' % (len(m.pos) // 3, len(walk_faces), len(blockers)))


if __name__ == '__main__':
    town()
