"""The outer isles and the camps on the old ones, in the harbor's model units (the game scales them like the coast).

Builds assets/isles.glb and assets/isles_walk.json (ground faces, obstacles and the places that do something):
- Gull Rock: a sea stack where gulls nest, ringed by a reef; reef fish bite more round it.
- Chapel Isle: a small chapel with a bell gable and cypresses; a spring runs from a stone spout at its landing,
  where you fill your water bottles from the boat.
- Pine Key: Grandad's old fishing camp (a fire ring to grill a fish on, a shack, crab pots, a drying rack).
- Lantern Point: a bench and a signpost by the lighthouse (its beam turns at night, in the game).
Kept apart from the coast model so building these never touches the islands already there.
Run: python3 tools/isles.py
"""
import json
import random
import sys
from math import cos, sin, pi
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
import model_bay  # noqa: E402
from model_bay import Model, OUT  # noqa: E402

rng = random.Random(4417)
model_bay.rng = rng
SCALE = (2.5, 1.9, 2.5)
m = Model()
ground = []
blockers = []

GULL_ROCK = (-18.0, 15.2)
CHAPEL = (29.6, -5.6)
PINE_KEY = (17.0, 6.0)
LANTERN = (10.0, -12.7)
FIRE = (15.55, 1.2, 6.85)


def grounded(build):
    """Run build() and keep the upward faces it made as ground (boats can't sail through, feet can stand on)."""
    start = len(m.pos)
    build()
    for i in range(start, len(m.pos), 3):
        if m.norm[i][1] > .055:
            ground.append([[round(v, 4) for v in p] for p in m.pos[i:i + 3]])


def solid(x, z, rx, rz, round_shape=False, top=100):
    blockers.append([round(x, 4), round(z, 4), round(rx, 4), round(rz, 4), int(round_shape), round(top, 4)])


def tint(color, f):
    r, g, b = (int(color[i:i + 2], 16) for i in (0, 2, 4))
    return '%02x%02x%02x' % tuple(max(0, min(255, int(v * f))) for v in (r, g, b))


def cypress(x, y, z, h):
    m.limb((x, y, z), (x, y + .2, z), .04, .03, '5a4535', 5)
    m.stack(x, y + .1, z, [(0, .1, .1), (h * .2, .22, .22), (h * .5, .2, .2), (h * .8, .12, .12), (h, .02, .02)], ['2f4a32', '34523a', '2b4630', '33503a'], 8)
    solid(x, z, .2, .2, True, y + h)


def gull(x, y, z, heading, k=1.7):
    c, s = cos(heading), sin(heading)

    def at(u, v, w):
        u, v, w = u * k, v * k, w * k
        return (x + u * c - w * s, y + v, z + u * s + w * c)
    m.egg(at(0, .06, 0), (.07 * k, .055 * k, .05 * k), 'f3efe6', 6)
    m.egg(at(.08, .12, 0), (.04 * k, .04 * k, .035 * k), 'f3efe6', 6)
    m.limb(at(.11, .12, 0), at(.15, .11, 0), .012 * k, .004 * k, 'e8b84a', 4)
    for side in (-1, 1):
        m.polygon([at(.05, .09, side * .045), at(-.1, .08, side * .05), at(-.12, .06, side * .02)], '8f98a0', (0, 1, 0))
    m.polygon([at(-.06, .07, -.02), at(-.06, .07, .02), at(-.14, .06, 0)], '2c3134', (0, 1, 0))


def crag(x, z, rx, rz, h, seed):
    """A broken rock stack: rings of jagged radius, stepping in like layered strata, a ragged top."""
    n = 11
    angles = [2 * pi * i / n + rng.uniform(-.12, .12) for i in range(n)]
    rings = []
    levels = [(-.5, 1.12), (.08, 1.08), (h * .22, .98), (h * .45, .9), (h * .62, .8), (h * .8, .62), (h * .93, .4), (h, .14)]
    for y, s in levels:
        rings.append([(x + rx * s * rng.uniform(.82, 1.12) * cos(a), y + rng.uniform(-.06, .06) * h, z + rz * s * rng.uniform(.82, 1.12) * sin(a)) for a in angles])
    m.loft(rings, ['4c5446', '5f6650', '9a9183', 'a39a8b', 'ada392', '978e80', 'b0a797'], .06)


def gull_rock():
    x0, z0 = GULL_ROCK

    def rocks():
        # The stack: two craggy peaks of layered rock, steep and broken, darker and weedy at the tide line.
        crag(x0, z0, 1.9, 1.6, 3.1, 0)
        crag(x0 + 1.6, z0 - .7, 1.15, 1.0, 2.0, 1)
        crag(x0 - 1.1, z0 + .8, 1.0, .9, 1.2, 2)
        for k in range(14):
            a = 2 * pi * k / 14 + rng.uniform(-.2, .2)
            r = rng.uniform(1.9, 2.6)
            m.egg((x0 + r * cos(a), rng.uniform(-.05, .15), z0 + r * .85 * sin(a)), (rng.uniform(.35, .75), rng.uniform(.2, .45), rng.uniform(.3, .6)), rng.choice(['8f877a', '7d7669', '9a9183']), 7)
        # The reef: flat ledges just awash, further out, dark with weed.
        for k in range(18):
            a = 2 * pi * k / 18 + rng.uniform(-.15, .15)
            r = rng.uniform(3.2, 4.6)
            m.egg((x0 + r * cos(a), -.08, z0 + r * .8 * sin(a)), (rng.uniform(.3, .6), .14, rng.uniform(.25, .5)), rng.choice(['5f6650', '6b6a52', '4f5a44']), 6)
    grounded(rocks)
    # Guano streaks down the upper rock, nests and the gulls themselves.
    for k in range(14):
        a = rng.uniform(0, 2 * pi)
        t = rng.uniform(.62, .9)
        r = .62 + (.8 - .62) * (.8 - t) / .18 if t < .8 else .4 + (.62 - .4) * (.93 - t) / .13
        m.polygon([(x0 + 1.9 * r * cos(a) * 1.02, 3.1 * t + .15, z0 + 1.6 * r * sin(a) * 1.02), (x0 + 1.9 * r * cos(a + .12) * 1.02, 3.1 * t + .1, z0 + 1.6 * r * sin(a + .12) * 1.02),
                   (x0 + 1.9 * (r + .15) * cos(a + .05) * 1.02, 3.1 * (t - .2), z0 + 1.6 * (r + .15) * sin(a + .05) * 1.02)], 'd9d4c6', (cos(a), .2, sin(a)), .03)
    tops = [(x0, 3.1 * .99, z0), (x0 + .35, 3.1 * .9, z0 + .3), (x0 - .4, 3.1 * .82, z0 - .5), (x0 + 1.6, 2.0 * .97, z0 - .7),
            (x0 + 1.75, 2.0 * .8, z0 - .25), (x0 - 1.1, 1.2 * .97, z0 + .8), (x0 - .15, 3.1 * .8, z0 + .65)]
    for k, (x, y, z) in enumerate(tops):
        if k % 2 == 0:
            m.stack(x, y - .03, z, [(0, .14, .14), (.05, .16, .16), (.06, .1, .1)], ['b8a77a', 'a8976a'], 8)
        gull(x, y, z, rng.uniform(0, 2 * pi))
    # An old iron day-mark on the summit: a pole with a red cage on top.
    sx, sy, sz = x0 + .05, 3.0, z0 - .05
    m.limb((sx, sy - .2, sz), (sx, sy + 1.6, sz), .035, .03, '3a3f42', 5)
    for k in range(4):
        a = k * pi / 2
        m.limb((sx + .16 * cos(a), sy + 1.3, sz + .16 * sin(a)), (sx, sy + 1.75, sz), .015, .015, 'b8463c', 3)
        m.limb((sx + .16 * cos(a), sy + 1.3, sz + .16 * sin(a)), (sx + .16 * cos(a + pi / 2), sy + 1.3, sz + .16 * sin(a + pi / 2)), .015, .015, 'b8463c', 3)
    # Kelp lying on the water round the reef.
    for k in range(12):
        a = rng.uniform(0, 2 * pi)
        r = rng.uniform(2.6, 5)
        x, z = x0 + r * cos(a), z0 + r * .8 * sin(a)
        m.polygon([(x, .03, z), (x + .3, .03, z + .1), (x + .45, .03, z - .05), (x + .15, .03, z - .12)], rng.choice(['6b6a3a', '7a7440', '5d5f35']), (0, 1, 0), .05)


def isle_body(x, z, rx, rz, high):
    """A small rounded island: a sand skirt, rocks, a grassy top (like the old isles, its own seed)."""
    n = 20
    angles = [i * 2 * pi / n for i in range(n)]
    rad = [rng.uniform(.9, 1.08) for i in angles]
    relief = [rng.uniform(-.12, .12) for i in angles]
    rings = []
    for y, s, f in [(-.6, 1.12, 0), (.12, 1.06, .25), (.33, .98, .5), (high * .69, .9, 1), (high, .79, 1), (high + .08, .69, .25)]:
        rings.append([(x + rx * s * r * cos(a), y + d * f, z + rz * s * r * sin(a)) for a, r, d in zip(angles, rad, relief)])
    grounded(lambda: m.loft(rings, ['c0a67d', 'e5c996', '8b7771', 'ac9586', '91a35e'], .075))
    for i in range(14):
        a = rng.random() * 2 * pi
        m.egg((x + rx * cos(a), .15, z + rz * sin(a)), (rng.uniform(.18, .6), rng.uniform(.16, .4), rng.uniform(.2, .5)), rng.choice(['9f9287', 'c8b69e', '9b8d83']), 7)
    for i in range(30):
        a = rng.random() * 2 * pi
        r = .6 * rng.random() ** .5
        xx, zz = x + r * rx * cos(a), z + r * rz * sin(a)
        for j in range(3):
            v = j * 2.1
            m.polygon([(xx - .04, high + .09, zz), (xx + .07, high + .09, zz + .05), (xx + .11 * cos(v), high + rng.uniform(.25, .4), zz + .1 * sin(v))], rng.choice(['83974e', 'd0b870', 'bdc47b']), (0, 1, 0))


def chapel_isle():
    x0, z0 = CHAPEL
    high = 1.0
    isle_body(x0, z0, 3.3, 2.8, high)
    top = high + .06
    # The chapel: pale rose walls, a gable to the south with a round window and a door, a terracotta roof
    # and a bell gable on the front with its bell.
    cx, cz, w, d, h = x0 + .2, z0 - .3, 1.3, 1.9, 1.15
    m.box((cx, top + h / 2, cz), (w, h, d), 'ecc9b4')
    m.box((cx, top + .1, cz), (w + .06, .2, d + .06), 'cfc6b2')
    front = cz + d / 2
    m.polygon([(cx - w / 2, top + h, front), (cx + w / 2, top + h, front), (cx, top + h + .55, front)], 'ecc9b4', (0, 0, 1))
    m.polygon([(cx - w / 2, top + h, cz - d / 2), (cx + w / 2, top + h, cz - d / 2), (cx, top + h + .55, cz - d / 2)], 'ecc9b4', (0, 0, -1))
    tile = 'b65a3c'
    for side in (-1, 1):
        xe = cx + side * (w / 2 + .12)
        m.polygon([(xe, top + h - .05, front + .12), (cx, top + h + .57, front + .12), (cx, top + h + .57, cz - d / 2 - .12), (xe, top + h - .05, cz - d / 2 - .12)], tile, (side, 1, 0), .03)
        for k in range(9):
            z = front + .12 - (d + .24) * k / 8
            m.polygon([(xe, top + h - .04, z - .03), (xe, top + h, z), (cx, top + h + .61, z), (cx, top + h + .57, z - .03)], tint(tile, .86), (0, 1, -1), 0)
    m.box((cx, top + .42, front + .015), (.36, .8, .04), '5a3a2a')
    m.box((cx, top + .9, front + .03), (.5, .06, .06), 'cfc6b2')
    for k in range(10):
        a, b = 2 * pi * k / 10, 2 * pi * (k + 1) / 10
        m.polygon([(cx, top + h + .1, front + .02), (cx + .14 * cos(a), top + h + .1 + .14 * sin(a), front + .02), (cx + .14 * cos(b), top + h + .1 + .14 * sin(b), front + .02)], '2f4950' if k % 2 else '6b8aa0', (0, 0, 1))
    for side in (-1, 1):
        m.box((cx + side * .3, top + .6, cz - d / 2 + .5), (.02, .35, .2), '2f4950')
        m.box((cx + side * (w / 2 + .005), top + .62, cz), (.02, .38, .22), '2f4950')
    # The bell gable: a little wall over the front with an arched opening and a bronze bell.
    by = top + h + .55
    m.box((cx, by + .3, front - .05), (.5, .6, .1), 'ecc9b4')
    m.box((cx, by + .62, front - .05), (.56, .05, .14), 'cfc6b2')
    m.box((cx, by + .25, front + .005), (.22, .32, .02), '2a2522')
    m.stack(cx, by + .16, front - .05, [(0, .03, .03), (.04, .08, .08), (.15, .08, .08), (.19, .03, .03)], ['b8892f', 'c99a52', 'a37a2a'], 8)
    m.limb((cx, by + .66, front - .05), (cx, by + .9, front - .05), .012, .012, '2c3134', 3)
    m.limb((cx - .07, by + .82, front - .05), (cx + .07, by + .82, front - .05), .012, .012, '2c3134', 3)
    solid(cx, cz, w / 2 + .1, d / 2 + .1, False, top + h)
    for x, z, hh in [(x0 - 1.1, z0 - .9, 2.3), (x0 - 1.5, z0 + .1, 1.8), (x0 + 1.5, z0 - 1.0, 2.0)]:
        cypress(x, top - .02, z, hh)
    # A path of flat stones from the landing up to the chapel door.
    for k in range(5):
        t = k / 4
        m.egg((cx + .05 * sin(k), top - .02 + (1 - t) * -.0, front + .2 + (1 - t) * .9), (.16, .03, .12), 'cfc6b2', 6)
    # The landing on the south side, at the water: a stone quay, two steps and the spring's spout in its back wall.
    lz = z0 + 2.75
    grounded(lambda: m.box((cx, .32, lz), (1.5, .25, .8), 'b5ad9d'))
    m.box((cx, .05, lz), (1.56, .5, .86), '6f6c5a')
    m.box((cx, .5, lz - .55), (1.5, .6, .3), 'a8a092')
    m.box((cx, .82, lz - .55), (1.6, .06, .36), 'cfc8b8')
    # The spout: a carved stone face with water falling into a basin, and a niche over it.
    m.egg((cx, .62, lz - .38), (.1, .1, .05), 'd9d1bf', 8)
    m.limb((cx, .6, lz - .33), (cx, .6, lz - .26), .025, .02, '8a9094', 5)
    m.limb((cx, .6, lz - .26), (cx, .48, lz - .22), .02, .016, 'bfe3ea', 5)
    m.stack(cx, .45, lz - .22, [(0, .16, .1), (.07, .18, .12), (.08, .15, .1)], ['cfc8b8', 'cfc8b8'], 10)
    m.stack(cx, .52, lz - .22, [(0, .15, .09), (.005, .15, .09)], ['8cc3c9'], 10)
    for side in (-1, 1):
        m.limb((cx + side * .7, .44, lz + .38), (cx + side * .7, .75, lz + .38), .035, .035, '3a3f42', 5)
    for k in range(2):
        m.box((cx + .9, .25 - k * .12, lz + .15 - k * .2), (.3, .08, .4), 'b5ad9d')


def pine_key_camp():
    fx, fy, fz = FIRE
    # Grandad's fire ring: a circle of stones round ash and half-burnt logs, a flat stone to sit on and a log bench.
    for k in range(9):
        a = 2 * pi * k / 9
        m.egg((fx + .26 * cos(a), fy + .03, fz + .26 * sin(a)), (.08, .06, .07), rng.choice(['8f877a', '9f9287', '7d7669']), 6)
    m.stack(fx, fy - .01, fz, [(0, .22, .22), (.02, .2, .2)], ['3a3530'], 10)
    for k in range(3):
        a = k * 2 * pi / 3 + .3
        m.limb((fx + .17 * cos(a), fy + .02, fz + .17 * sin(a)), (fx - .02 * cos(a), fy + .1, fz - .02 * sin(a)), .028, .02, '5a4030', 5)
        m.egg((fx - .02 * cos(a), fy + .1, fz - .02 * sin(a)), (.03, .02, .03), '2a2522', 4)
    # A tripod with a blackened pot hanging over the fire.
    for k in range(3):
        a = k * 2 * pi / 3
        m.limb((fx + .32 * cos(a), fy, fz + .32 * sin(a)), (fx, fy + .55, fz), .012, .012, '6b5440', 4)
    m.limb((fx, fy + .55, fz), (fx, fy + .36, fz), .004, .004, '2c3134', 3)
    m.stack(fx, fy + .26, fz, [(0, .05, .05), (.04, .08, .08), (.1, .07, .07)], ['2c3134', '34393c'], 8)
    m.limb((fx - .6, fy + .08, fz + .25), (fx - .6, fy + .08, fz - .35), .07, .07, '7a5c40', 6)
    solid(fx, fz, .34, .34, True, fy + .4)
    solid(fx - .6, fz - .05, .1, .32, False, fy + .2)
    # The shack: an old plank lean-to with a tin roof, a stool and nets hung on its side.
    sx, sz = 18.75, 6.95
    w, d, h = .8, .62, .62
    m.box((sx, fy + h / 2, sz), (w, h, d), '7a5c40')
    for k in range(6):
        m.box((sx - w / 2 + .07 + k * (w - .14) / 5, fy + h / 2, sz + d / 2 + .005), (.11, h, .015), rng.choice(['8a6a4c', '7a5c40', '93714f']))
    m.box((sx - .12, fy + .27, sz + d / 2 + .015), (.2, .42, .015), '3a2e26')
    m.polygon([(sx - w / 2 - .08, fy + h + .12, sz - d / 2 - .08), (sx + w / 2 + .08, fy + h + .12, sz - d / 2 - .08), (sx + w / 2 + .08, fy + h - .04, sz + d / 2 + .12), (sx - w / 2 - .08, fy + h - .04, sz + d / 2 + .12)], '8a989a', (0, 1, 1), .03)
    for k in range(5):
        x = sx - w / 2 + k * w / 4
        m.limb((x, fy + h + .125, sz - d / 2 - .08), (x, fy + h - .035, sz + d / 2 + .12), .008, .008, '6f7c7e', 3)
    m.polygon([(sx + w / 2 + .01, fy + .1, sz - .2), (sx + w / 2 + .01, fy + .1, sz + .22), (sx + w / 2 + .01, fy + .52, sz + .18), (sx + w / 2 + .01, fy + .55, sz - .18)], '6f8a7a', (1, 0, 0), .05)
    solid(sx, sz, w / 2 + .05, d / 2 + .05, False, fy + h)
    # Crab pots stacked by the path, a coil of rope, and a rack of fish drying in the sun.
    for k, (x, z, y) in enumerate([(15.0, 7.75, 0), (15.32, 7.85, 0), (15.16, 7.8, .15)]):
        m.box((x, fy + y + .07, z), (.28, .14, .2), '6f6a4e')
        for j in range(3):
            m.limb((x - .14, fy + y + .14, z - .1 + j * .1), (x + .14, fy + y + .14, z - .1 + j * .1), .006, .006, 'c9a46b', 3)
    solid(15.16, 7.8, .3, .15, False, fy + .3)
    for x in (18.2, 19.0):
        m.limb((x, fy, 5.95), (x, fy + .55, 5.95), .02, .02, '6b5440', 4)
    m.limb((18.2, fy + .53, 5.95), (19.0, fy + .53, 5.95), .015, .015, '6b5440', 4)
    for k in range(4):
        x = 18.32 + k * .18
        m.limb((x, fy + .53, 5.95), (x, fy + .46, 5.95), .003, .003, 'd9c9a0', 3)
        m.egg((x, fy + .36, 5.95), (.025, .09, .015), rng.choice(['b9c4c9', 'c8b48a', 'aab8bd']), 6)
    solid(18.6, 5.95, .45, .05, False, fy + .5)
    # Pot buoys bobbing round the island, red and white, where the pots lie.
    for k in range(4):
        a = .5 + k * 1.45
        x, z = PINE_KEY[0] + 5.6 * cos(a), PINE_KEY[1] + 4.8 * sin(a)
        m.egg((x, .02, z), (.09, .08, .09), 'b8463c', 8)
        m.limb((x, .05, z), (x, .3, z), .01, .01, '3a3f42', 3)
        m.box((x, .3, z), (.08, .05, .01), 'f3efe6')


def lantern_point():
    # A bench looking out over the bay, and a signpost by the path to the lighthouse.
    bx, by, bz = 11.55, 2.88, -10.75
    m.box((bx, by + .17, bz), (.62, .03, .17), 'a57d55')
    m.box((bx, by + .3, bz - .08), (.62, .12, .025), 'a57d55')
    for dx in (-.26, .26):
        m.box((bx + dx, by + .08, bz), (.03, .17, .17), '2c3134')
    solid(bx, bz, .34, .12, False, by + .4)
    px, pz = 9.2, -10.6
    m.limb((px, by - .05, pz), (px, by + .7, pz), .02, .02, '6b5440', 4)
    m.box((px + .12, by + .62, pz), (.3, .08, .02), 'e8dfc8')
    m.box((px + .12, by + .62, pz + .012), (.24, .02, .005), '2b4459')
    solid(px, pz, .06, .06, True, by + .7)
    # Wildflowers along the lighthouse path.
    for k in range(18):
        x = rng.uniform(8.6, 11.6)
        z = rng.uniform(-11.6, -10.4)
        if abs(x - 10) < .75:
            continue
        m.egg((x, by + .05, z), (.05, .04, .05), rng.choice(['f2efe6', 'e8b34f', 'c94f5e', 'b46aa8']), 5)


def main():
    gull_rock()
    chapel_isle()
    pine_key_camp()
    lantern_point()
    m.save('isles')
    sx, sz = CHAPEL[0] + .2, CHAPEL[1] + 2.75
    places = {
        'gull_rock': [GULL_ROCK[0] * SCALE[0], GULL_ROCK[1] * SCALE[2]],
        'chapel': [CHAPEL[0] * SCALE[0], CHAPEL[1] * SCALE[2]],
        # Where a boat lies to fill bottles at the spring: just off the landing.
        'spring': [sx * SCALE[0], (sz + 1.4) * SCALE[2]],
        'fire': [FIRE[0] * SCALE[0], FIRE[1] * SCALE[1], FIRE[2] * SCALE[2]],
        'lantern': [LANTERN[0] * SCALE[0], (2.84 + 4.4 + .52) * SCALE[1], LANTERN[1] * SCALE[2]],
    }
    (OUT / 'isles_walk.json').write_text(json.dumps({'faces': ground, 'obstacles': blockers, 'places': places}, separators=(',', ':')))
    print('isles: %d triangles, %d ground faces, %d obstacles' % (len(m.pos) // 3, len(ground), len(blockers)))


if __name__ == '__main__':
    main()
