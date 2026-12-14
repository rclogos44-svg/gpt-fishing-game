"""Things for Grandad's shack, built in code in the game's flat painted style.

shack_stove.glb: a little cast-iron wood stove with a glowing fire door, a frying pan on top and its pipe going up.
It stands with its back to the shack's right-hand wall and its door facing into the room (-x).
"""
import sys
from math import cos, sin, pi
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from model_bay import Model  # noqa: E402

IRON, IRON_LIT, BRASS, FIRE = '2d2b29', '3a3734', 'b8914a', 'f29a3a'


def stove():
    m = Model()
    # Four short legs, the body, a lip round the top and the hot plate.
    for dx in (-.19, .19):
        for dz in (-.2, .2):
            m.limb((dx, 0, dz), (dx * .9, .14, dz * .9), .03, .025, IRON, 6)
    m.box((0, .38, 0), (.46, .5, .5), IRON)
    m.box((0, .64, 0), (.54, .04, .58), IRON_LIT)
    m.box((0, .67, 0), (.5, .02, .54), '1f1e1d')
    # The fire door on the room side: a frame, a little window glowing orange, a brass handle.
    m.box((-.235, .38, 0), (.02, .3, .32), IRON_LIT)
    m.box((-.247, .4, 0), (.01, .14, .22), FIRE)
    for k in range(3):
        m.box((-.25, .4, -.07 + k * .07), (.012, .15, .012), IRON)
    m.limb((-.26, .3, .12), (-.3, .3, .12), .012, .012, BRASS, 5)
    m.egg((-.3, .3, .12), (.02, .02, .02), BRASS, 6)
    # An ash pan drawer below the door.
    m.box((-.235, .19, 0), (.02, .06, .3), IRON_LIT)
    # The pipe: up from the back, a damper, a bend into the wall.
    m.limb((.14, .68, 0), (.14, 1.9, 0), .06, .06, IRON, 10)
    m.limb((.14, 1.2, -.075), (.14, 1.2, .075), .012, .012, BRASS, 4)
    m.limb((.14, 1.9, 0), (.32, 2.05, 0), .06, .06, IRON, 10)
    # A frying pan on the plate with a fish in it, and a kettle.
    m.stack(-.08, .68, -.08, [(0, .13, .13), (.04, .15, .15), (.045, .13, .13)], [IRON, IRON], 14)
    m.limb((-.08, .71, -.22), (-.08, .73, -.42), .015, .015, '4a3a2c', 5)
    m.egg((-.08, .73, -.08), (.1, .025, .04), 'c98a4a', 10)
    m.polygon([(-.18, .73, -.08), (-.22, .74, -.12), (-.22, .74, -.04)], 'b5793e', (0, 1, 0))
    m.stack(.12, .68, .14, [(0, .08, .08), (.1, .09, .09), (.14, .06, .06), (.16, .02, .02)], ['8f9a9a', '8f9a9a', '6f7878'], 12)
    m.limb((.05, .78, .14), (-.02, .82, .14), .012, .008, '6f7878', 4)
    # A stack of split logs beside it.
    for k in range(5):
        y = .05 + (k // 2) * .09
        z = -.38 + (k % 2) * .1
        m.limb((.05, y, z), (.25, y, z), .045, .045, '8a6142', 6)
        m.stack(.05, y - .045, z, [(0, .045, .045), (.002, .045, .045)], ['c9a074'], 6)
    m.save('shack_stove')


STONE = ['6f6a60', '7a7468', '665f56', '837c6f']
OAK, OAK_DARK, ROPE = '8a6142', '6a4a33', 'b59665'


def plans():
    """A little easel by the back wall holding grandad's shack plans: a big pinned sheet with drawings."""
    m = Model()
    m.limb((-.22, 0, .1), (-.06, 1.22, -.04), .025, .022, OAK, 6)
    m.limb((.22, 0, .1), (.06, 1.22, -.04), .025, .022, OAK, 6)
    m.limb((0, 0, -.22), (0, 1.15, -.06), .022, .02, OAK_DARK, 6)
    m.box((0, .5, .07), (.52, .04, .07), OAK_DARK)
    # The board, tilted back, with the plans pinned on.
    def on_board(x, y, d=0):
        return (x, .55 + y * .97, .06 - y * .23 - d)
    def sheet(x0, y0, x1, y1, col, d):
        m.polygon([on_board(x0, y0, d), on_board(x1, y0, d), on_board(x1, y1, d), on_board(x0, y1, d)], col, (0, .2, 1))
    sheet(-.3, 0, .3, .7, 'b38d5d', 0)
    sheet(-.26, .04, .26, .66, 'e8dcbc', .012)
    # Pencil lines: a shack with a basement and a big tank, in blue.
    for (a, b) in [((-.18, .3), (.18, .3)), ((-.18, .3), (-.18, .5)), ((.18, .3), (.18, .5)), ((-.2, .5), (0, .6)), ((0, .6), (.2, .5)),
                   ((-.2, .26), (.2, .26)), ((-.2, .1), (.2, .1)), ((-.2, .1), (-.2, .26)), ((.2, .1), (.2, .26))]:
        m.limb(on_board(a[0], a[1], .02), on_board(b[0], b[1], .02), .004, .004, '3d5f80', 4)
    m.box(on_board(0, .18, .02), (.3, .06, .004), '7fb0c2')
    for x, y in [(-.24, .64), (.24, .64), (-.24, .07), (.24, .07)]:
        m.egg(on_board(x, y, .025), (.012, .012, .012), 'c2453a', 6)
    m.save('shack_plans')


def trapdoor():
    """A square hatch in the shack floor with an iron ring: the way down to the basement."""
    m = Model()
    m.box((0, .012, 0), (.78, .024, .66), '4a3526')
    for k in range(4):
        m.box((-.27 + k * .18, .03, 0), (.165, .02, .6), ['8e6646', '84603f', '936b4a', '7d5a3c'][k])
    for z in (-.2, .2):
        m.box((0, .045, z), (.7, .012, .05), '3b3733')
    for j in range(12):
        a, b = 2 * pi * j / 12, 2 * pi * (j + 1) / 12
        m.limb((.05 * cos(a), .05, .1 + .05 * sin(a)), (.05 * cos(b), .05, .1 + .05 * sin(b)), .008, .008, '2b2826', 4)
    m.save('shack_trapdoor')


def plants():
    """Potted plants: a big fern in a crock in the corner, geraniums on the windowsill, a trailing ivy from the beam."""
    m = Model()
    def pot(x, y, z, r, h, col):
        m.stack(x, y, z, [(0, r * .75, r * .75), (h, r, r), (h, r * 1.06, r * 1.06), (h + .02, r * 1.06, r * 1.06), (h + .02, r * .9, r * .9)], [col, col, col, '4a3324'], 12)
    # Fern in the corner by the table.
    pot(1.86, 0, -1.5, .16, .3, 'b0653f')
    for j in range(11):
        a = 2 * pi * j / 11
        tip = (1.86 + .42 * cos(a), .62 + .1 * sin(3 * a), -1.5 + .3 * sin(a))
        m.limb((1.86, .3, -1.5), tip, .03, .006, ['4f7f45', '5d8f4f', '467640'][j % 3], 4)
    # Three geraniums on the sill under the window.
    for k, x in enumerate((-1.14, -.87, -.6)):
        pot(x, 1.25, -1.78, .055, .1, ['c47a4c', 'a8664a', 'c98d5e'][k])
        for j in range(5):
            a = 2 * pi * j / 5 + k
            m.egg((x + .04 * cos(a), 1.39, -1.78 + .03 * sin(a)), (.03, .03, .03), '4f8048', 6)
        m.egg((x, 1.44, -1.78), (.04, .03, .04), ['d6454a', 'e88aa0', 'f0d46a'][k], 7)
    # Ivy hanging off the front beam on the left.
    pot(-2.25, 2.0, .6, .09, .14, 'b47d52')
    for j in range(6):
        z = .5 + j * .04
        m.limb((-2.25, 2.1, z), (-2.2 + .05 * sin(j), 1.35 + .1 * (j % 3), z + .03), .015, .01, '527f45', 4)
        for k in range(4):
            m.egg((-2.22 + .04 * sin(j + k), 1.95 - k * .17, z + .02 * k), (.035, .02, .03), '5f924f', 6)
    m.save('shack_plants')


def bunting():
    """Painted flags strung across the roof beams and two strings of warm lights."""
    m = Model()
    flags = ['d9534b', 'f0c75a', '4f8fb5', 'f6efe0', '5e9a60']
    def string(a, b, sag, n, lights=False):
        pts = []
        for i in range(n + 1):
            t = i / n
            pts.append(tuple(a[k] + (b[k] - a[k]) * t for k in range(3)))
            pts[-1] = (pts[-1][0], pts[-1][1] - sag * 4 * t * (1 - t), pts[-1][2])
        for p, q in zip(pts, pts[1:]):
            m.limb(p, q, .006, .006, '4a3a2c', 4)
        for i, p in enumerate(pts[1:-1]):
            if lights:
                m.egg((p[0], p[1] - .05, p[2]), (.03, .04, .03), 'ffd27a', 6)
            else:
                d = (b[0] - a[0], b[2] - a[2]); L = (d[0] ** 2 + d[1] ** 2) ** .5; ux, uz = d[0] / L * .07, d[1] / L * .07
                m.polygon([(p[0] - ux, p[1], p[2] - uz), (p[0] + ux, p[1], p[2] + uz), (p[0], p[1] - .17, p[2])], flags[i % 5], (uz, 0, -ux))
    string((-2.38, 2.5, -1.85), (2.38, 2.5, 1.6), .32, 16)
    string((-2.38, 2.5, 1.6), (2.38, 2.5, -1.85), .3, 16)
    string((-2.38, 2.45, -1.0), (2.38, 2.45, -1.0), .2, 14, True)
    m.save('shack_bunting')


def armchair():
    """A deep, patched armchair with a footstool and a side table holding a mug, by the stove."""
    m = Model()
    cloth, patch = '7b4a52', 'b38a5a'
    m.box((0, .2, 0), (.62, .22, .6), '5e3a2e')
    m.box((0, .36, .03), (.5, .1, .5), cloth)
    m.box((0, .62, -.27), (.62, .62, .14), cloth)
    m.egg((0, .93, -.27), (.31, .07, .08), cloth, 10)
    for x in (-.29, .29):
        m.box((x, .42, 0), (.1, .26, .6), cloth)
        m.egg((x, .56, 0), (.06, .04, .3), cloth, 8)
    m.box((.1, .7, -.19), (.18, .16, .02), patch)
    m.box((-.12, .38, .1), (.2, .02, .16), '4f7f78')
    for x in (-.25, .25):
        for z in (-.25, .25):
            m.limb((x, 0, z), (x, .1, z), .025, .022, OAK_DARK, 5)
    # Footstool and a little table with a mug of tea.
    m.box((0, .14, .55), (.36, .16, .28), cloth)
    m.stack(.5, 0, -.15, [(0, .03, .03), (.45, .03, .03)], [OAK_DARK], 6)
    m.stack(.5, .45, -.15, [(0, .17, .17), (.03, .17, .17)], [OAK], 12)
    m.stack(.52, .48, -.12, [(0, .035, .035), (.08, .04, .04)], ['dfe6e2', 'c9d3cf'], 8)
    m.save('shack_armchair')


def chart():
    """A framed sea chart of the island waters and a ship in a bottle on a bracket, for the left-hand wall."""
    m = Model()
    # Built facing +x (into the room) on the plane x=0.
    m.box((0, 0, 0), (.04, .62, .82), '5a3e2b')
    m.box((.022, 0, 0), (.01, .54, .74), 'd9c79a')
    m.box((.03, -.02, .05), (.004, .3, .36), '9bb8b0')
    m.box((.031, .0, -.06), (.004, .16, .14), '8cab6f')
    for k in range(5):
        m.limb((.032, -.2 + k * .1, -.33), (.032, -.2 + k * .1 + .03, .33), .002, .002, 'a08a63', 3)
    m.egg((.034, .18, .26), (.004, .05, .05), 'b8914a', 8)
    # Bracket shelf and the bottle with its ship.
    m.box((.1, -.48, 0), (.2, .025, .5), OAK)
    m.limb((.0, -.62, 0), (.18, -.49, 0), .012, .012, OAK_DARK, 4)
    m.limb((.1, -.4, -.16), (.1, -.4, .14), .055, .055, 'b5d6cf', 10)
    m.limb((.1, -.4, .14), (.1, -.4, .22), .02, .02, 'b5d6cf', 6)
    m.box((.1, -.4, .225), (.03, .03, .02), 'a07850')
    m.box((.1, -.435, -.01), (.05, .025, .18), '6b3f2a')
    m.limb((.1, -.42, -.01), (.1, -.35, -.01), .004, .004, '3b2a1d', 3)
    m.polygon([(.1, -.42, -.07), (.1, -.36, -.02), (.1, -.42, .05)], 'f2ead8', (1, 0, 0))
    m.save('shack_chart')


def basement():
    """The stone basement under the shack: flagged floor, stone walls, beams, a ladder up and lanterns.
    The back wall is where the aquarium stands; the front and right walls are cut away for the view."""
    m = Model()
    W, D0, D1, H = 4.6, -2.95, 2.0, 2.85
    # Floor flags.
    for i in range(12):
        for j in range(7):
            x = -W + (i + .5) * (2 * W / 12); z = D0 + (j + .5) * ((D1 - D0) / 7)
            m.box((x, -.04, z), (2 * W / 12 - .03, .08, (D1 - D0) / 7 - .03), STONE[(i * 3 + j * 5) % 4])
    m.box((0, -.12, (D0 + D1) / 2), (2 * W + .3, .1, D1 - D0 + .2), '4c463f')
    # Back and left walls: courses of rough stone.
    for r in range(9):
        y = .16 + r * .32
        off = (r % 2) * .3
        x = -W - off
        k = 0
        while x < W:
            w = .62 + .18 * ((k * 7 + r) % 3) / 2
            x1 = min(W, x + w)
            if x1 > -W:
                m.box(((max(x, -W) + x1) / 2, y, D0 - .1), (x1 - max(x, -W) - .03, .29, .2), STONE[(k + r) % 4])
            x += w; k += 1
        z = D0 + off
        k = 0
        while z < D1:
            w = .6 + .2 * ((k * 5 + r) % 3) / 2
            z1 = min(D1, z + w)
            m.box((-W - .1, y, (z + z1) / 2), (.2, .29, z1 - z - .03), STONE[(k + r + 1) % 4])
            z += w; k += 1
        if r < 2:
            z = D0; k = 0
            while z < D1:
                w = .7
                z1 = min(D1, z + w)
                m.box((W + .1, y, (z + z1) / 2), (.2, .29, z1 - z - .03), STONE[(k + r + 2) % 4])
                z += w; k += 1
    # A beam along the top of the back wall and one down the left (the cross beams would hide the tank).
    m.box((0, H + .02, D0 + .1), (2 * W, .18, .2), OAK_DARK)
    m.box((-W + .1, H + .02, (D0 + D1) / 2), (.2, .18, D1 - D0), OAK_DARK)
    # The ladder up to the trapdoor, against the left wall at the front.
    lx, lz = -4.2, 1.15
    for dz in (-.24, .24):
        m.limb((lx + .3, 0, lz + dz), (lx, H + .2, lz + dz), .035, .035, OAK, 6)
    for k in range(9):
        t = (k + .5) / 9
        m.limb((lx + .3 * (1 - t), t * (H + .2), lz - .24), (lx + .3 * (1 - t), t * (H + .2), lz + .24), .022, .022, 'a07850', 5)
    m.box((lx + .05, H + .12, lz), (.9, .05, .8), '2a221b')
    # Lanterns on brackets either side.
    for x in (-3.9, 3.9):
        m.box((x, 2.1, D0 + .02), (.06, .06, .3), '3b3733')
        m.stack(x, 1.86, D0 + .2, [(0, .08, .08), (.03, .09, .09), (.25, .07, .07), (.28, .09, .09), (.33, .03, .03)], ['3b3733', 'ffcb78', '3b3733', '3b3733'], 8)
    # Barrels, a crate of shells and a coiled hose to keep the tank topped up.
    for x, z in ((3.95, 1.4), (3.4, 1.62)):
        m.stack(x, 0, z, [(0, .24, .24), (.08, .28, .28), (.32, .3, .3), (.56, .28, .28), (.64, .24, .24)], [OAK, OAK, OAK, OAK], 12)
        for y in (.1, .54):
            m.stack(x, y, z, [(0, .285, .285), (.04, .285, .285)], ['3b3733'], 12)
    m.box((3.9, .2, .7), (.5, .4, .4), 'a07850')
    for k in range(6):
        m.egg((3.75 + .06 * k, .42, .65 + .04 * (k % 3)), (.05, .03, .04), ['f2e3c6', 'e6a98f', 'd8c4a4'][k % 3], 6)
    for i in range(3):
        for j in range(16):
            a, b = 2 * pi * j / 16, 2 * pi * (j + 1) / 16
            r = .26 - .05 * i
            m.limb((-3.4 + r * cos(a), .05 + .04 * i, 1.55 + r * sin(a)), (-3.4 + r * cos(b), .05 + .04 * i, 1.55 + r * sin(b)), .025, .025, '5f8a7a', 5)
    m.save('basement_room')


def tank(name, x0, x1, base, top, z0, z1, stand):
    """The aquarium's frame, stand, sand, rocks and weed (the glass and water are drawn by the game).
    Fish swim in the box x0..x1, base..top, z0..z1."""
    m = Model()
    cx, cz, w, d = (x0 + x1) / 2, (z0 + z1) / 2, x1 - x0, z1 - z0
    if stand == 'wood':
        m.box((cx, base / 2, cz), (w + .1, base, d + .1), OAK_DARK)
        m.box((cx, base - .03, cz), (w + .16, .06, d + .16), OAK)
        n = max(2, round(w / .8))
        for k in range(n):
            m.box((x0 + (k + .5) * w / n, base / 2, z1 + .055), (w / n - .08, base - .16, .02), OAK)
            m.egg((x0 + (k + .5) * w / n, base / 2, z1 + .07), (.025, .025, .015), 'b8914a', 6)
    else:
        m.box((cx, base / 2, cz), (w + .3, base, d + .3), '6f6a60')
        m.box((cx, base - .03, z1 + .1), (w + .34, .06, .14), '837c6f')
    # Frame: corner posts and rails in dark iron.
    F = '2f3a3c'
    for x in (x0, x1):
        for z in (z0, z1):
            m.box((x, (base + top) / 2, z), (.06, top - base, .06), F)
    for y in (base, top):
        m.box((cx, y, z1), (w + .06, .06, .06), F)
        m.box((cx, y, z0), (w + .06, .06, .06), F)
        for x in (x0, x1):
            m.box((x, y, cz), (.06, .06, d + .06), F)
    if w > 6:
        for x in (cx - w / 6, cx + w / 6):
            m.box((x, (base + top) / 2, z1), (.05, top - base, .05), F)
    if stand != 'wood':
        m.box((cx, top + .1, cz), (w + .2, .14, d + .2), '6f6a60')
    # Back of the tank painted deep sea blue, then sand, rocks and weed.
    m.box((cx, (base + top) / 2, z0 + .02), (w - .04, top - base - .04, .02), '1f5f74')
    m.box((cx, base + .05, cz), (w - .04, .1, d - .04), 'd8c393')
    for k in range(int(w * 3)):
        t = (k * .618) % 1
        x = x0 + .15 + t * (w - .3)
        z = z0 + .15 + ((k * .37) % 1) * min(.5, d * .4)
        r = .08 + .1 * ((k * .29) % 1) * min(2.0, (top - base))
        m.egg((x, base + .1 + r * .4, z), (r * 1.2, r * .8, r), ['7f8178', '6a6e66', '95938a', '8a7f70'][k % 4], 7)
    for k in range(int(w * 4)):
        t = (k * .754) % 1
        x = x0 + .1 + t * (w - .2)
        z = z0 + .1 + ((k * .53) % 1) * (d * .7)
        h = (top - base) * (.3 + .45 * ((k * .41) % 1))
        for j in range(3):
            a = base + .1 + h * j / 3; b = base + .1 + h * (j + 1) / 3
            sx = .05 * sin(k + j * 1.7)
            m.limb((x + sx, a, z), (x - sx, b, z), .025 - j * .006, .018 - j * .005, ['3f7a4a', '4f8a4f', '6a8f3f', '9a5a4a'][k % 4], 5)
    # Shells and a little sunken chest in the big ones.
    for k in range(int(w * 2)):
        x = x0 + .2 + ((k * .83) % 1) * (w - .4)
        m.egg((x, base + .12, z1 - .2), (.04, .02, .035), ['f2e3c6', 'e6a98f', 'f0c9b5'][k % 3], 6)
    if w > 4:
        m.box((cx + w * .3, base + .22, z0 + .5), (.36, .22, .26), '6b4a30')
        m.box((cx + w * .3, base + .36, z0 + .5), (.38, .06, .28), '7d5a3c')
        m.egg((cx + w * .3, base + .4, z0 + .5), (.12, .04, .06), 'e2c35a', 8)
    m.save(name)


def grill():
    """Grandad's brick grill outside the shack: a low brick hearth with glowing coals, an iron grate with two fish on it,
    a little chimney hood, a bucket of charcoal and tongs on a hook. Built with its cooking side facing +z."""
    m = Model()
    BRICK = ['a2553c', '94503a', 'ad6146', '8a4734']
    # Brick hearth: courses of bricks, a gap at the front for the coals.
    for r in range(5):
        y = .06 + r * .12
        off = (r % 2) * .1
        for side in (-1, 1):
            for k in range(2):
                m.box((side * .42, y, -.27 + k * .27 + off * side), (.2, .11, .25), BRICK[(r + k) % 4])
        for k in range(4):
            x = -.33 + k * .22 + off
            if abs(x) < .45: m.box((x, y, -.36), (.21, .11, .18), BRICK[(r + k + 1) % 4])
    # A stone rim round the top, open in the middle over the grate.
    for x in (-.45, .45):
        m.box((x, .64, -.05), (.2, .05, .78), '8c8378')
    m.box((0, .64, -.36), (.7, .05, .16), '8c8378')
    # Coal bed and the glow.
    m.box((0, .38, 0), (.64, .04, .56), '2a2624')
    for k in range(14):
        x = -.26 + (k * .37 % 1) * .52; z = -.2 + (k * .61 % 1) * .4
        m.egg((x, .42, z), (.05, .035, .05), ['f29a3a', 'd9662e', '3a3330', 'ffc062'][k % 4], 6)
    # The grate, with two fish grilling on it.
    for k in range(8):
        m.limb((-.32, .55, -.24 + k * .07), (.32, .55, -.24 + k * .07), .008, .008, '2d2b29', 4)
    for x in (-.32, .32):
        m.limb((x, .55, -.27), (x, .55, .27), .01, .01, '2d2b29', 4)
    for k, (x, z) in enumerate(((-.12, -.08), (.14, .1))):
        m.egg((x, .58, z), (.15, .03, .05), ['c48a4e', 'b8793f'][k], 10)
        m.polygon([(x - .14, .59, z), (x - .21, .6, z - .04), (x - .21, .6, z + .04)], 'a86a35', (0, 1, 0))
        for j in range(3):
            m.limb((x - .08 + j * .06, .612, z - .04), (x - .05 + j * .06, .612, z + .04), .006, .006, '4a2e1c', 3)
    # A hood and chimney at the back to carry the smoke up.
    m.box((0, .78, -.4), (.5, .24, .05), '3a3734')
    m.limb((0, .9, -.4), (0, 1.45, -.4), .06, .05, '3a3734', 10)
    m.stack(0, 1.45, -.4, [(0, .09, .09), (.04, .09, .09), (.04, .05, .05)], ['2d2b29', '2d2b29'], 10)
    # Charcoal bucket and tongs.
    m.stack(.7, 0, .15, [(0, .12, .12), (.24, .14, .14), (.25, .13, .13)], ['5d6a6a', '5d6a6a'], 12)
    for k in range(5):
        m.egg((.66 + .03 * k, .25, .12 + .02 * (k % 2)), (.04, .03, .04), '2a2624', 6)
    m.limb((.52, .58, .2), (.56, .2, .32), .008, .008, '6f7878', 4)
    m.limb((.55, .58, .2), (.6, .2, .3), .008, .008, '6f7878', 4)
    # A little apron of sandstone between the house and the yard.
    for i in range(4):
        for j in range(4):
            m.box(((i-1.5)*.61, -.019, j*.55-.58), (.595, .06, .535),
                  ['b6a289', 'c1ae95', 'aa9b87', 'bba68b'][(i*3+j*5+j//2)%4])
    m.save('shack_grill')


TANKS = {
    # name: x0, x1, base, top, z0, z1, stand
    'tank_small': (-1.3, 1.3, .62, 1.72, -2.75, -1.75, 'wood'),
    'tank_big': (-2.6, 2.6, .5, 2.05, -2.8, -1.45, 'wood'),
    'tank_huge': (-4.3, 4.3, .22, 2.55, -2.8, -.95, 'stone'),
}


if __name__ == '__main__':
    stove()
    plans()
    trapdoor()
    plants()
    bunting()
    armchair()
    chart()
    basement()
    for k, v in TANKS.items():
        tank(k, *v)
    grill()
    print('shack things built')
