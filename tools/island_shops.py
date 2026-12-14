"""The home island's shop rooms and what's for sale in them, plus the boat shop's truck and trailer.

Builds (floor at y=0, centred on the origin, the door at +z on the right, like the tackle shop room):
- boat_room.glb: a tall timber boat shed with three cradles for the boats on show, oars and ropes on the walls.
- pet_room.glb: a bright pet shop with a counter, cushions, a hutch, a bird stand and a tank.
- clothes_room.glb: a clothing shop with rails, shelves of jumpers, a hat stand and a mirror.
- lure_spinner/fly/crab/jig.glb: the lures, each standing on the origin on a little stand (for the lure shop case).
- colour_silver/red/glow.glb: jars of lure paint (for the lure shop plinth).
- pet_dog, pet_rabbit, pet_parrot, pet_goldfish: the pets on show. hat_straw, hat_cap, hat_beanie, coat_oilskin,
  jumper_knit, boots_wader: the clothes on show.
- truck.glb and trailer.glb: an old pickup that backs a bought boat down the slipway on its trailer.
Same flat-shaded vertex-colour style as the rest. Run: python3 tools/island_shops.py
"""
import random
import sys
from math import cos, sin, pi
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
import model_bay  # noqa: E402
from model_bay import Model  # noqa: E402

model_bay.rng = random.Random(8812)
rng = model_bay.rng


def tint(color, f):
    r, g, b = (int(color[i:i + 2], 16) for i in (0, 2, 4))
    return '%02x%02x%02x' % tuple(max(0, min(255, int(v * f))) for v in (r, g, b))


def box(m, c, s, color, var=.02):
    x, y, z = c
    a, b, d = [v / 2 for v in s]
    m.loft([[(x + i * a, y + j * b, z + k * d) for i, k in [(-1, -1), (1, -1), (1, 1), (-1, 1)]] for j in (-1, 1)], [color], var)


def shell(m, W, BACK, FRONT, H, wall, wall_side, floor_colors, rail='7a5c40'):
    """Floorboards, a back wall and a left wall in tongue-and-groove with a dado rail; the front and right stay open."""
    x = -W
    while x < W - .01:
        box(m, (x + .15, -.03, (BACK + FRONT) / 2), (.29, .06, FRONT - BACK), rng.choice(floor_colors), .03)
        x += .3
    box(m, (0, H / 2, BACK - .06), (2 * W + .12, H, .12), wall, .01)
    box(m, (-W - .06, H / 2, (BACK + FRONT) / 2), (.12, H, FRONT - BACK + .12), wall_side, .01)
    for k in range(int(2 * W / .2)):
        box(m, (-W + .1 + k * .2, .5, BACK + .005), (.02, 1.0, .02), tint(wall, .88), .0)
    box(m, (0, 1.02, BACK + .02), (2 * W, .06, .05), rail)
    box(m, (-W + .02, 1.02, (BACK + FRONT) / 2), (.05, .06, FRONT - BACK), rail)
    box(m, (0, .06, BACK + .02), (2 * W, .12, .04), '5a4535')
    box(m, (0, .1, FRONT + .06), (2 * W + .12, .2, .12), '5a4535')
    box(m, (1.9 if W < 4 else W - 1.3, .005, FRONT - .75), (1.3, .01, .8), 'a9504a', .05)
    box(m, (1.9 if W < 4 else W - 1.3, .008, FRONT - .75), (1.0, .01, .55), 'd8b26a', .05)


def counter(m, cx, cz, w=1.8, top='b48a5e', body='7a5c40'):
    box(m, (cx, .48, cz), (w, .96, .6), body)
    box(m, (cx, .99, cz), (w + .15, .06, .7), top)
    for k in range(3):
        box(m, (cx - w / 3 + k * w / 3, .5, cz + .31), (w / 3 - .14, .7, .02), tint(body, .88))
    box(m, (cx + w / 2 - .35, 1.12, cz), (.4, .2, .32), '3f4a52')
    box(m, (cx + w / 2 - .35, 1.27, cz - .05), (.32, .12, .2), 'd9b25a')
    m.stack(cx - .2, 1.02, cz + .1, [(0, .07, .07), (.06, .02, .02), (.08, .04, .04)], ['d9b25a', 'a8873e'], 8)


def lamp(m, x, y, z):
    m.limb((x, y + .5, z), (x, y, z), .01, .01, '2f3a3c', 3)
    m.stack(x, y - .3, z, [(0, .1, .1), (.3, .14, .14), (.35, .05, .05)], ['2f3a3c', 'f0d58f'], 6)


def window_back(m, x, y, z, w=1.0, h=.8):
    box(m, (x, y, z + .03), (w + .14, h + .14, .06), '684d3c')
    box(m, (x, y, z + .06), (w, h, .02), '9fc3c4')
    box(m, (x, y, z + .08), (.04, h, .02), 'd0aa76')
    box(m, (x, y, z + .08), (w, .04, .02), 'd0aa76')


# ---------------------------------------------------------------- the boat shed
def boat_room():
    m = Model()
    W, BACK, FRONT, H = 6.0, -3.2, 3.0, 3.6
    shell(m, W, BACK, FRONT, H, 'd6cdb5', 'cbc2aa', ['8a6a4c', '7f6045', '94724f', '86664a'], '6b4f3a')
    # Three cradles across the floor, each under a boat on show (the game sets the boats on them).
    for x in (-3.6, 0.0, 3.6):
        for dz in (-1.1, 1.1):
            box(m, (x, .22, dz - .3), (1.2, .44, .22), '6b4f3a')
            m.stack(x, .44, dz - .3, [(0, .5, .1), (.06, .55, .1)], ['3a4044'], 4, .02, pi / 4)
        box(m, (x, .04, -.3), (.25, .08, 2.6), '5a4535')
        box(m, (x, .02, 1.65), (.7, .02, .36), 'f3efe6')
    # Oars crossed on the back wall, life rings, coils of rope, a ship's wheel and a lantern.
    for k in range(4):
        x = -5.2 + k * .55
        m.limb((x, .2, BACK + .15), (x + .4, 3.0, BACK + .15), .035, .03, 'c9a77a', 5)
        box(m, (x + .03, .45, BACK + .15), (.08, .55, .05), 'c9a77a')
    for x in (-1.8, 1.8):
        for j in range(16):
            a, b = 2 * pi * j / 16, 2 * pi * (j + 1) / 16
            color = 'e85a3a' if (j // 2) % 2 == 0 else 'f3efe6'
            m.limb((x + .32 * cos(a), 2.3 + .32 * sin(a), BACK + .1), (x + .32 * cos(b), 2.3 + .32 * sin(b), BACK + .1), .07, .07, color, 5)
    for j in range(8):
        a = j * pi / 4
        m.limb((0, 2.4, BACK + .12), (.55 * cos(a), 2.4 + .55 * sin(a), BACK + .12), .03, .03, '7a5c40', 4)
    for j in range(16):
        a, b = 2 * pi * j / 16, 2 * pi * (j + 1) / 16
        m.limb((.42 * cos(a), 2.4 + .42 * sin(a), BACK + .12), (.42 * cos(b), 2.4 + .42 * sin(b), BACK + .12), .04, .04, '8a6a4c', 4)
    for k in range(3):
        for j in range(12):
            r = .32 - k * .07
            a, b = 2 * pi * j / 12, 2 * pi * (j + 1) / 12
            m.limb((-W + .3 + r * cos(a), .05 + k * .05, -1.8 + r * sin(a)), (-W + .3 + r * cos(b), .05 + k * .05, -1.8 + r * sin(b)), .035, .035, 'c3a276', 4)
    window_back(m, 4.3, 2.4, BACK, 1.6, .9)
    window_back(m, -3.9, 2.6, BACK, 1.2, .7)
    for x in (-3.6, 0.0, 3.6):
        lamp(m, x, H - .4, -.3)
    # Tools on a bench by the left wall.
    box(m, (-W + .45, .45, .9), (.7, .9, 1.6), '7a5c40')
    box(m, (-W + .45, .92, .9), (.8, .06, 1.7), 'b48a5e')
    for k in range(4):
        m.limb((-W + .2, 1.4, .3 + k * .35), (-W + .2, 1.9, .3 + k * .35), .02, .02, '3a4044', 3)
    m.stack(-W + .5, .95, .5, [(0, .12, .12), (.2, .12, .12)], ['b8463c', 'b8463c'], 8)
    counter(m, W - 1.4, -2.2, 1.9)
    m.save('boat_room')


# ---------------------------------------------------------------- the pet shop
def pet_room():
    m = Model()
    W, BACK, FRONT, H = 3.4, -2.4, 2.2, 2.9
    shell(m, W, BACK, FRONT, H, 'f1e6c8', 'e9dcb8', ['9b7150', '8a6a4c', 'a57c58'])
    counter(m, 2.2, -1.2, 1.7, 'c9a77a', 'a9c7b8')
    # Shelves of tins and bags of feed, a cushion for the dog, a hutch for the rabbit, a perch, a tank on a stand.
    for row, y in enumerate((1.4, 1.85)):
        box(m, (-1.0, y, BACK + .2), (3.4, .05, .34), '8a6a4c')
        x = -2.55
        while x < .6:
            if rng.random() < .5:
                m.stack(x, y + .025, BACK + .2, [(0, .08, .08), (.18, .08, .08)], [rng.choice(['e8c35a', '3f6f8a', 'b8463c', '4fae6a']), 'c9c9c0'], 8)
            else:
                box(m, (x, y + .14, BACK + .2), (.22, .28, .16), rng.choice(['d9c08a', 'c9a46b', 'e9dcb8']))
            x += rng.uniform(.22, .32)
    box(m, (-2.2, .08, .55), (1.1, .16, .8), 'b8463c')
    m.egg((-2.2, .16, .55), (.5, .08, .35), 'c94f5e', 8)
    box(m, (-.6, .5, -1.7), (1.4, .6, .7), 'c9a77a')
    for k in range(7):
        m.limb((-1.25 + k * .22, .2, -1.34), (-1.25 + k * .22, .8, -1.34), .012, .012, '6b6b60', 3)
    for dx in (-.6, .6):
        m.limb((-.6 + dx, 0, -1.7), (-.6 + dx, .2, -1.7), .04, .04, '6b4f3a', 4)
    m.egg((-.6, .82, -1.7), (.75, .06, .4), 'e2c27a', 6)
    m.limb((1.0, 0, .9), (1.0, 1.5, .9), .03, .03, '6b4f3a', 4)
    m.limb((.7, 1.5, .9), (1.3, 1.5, .9), .025, .025, '6b4f3a', 4)
    m.stack(1.0, 0, .9, [(0, .25, .25), (.05, .25, .25)], ['6b4f3a'], 8)
    box(m, (-2.6, .4, -.9), (.8, .8, .6), '6b4f3a')
    box(m, (-2.6, 1.05, -.9), (.75, .5, .45), '9fd7d8', .01)
    box(m, (-2.6, .82, -.9), (.75, .04, .45), 'e9d39a')
    for k in range(3):
        m.limb((-2.8 + k * .2, .84, -.9), (-2.8 + k * .2, 1.0 + .1 * k, -.92), .01, .01, '4f7d45', 3)
    window_back(m, 1.0, 2.0, BACK, 1.1, .7)
    for x in (-1.0, 1.5):
        lamp(m, x, 2.7, 0)
    m.save('pet_room')


# ---------------------------------------------------------------- the clothing shop
def clothes_room():
    m = Model()
    W, BACK, FRONT, H = 3.4, -2.4, 2.2, 2.9
    shell(m, W, BACK, FRONT, H, 'dfe3d6', 'd4d9cb', ['8a6a4c', '7f6045', '94724f'])
    counter(m, 2.2, -1.2, 1.7, 'b48a5e', '3f6b6a')
    # Folded jumpers in cubbyholes on the back wall, two clothes rails, a hat stand, a long mirror and a bench.
    for i in range(6):
        for j in range(3):
            x, y = -2.8 + i * .5, 1.2 + j * .45
            box(m, (x, y, BACK + .2), (.48, .04, .36), '8a6a4c')
            box(m, (x, y + .1, BACK + .2), (.36, .16, .28), rng.choice(['3f6f8a', 'b8463c', 'e8d9b5', '4f7d45', '2f3a3c', 'd9b25a']))
    for x0 in (-2.4, -.4):
        for dx in (0, 1.4):
            m.limb((x0 + dx, 0, .35), (x0 + dx, 1.5, .35), .025, .025, 'c9c9c0', 4)
        m.limb((x0, 1.5, .35), (x0 + 1.4, 1.5, .35), .025, .025, 'c9c9c0', 4)
        for dx in (0, 1.4):
            m.limb((x0 + dx - .2, 0, .35), (x0 + dx + .2, 0, .35), .03, .03, 'c9c9c0', 4)
    box(m, (-W + .05, 1.1, 1.3), (.06, 1.8, .7), '7a5c40')
    box(m, (-W + .09, 1.1, 1.3), (.02, 1.65, .55), 'bcd3d6', .01)
    box(m, (1.0, .25, 1.2), (1.2, .1, .4), 'b48a5e')
    for dx in (-.5, .5):
        m.limb((1.0 + dx, 0, 1.2), (1.0 + dx, .22, 1.2), .03, .03, '6b4f3a', 4)
    window_back(m, 1.0, 2.0, BACK, 1.1, .7)
    for x in (-1.2, 1.4):
        lamp(m, x, 2.7, 0)
    m.save('clothes_room')


# ---------------------------------------------------------------- lures and paints
def stand(m):
    m.stack(0, 0, 0, [(0, .13, .13), (.05, .13, .13), (.055, .1, .1)], ['5a2e3a', '6b3848'], 12)
    m.limb((0, .055, 0), (0, .17, 0), .006, .006, '30373a', 4)


def treble(m, y):
    for k in range(3):
        a = k * 2 * pi / 3
        m.limb((0, y, 0), (.03 * cos(a), y - .04, .03 * sin(a)), .006, .004, 'c9c9c0', 4)
        m.limb((.03 * cos(a), y - .04, .03 * sin(a)), (.045 * cos(a), y - .01, .045 * sin(a)), .004, .003, 'c9c9c0', 4)


def lure_spinner():
    m = Model()
    stand(m)
    treble(m, .19)
    m.limb((0, .19, 0), (0, .38, 0), .02, .016, 'd9b25a', 6)
    m.egg((.045, .33, 0), (.05, .085, .012), 'e6ecef', 8)
    m.egg((.045, .33, .004), (.03, .06, .012), 'f7f9fa', 8)
    for k in range(3):
        m.egg((0, .22 + k * .04, 0), (.024, .018, .024), 'b8463c', 6)
    m.save('lure_spinner')


def lure_fly():
    m = Model()
    stand(m)
    m.limb((0, .17, 0), (0, .36, 0), .012, .01, 'c9c9c0', 4)
    m.limb((0, .17, 0), (.04, .15, 0), .006, .005, 'c9c9c0', 4)
    m.stack(0, .26, 0, [(0, .022, .022), (.08, .026, .026), (.1, .01, .01)], ['b8463c', 'e8c35a'], 8)
    for k in range(8):
        a = k * pi / 4
        m.limb((0, .33, 0), (.07 * cos(a), .22, .07 * sin(a)), .012, .002, ['f3efe6', 'b9c7c4', '6f8a7a'][k % 3], 3)
    m.egg((0, .36, 0), (.02, .02, .02), '2f3a3c', 5)
    m.save('lure_fly')


def lure_crab():
    m = Model()
    stand(m)
    m.egg((0, .22, 0), (.09, .04, .07), 'd9774a', 8)
    m.egg((0, .245, 0), (.07, .025, .055), 'e89a6a', 8)
    for side in (-1, 1):
        for k in range(3):
            m.limb((side * .06, .21, -.03 + k * .03), (side * .12, .18, -.05 + k * .04), .008, .006, 'c96a3e', 4)
        m.limb((side * .05, .22, .05), (side * .09, .24, .11), .012, .01, 'c96a3e', 4)
        m.egg((side * .09, .245, .13), (.025, .02, .03), 'd9774a', 5)
        m.egg((side * .025, .26, .065), (.01, .01, .01), '1d2a2c', 4)
    m.limb((0, .25, 0), (0, .36, 0), .006, .006, 'c9c9c0', 4)
    m.save('lure_crab')


def lure_jig():
    m = Model()
    stand(m)
    m.egg((0, .2, 0), (.035, .035, .035), '7f8a90', 8)
    m.egg((.012, .21, .028), (.01, .01, .006), 'e8c35a', 4)
    m.egg((-.012, .21, .028), (.01, .01, .006), 'e8c35a', 4)
    for k in range(10):
        a = k * pi / 5
        m.limb((0, .19, 0), (.05 * cos(a), .08, .05 * sin(a)), .01, .003, ['3f6f8a', 'e6ecef'][k % 2], 3)
    m.limb((0, .23, 0), (0, .36, 0), .008, .006, 'c9c9c0', 4)
    m.limb((0, .36, 0), (.04, .38, 0), .006, .006, 'c9c9c0', 4)
    m.save('lure_jig')


def paint_jar(name, color):
    m = Model()
    m.stack(0, 0, 0, [(0, .09, .09), (.16, .09, .09), (.18, .07, .07)], ['dfeef0', 'dfeef0'], 10)
    m.stack(0, .01, 0, [(0, .082, .082), (.12, .082, .082)], [color], 10)
    m.stack(0, .18, 0, [(0, .075, .075), (.05, .075, .075)], ['30373a'], 10)
    m.limb((.0, .13, .085), (.0, .07, .085), .03, .03, 'f3efe6', 4)
    m.save(name)


# ---------------------------------------------------------------- pets
def pet_dog():
    m = Model()
    fur, dark = 'c9955a', '8a5f36'
    m.egg((0, .38, 0), (.16, .15, .3), fur, 8)
    m.egg((0, .52, .28), (.12, .12, .13), fur, 8)
    m.egg((0, .49, .4), (.07, .06, .08), tint(fur, 1.1), 7)
    m.egg((0, .51, .48), (.025, .02, .02), '1d2a2c', 5)
    for side in (-1, 1):
        m.egg((side * .1, .58, .25), (.03, .09, .06), dark, 6)
        m.egg((side * .05, .56, .38), (.015, .015, .012), '1d2a2c', 4)
        for dz in (-.18, .16):
            m.limb((side * .08, .3, dz), (side * .08, 0, dz), .045, .04, fur, 6)
    m.limb((0, .45, -.28), (0, .62, -.42), .03, .02, fur, 5)
    m.stack(0, .45, .2, [(0, .1, .1), (.04, .1, .1)], ['b8463c'], 8)
    m.save('pet_dog')


def pet_rabbit():
    m = Model()
    fur = 'e9e2cf'
    m.egg((0, .14, 0), (.12, .12, .16), fur, 8)
    m.egg((0, .24, .13), (.08, .08, .08), fur, 8)
    for side in (-1, 1):
        m.egg((side * .035, .38, .12), (.02, .09, .03), fur, 6)
        m.egg((side * .035, .38, .13), (.012, .07, .015), 'e8b9a8', 5)
        m.egg((side * .045, .26, .19), (.012, .012, .01), '1d2a2c', 4)
    m.egg((0, .16, -.16), (.04, .04, .04), 'f7f4ec', 6)
    m.save('pet_rabbit')


def pet_parrot():
    m = Model()
    m.egg((0, .18, 0), (.06, .11, .06), '4fae6a', 8)
    m.egg((0, .31, .01), (.05, .05, .05), '4fae6a', 8)
    m.egg((0, .33, .03), (.04, .03, .03), 'e8c35a', 6)
    m.limb((0, .3, .05), (0, .27, .085), .018, .006, '30373a', 4)
    for side in (-1, 1):
        m.egg((side * .055, .17, -.01), (.02, .09, .04), '3f6f8a', 6)
        m.egg((side * .025, .33, .045), (.008, .008, .008), '1d2a2c', 4)
    m.limb((0, .1, -.04), (0, -.05, -.1), .03, .01, 'b8463c', 4)
    m.save('pet_parrot')


def pet_goldfish():
    m = Model()
    m.stack(0, 0, 0, [(0, .1, .1), (.06, .17, .17), (.2, .17, .17), (.28, .11, .11)], ['bfdfe0', 'bfdfe0', 'bfdfe0'], 12)
    m.stack(0, .02, 0, [(0, .15, .15), (.02, .15, .15)], ['e9d39a'], 12)
    m.egg((0, .14, 0), (.05, .03, .02), 'e8833a', 6)
    m.limb((-.05, .14, 0), (-.09, .16, 0), .02, .002, 'e8a33a', 4)
    m.save('pet_goldfish')


# ---------------------------------------------------------------- clothes
def hat_straw():
    m = Model()
    m.stack(0, 0, 0, [(0, .3, .3), (.03, .3, .3), (.04, .16, .16), (.2, .14, .14), (.22, .12, .12)], ['e2c27a', 'e2c27a', 'd9b56a', 'd9b56a'], 14)
    m.stack(0, .045, 0, [(0, .165, .165), (.05, .165, .165)], ['8a5f36'], 14)
    m.save('hat_straw')


def hat_cap():
    m = Model()
    m.egg((0, .02, 0), (.15, .13, .15), '3f6f8a', 10)
    m.egg((0, .0, .15), (.12, .015, .1), '35607a', 8)
    m.egg((0, .15, 0), (.02, .015, .02), 'f3efe6', 5)
    m.save('hat_cap')


def hat_beanie():
    m = Model()
    m.egg((0, .02, 0), (.15, .15, .15), 'b8463c', 10)
    m.stack(0, -.02, 0, [(0, .155, .155), (.07, .155, .155)], ['a33d35'], 10)
    m.egg((0, .18, 0), (.05, .05, .05), 'f3efe6', 6)
    m.save('hat_beanie')


def coat_oilskin():
    m = Model()
    yellow = 'e8c35a'
    m.limb((0, 1.0, 0), (0, 1.1, 0), .01, .01, 'c9c9c0', 3)
    m.limb((-.2, .98, 0), (.2, .98, 0), .015, .015, '6b4f3a', 3)
    m.stack(0, .2, 0, [(0, .26, .14), (.6, .24, .13), (.75, .2, .12), (.78, .08, .06)], [yellow, yellow, tint(yellow, .9)], 10)
    for side in (-1, 1):
        m.limb((side * .2, .92, 0), (side * .28, .4, 0), .07, .06, yellow, 6)
    for k in range(4):
        m.egg((.0, .3 + k * .15, .135), (.015, .015, .008), '30373a', 4)
    m.save('coat_oilskin')


def jumper_knit():
    m = Model()
    cream = 'e9e2cf'
    m.limb((0, .9, 0), (0, 1.0, 0), .01, .01, 'c9c9c0', 3)
    m.limb((-.2, .88, 0), (.2, .88, 0), .015, .015, '6b4f3a', 3)
    m.stack(0, .35, 0, [(0, .24, .12), (.45, .24, .12), (.52, .14, .1), (.55, .08, .08)], [cream, cream, tint(cream, .95)], 10)
    for side in (-1, 1):
        m.limb((side * .2, .82, 0), (side * .28, .4, 0), .065, .055, cream, 6)
    for k in range(5):
        m.limb((-.18, .45 + k * .08, .123), (.18, .45 + k * .08, .123), .012, .012, 'd9cfb7', 4)
    m.save('jumper_knit')


def boots_wader():
    m = Model()
    for side in (-1, 1):
        m.limb((side * .1, .05, 0), (side * .1, .55, 0), .07, .075, '3f5f4a', 8)
        m.egg((side * .1, .05, .06), (.075, .05, .12), '35503f', 8)
        m.stack(side * .1, .55, 0, [(0, .08, .08), (.05, .085, .085)], ['2f4a3a'], 8)
    m.save('boots_wader')


# ---------------------------------------------------------------- the truck and the trailer
def tyre():
    """A wheel centred on the axle, with the bright hub facing +X."""
    m = Model()
    def disc(x, end, radius, color):
        rings = [[(u,radius*cos(i*pi/8),radius*sin(i*pi/8)) for i in range(16)] for u in (x,end)]
        for i in range(16):
            j = (i+1)%16
            m.polygon([rings[0][i],rings[1][i],rings[1][j],rings[0][j]],color,(0,cos(i*pi/8),sin(i*pi/8)))
        m.polygon(rings[0],color,(-1,0,0))
        m.polygon(rings[1],color,(1,0,0))
    disc(-.11,.11,.48,'292c32')
    disc(.10,.128,.29,'d6c9a6')
    disc(.12,.14,.22,'455058')
    disc(.13,.157,.11,'c2b697')
    for i in range(5):
        a = i*2*pi/5
        m.egg((.142,.166*cos(a),.166*sin(a)),(.021,.029,.029),'ddd4bc',5)
    m.save('tow_wheel')


def truck():
    """An old rounded pickup in sea green, facing +z, its tow ball at the back (-z), standing on the origin."""
    m = Model()
    body, trim = '5f8f8a', 'efe6d2'
    # Tyres are attached and rolled by the launch animation.
    m.box((0, .52, 0), (1.5, .3, 3.4), '3a4044')
    # The bonnet and front wings, the cab, the bed with its tailgate.
    m.stack(0, .62, 1.05, [(0, .76, .7), (.45, .74, .68), (.62, .6, .6)], [body, body, tint(body, 1.05)], 10)
    for side in (-1, 1):
        m.egg((side * .62, .78, 1.1), (.2, .25, .5), body, 8)
        m.egg((side * .5, .92, 1.62), (.1, .1, .04), 'f3efd0', 6)
    m.box((0, .68, 1.72), (1.2, .3, .08), 'c9c9c0')
    for k in range(5):
        m.box((-.4 + k * .2, .95, 1.66), (.06, .3, .04), 'c9c9c0')
    m.box((0, 1.15, .15), (1.5, 1.1, 1.0), body)
    m.box((0, 1.52, .67), (1.3, .5, .03), '2f4950')
    for side in (-1, 1):
        m.box((side * .76, 1.45, .15), (.03, .45, .7), '2f4950')
        m.box((side * .77, 1.0, .15), (.02, .03, .6), trim)
    m.box((0, 1.74, .15), (1.55, .08, 1.08), tint(body, .9))
    m.box((0, .78, -1.0), (1.5, .52, 1.9), body)
    m.box((0, 1.04, -1.0), (1.32, .02, 1.72), '6b4f3a')
    m.box((0, .78, -1.96), (1.5, .52, .06), tint(body, .92))
    m.box((0, .5, -2.0), (1.6, .14, .14), 'c9c9c0')
    m.limb((0, .45, -2.0), (0, .45, -2.25), .03, .03, '30373a', 4)
    m.egg((0, .5, -2.27), (.05, .05, .05), 'c9c9c0', 6)
    m.save('truck')


def trailer():
    """A boat trailer: a steel A-frame with two wheels, rollers and padded bunks; its hitch at +z, standing on the origin."""
    m = Model()
    steel = '7f8a90'
    m.limb((0, .42, 2.6), (-.45, .42, .8), .05, .05, steel, 5)
    m.limb((0, .42, 2.6), (.45, .42, .8), .05, .05, steel, 5)
    for side in (-1, 1):
        m.limb((side * .45, .42, .8), (side * .45, .42, -2.2), .05, .05, steel, 5)
        m.box((side * .38, .6, -.6), (.12, .08, 2.8), '6b4f3a')
        m.egg((side * .72, .62, -.5), (.12, .1, .38), steel, 6)
    m.limb((-.72, .3, -.5), (.72, .3, -.5), .04, .04, steel, 4)
    for z in (.8, -.6, -2.0):
        m.limb((-.45, .42, z), (.45, .42, z), .04, .04, steel, 4)
    m.limb((0, .42, 2.6), (0, .42, 2.85), .04, .04, steel, 4)
    m.egg((0, .45, 2.85), (.06, .05, .06), '3a4044', 6)
    m.limb((0, .42, 2.3), (0, .95, 2.3), .03, .03, steel, 4)
    m.save('trailer')


if __name__ == '__main__':
    boat_room()
    pet_room()
    clothes_room()
    lure_spinner()
    lure_fly()
    lure_crab()
    lure_jig()
    paint_jar('colour_silver', 'e6ecef')
    paint_jar('colour_red', 'd8463c')
    paint_jar('colour_glow', 'acf4d5')
    pet_dog()
    pet_rabbit()
    pet_parrot()
    pet_goldfish()
    hat_straw()
    hat_cap()
    hat_beanie()
    coat_oilskin()
    jumper_knit()
    boots_wader()
    tyre()
    truck()
    trailer()
    print('island shops: three rooms, four lures, three paints, four pets, six clothes, a truck and a trailer')
