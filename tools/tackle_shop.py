"""Inside Brindlemouth's tackle shop: a cosy timber room with shelves, a counter and the baits on show.

Builds assets/tackle_room.glb (the room, floor at y=0, centred on the origin, the street door at +z on the right)
and one model per bait on display (bait_ragworm, bait_squid, bait_spinner), each standing on the origin, so the game
can lift and turn the one you point at. Same flat-shaded vertex-colour style as the cabin and the town.
Run: python3 tools/tackle_shop.py
"""
import random
import sys
from math import cos, sin, pi
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
import model_bay  # noqa: E402
from model_bay import Model  # noqa: E402

model_bay.rng = random.Random(5150)
rng = model_bay.rng

# Room bounds: x from -W to W, z from BACK to FRONT. The camera looks in from the front right, like the cabin.
W, BACK, FRONT, H = 3.2, -2.3, 2.1, 2.9


def box(m, c, s, color, var=.02):
    x, y, z = c
    a, b, d = [v / 2 for v in s]
    m.loft([[(x + i * a, y + j * b, z + k * d) for i, k in [(-1, -1), (1, -1), (1, 1), (-1, 1)]] for j in (-1, 1)], [color], var)


def room():
    m = Model()
    # Floorboards running front to back, and a rag rug by the door.
    x = -W
    while x < W - .01:
        box(m, (x + .15, -.03, (BACK + FRONT) / 2), (.29, .06, FRONT - BACK), rng.choice(['8a6a4c', '7f6045', '94724f', '86664a']), .03)
        x += .3
    box(m, (1.9, .005, 1.35), (1.3, .01, .8), 'a9504a', .05)
    box(m, (1.9, .008, 1.35), (1.0, .01, .55), 'd8b26a', .05)
    # The back wall and the left wall in painted tongue-and-groove, with a dado rail; the front and right stay open.
    box(m, (0, H / 2, BACK - .06), (2 * W + .12, H, .12), 'cfd8c6', .01)
    box(m, (-W - .06, H / 2, (BACK + FRONT) / 2), (.12, H, FRONT - BACK + .12), 'c5cfbb', .01)
    for k in range(int(2 * W / .2)):
        box(m, (-W + .1 + k * .2, .5, BACK + .005), (.02, 1.0, .02), 'b6c0ac', .0)
    box(m, (0, 1.02, BACK + .02), (2 * W, .06, .05), '7a5c40')
    box(m, (-W + .02, 1.02, (BACK + FRONT) / 2), (.05, .06, FRONT - BACK), '7a5c40')
    box(m, (0, .06, BACK + .02), (2 * W, .12, .04), '5a4535')
    # A low front sill so the open side reads as a cut through the wall.
    box(m, (0, .1, FRONT + .06), (2 * W + .12, .2, .12), '5a4535')

    # Back wall: shelves of tins, spools of line and boxes of hooks.
    for row, y in enumerate((1.35, 1.8, 2.25)):
        box(m, (-.9, y, BACK + .2), (3.6, .05, .34), '8a6a4c')
        for side in (-2.68, .88):
            box(m, (side, y - .1, BACK + .12), (.04, .16, .2), '5a4535')
        x = -2.55
        while x < .7:
            kind = rng.random()
            if kind < .4:
                m.stack(x, y + .025, BACK + .2, [(0, .08, .08), (.16, .08, .08), (.17, .06, .06)], [rng.choice(['b8463c', '3f6f8a', 'e8c35a', '5f8a4f']), 'c9c9c0'], 8)
            elif kind < .75:
                m.stack(x, y + .025, BACK + .2, [(0, .07, .07), (.03, .09, .09), (.11, .09, .09), (.14, .07, .07)], ['8a6a4c', rng.choice(['e9e2cf', 'a9c6cf', 'e8b34f']), '8a6a4c'], 10)
            else:
                box(m, (x, y + .07, BACK + .2), (.2, .14, .24), rng.choice(['c9a46b', 'b48a5e', '6f8a7a']))
            x += rng.uniform(.2, .3)
    # Right of the shelves, above the counter: three pairs of pegs where the rods for sale lie across the wall
    # (separate models, so the game can lift the one you point at), each with a small brass plate.
    for y in (1.45, 1.75, 2.05):
        for x in (1.25, 2.75):
            m.limb((x, y - .03, BACK), (x, y - .02, BACK + .2), .018, .015, '5a4535', 5)
            m.limb((x, y - .02, BACK + .18), (x, y + .04, BACK + .2), .014, .012, '5a4535', 5)
        box(m, (2.0, y - .08, BACK + .015), (.24, .04, .02), 'c9a24f')
    # A stuffed fish in a glass-fronted case over the rack, and a framed chart of the bay.
    box(m, (2.0, 2.55, BACK + .08), (1.1, .44, .12), '5a4535')
    box(m, (2.0, 2.55, BACK + .15), (.98, .32, .02), '9fc3c4')
    m.egg((2.0, 2.55, BACK + .17), (.36, .09, .02), '6f8a86', 8)
    m.egg((1.65, 2.55, BACK + .17), (.08, .1, .02), '6f8a86', 6)
    box(m, (-W + .04, 1.9, -.6), (.04, .7, 1.0), '7a5c40')
    box(m, (-W + .07, 1.9, -.6), (.02, .6, .9), 'e9dcb8')
    for k in range(5):
        m.egg((-W + .09, 1.75 + rng.uniform(0, .3), -.95 + k * .18), (.01, .06, .08), '7fb8bf', 6)
    # Nets and floats hung on the left wall, a lantern on a hook.
    for k in range(9):
        z = .2 + k * .17
        m.limb((-W + .1, 2.4, z), (-W + .14, 1.5 + .15 * sin(k), z + .05), .01, .01, '6f8a7a', 4)
    for k, z in enumerate((.35, .85, 1.3)):
        m.egg((-W + .18, 1.55 + .1 * k, z), (.09, .09, .09), ['d97a3a', 'f3efe6', 'b8463c'][k], 8)
    m.limb((-W + .05, 2.5, 1.6), (-W + .35, 2.5, 1.6), .02, .02, '2f3a3c', 4)
    m.stack(-W + .35, 2.05, 1.6, [(0, .1, .1), (.3, .12, .12), (.35, .05, .05)], ['2f3a3c', 'f0d58f'], 6)

    # The counter on the right, with a till, a brass bell and a jar of floats; the keeper stands behind it.
    cx, cz = 2.1, -1.05
    box(m, (cx, .48, cz), (1.8, .96, .6), '7a5c40')
    box(m, (cx, .99, cz), (1.95, .06, .7), 'b48a5e')
    for k in range(3):
        box(m, (cx - .6 + k * .6, .5, cz + .31), (.46, .7, .02), '6b5440')
    box(m, (cx + .55, 1.12, cz), (.4, .2, .32), '3f4a52')
    box(m, (cx + .55, 1.27, cz - .05), (.32, .12, .2), 'd9b25a')
    m.stack(cx - .2, 1.02, cz + .1, [(0, .07, .07), (.06, .02, .02), (.08, .04, .04)], ['d9b25a', 'a8873e'], 8)
    m.stack(cx - .6, 1.02, cz, [(0, .1, .1), (.25, .1, .1), (.27, .07, .07)], ['c9dde0', 'c9dde0'], 10)
    for k in range(5):
        m.egg((cx - .6 + .04 * cos(k * 1.3), 1.1 + k * .03, cz + .04 * sin(k * 1.3)), (.035, .035, .035), ['d97a3a', 'f3efe6'][k % 2], 6)

    # The bait case: a glass-topped display on legs in the middle of the floor, in brass and dark wood.
    case_x, case_z, cw, cd = -1.1, .05, 2.4, .8
    for dx in (-1, 1):
        for dz in (-1, 1):
            m.limb((case_x + dx * (cw / 2 - .08), 0, case_z + dz * (cd / 2 - .08)), (case_x + dx * (cw / 2 - .08), .6, case_z + dz * (cd / 2 - .08)), .04, .04, '5a4535', 5)
    box(m, (case_x, .65, case_z), (cw, .1, cd), '5a4535')
    box(m, (case_x, .705, case_z), (cw - .12, .01, cd - .12), 'e9dcb8')
    for k in range(4):
        for dz in (-1, 1):
            box(m, (case_x - cw / 2 + .06 + k * (cw - .12) / 3, .95, case_z + dz * (cd / 2 - .015)), (.03, .5, .03), 'c9a24f')
    # The glass itself is left clear; only the brass edges of the lid show.
    for dz in (-1, 1):
        box(m, (case_x, 1.21, case_z + dz * (cd / 2 - .015)), (cw, .03, .03), 'c9a24f')
        box(m, (case_x, .72, case_z + dz * (cd / 2 - .015)), (cw, .03, .03), 'c9a24f')
    # Little price cards in front of each dish.
    for k in range(3):
        x = case_x - cw / 3 + k * cw / 3
        box(m, (x, .74, case_z + .26), (.32, .06, .02), 'f3efe6')
    # Coolers on a low plinth by the left wall.
    box(m, (-2.3, .06, 1.35), (1.4, .12, 1.0), '6b5440')
    m.save('tackle_room')


def ragworm():
    m = Model()
    m.stack(0, 0, 0, [(0, .17, .12), (.06, .19, .14), (.065, .19, .14)], ['e9e2cf', 'e9e2cf'], 12)
    m.stack(0, .05, 0, [(0, .17, .12), (.01, .17, .12)], ['6b5440'], 12)
    for k in range(7):
        a = k * 2.2
        pts = [(.1 * cos(a + t * 1.6) * (1 - t * .3), .07 + .015 * sin(t * 9), .07 * sin(a + t * 1.6)) for t in (0, .33, .66, 1)]
        for p, q in zip(pts, pts[1:]):
            m.limb(p, q, .014, .012, ['b8463c', 'c94f5e', 'a33d35'][k % 3], 5)
    m.save('bait_ragworm')


def squid():
    m = Model()
    m.stack(0, 0, 0, [(0, .19, .12), (.04, .2, .13), (.045, .2, .13)], ['3f6f8a', '3f6f8a'], 4, .02, pi / 4)
    for k in range(5):
        x = -.12 + k * .06
        m.limb((x, .055, -.08), (x + .02, .06, .08), .022, .016, ['f3efe6', 'efe4c8'][k % 2], 5)
        m.egg((x + .02, .062, .07), (.02, .01, .02), 'e8b9a8', 5)
    m.save('bait_squid')


def spinner():
    m = Model()
    # A spinner on a little velvet stand: a glowing blade, a brass body and a treble hook.
    m.stack(0, 0, 0, [(0, .13, .13), (.05, .13, .13), (.055, .1, .1)], ['5a2e3a', '6b3848'], 12)
    m.limb((0, .055, 0), (0, .2, 0), .006, .006, '30373a', 4)
    m.limb((0, .2, 0), (0, .38, 0), .02, .016, 'd9b25a', 6)
    m.egg((.045, .33, 0), (.05, .085, .012), 'acf4d5', 8)
    m.egg((.045, .33, .004), (.03, .06, .012), 'e9fff4', 8)
    for k in range(3):
        a = k * 2 * pi / 3
        m.limb((0, .2, 0), (.03 * cos(a), .16, .03 * sin(a)), .006, .004, 'c9c9c0', 4)
    m.save('bait_spinner')


def rod(name, blank, grip, fittings, wraps, reel):
    """A rod for sale, standing upright on the origin (butt down), about 2.3 long: grip, reel, blank and guides."""
    m = Model()
    m.limb((0, .0, 0), (0, .05, 0), .026, .026, fittings, 8)
    m.limb((0, .05, 0), (0, .42, 0), .03, .026, grip, 8)
    m.limb((0, .42, 0), (0, .47, 0), .022, .022, fittings, 8)
    m.limb((0, .47, 0), (0, 2.3, 0), .016, .005, blank, 6)
    # The reel under the grip, its handle out to the side.
    m.limb((0, .27, 0), (0, .27, .045), .01, .01, fittings, 4)
    m.stack(0, .21, .085, [(0, .0, .0), (0, .065, .065), (.12, .065, .065), (.12, .0, .0)], [reel, reel, reel], 12, .02)
    m.egg((0, .27, .09), (.035, .035, .035), fittings, 8)
    m.limb((0, .27, .1), (.07, .3, .1), .008, .008, '30373a', 4)
    for k, y in enumerate((.75, 1.1, 1.42, 1.7, 1.95, 2.15, 2.28)):
        r = .02 - k * .002
        m.limb((0, y, 0), (0, y, r + .012), .004, .004, 'c9c9c0', 4)
        m.egg((0, y, r + .016), (.008, .008, .004), 'c9c9c0', 6)
        if wraps:
            m.limb((0, y - .015, 0), (0, y + .015, 0), .0175 - k * .0015, .0175 - k * .0015, wraps, 6)
    m.save(name)


if __name__ == '__main__':
    room()
    ragworm()
    squid()
    spinner()
    rod('rod_greenheart', '3d5a3c', 'c9a06b', 'b9b2a3', None, '3f4a52')
    rod('rod_splitcane', 'c99a52', 'd8b27a', '8a6a4c', '7a2a2a', '6b5440')
    rod('rod_brass', '1f3340', 'c9a06b', 'd9b25a', 'd9b25a', 'c99a3a')
    print('tackle shop: room, three bait displays and three rods')
