"""Boats for the Brindlemouth boatyard, cooler upgrades and the filleting knife, in the skiff's flat-shaded style.

The boats keep the Marigold's inside (floor, benches, the cooler's place and the angler's seat) so everything that
happens on board works the same; they differ in length, hull colours and what stands at the bow.
Run: python3 tools/fleet.py
"""
import random
import sys
from math import cos, sin, pi
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
import model_bay  # noqa: E402
from model_bay import Model  # noqa: E402

model_bay.rng = random.Random(4417)


def hull(m, stretch, colors, floor, deck_tones, bench):
    """The skiff's hull, with the bow stretched by `stretch` (1 is the Marigold) and its own paint."""
    outline = [(-2.05, -.48), (-1.83, -.78), (-.95, -.9), (.36, -.9), (1.25, -.66), (1.95, -.29), (2.34, 0), (1.95, .29), (1.25, .66), (.36, .9), (-.95, .9), (-1.83, .78), (-2.05, .48)]
    outline = [(x * stretch if x > 0 else x, z) for x, z in outline]
    bow = 2.34 * stretch

    def rim(scale, y):
        return [(x * scale, y + .13 * (abs(x) / bow) ** 2 + .09 * max(0, x / bow) ** 4, z * scale) for x, z in outline]
    rings = [rim(s, y) for s, y in [(.72, -.28), (.91, .08), (.98, .34), (1, .44), (1.01, .63), (1.025, .68)]]
    for j, color in enumerate(colors):
        a = (rings + [rim(.93, .65)])[j]
        b = (rings[1:] + [rim(.93, .65), rim(.82, .16)])[j]
        for i in range(len(a)):
            k = (i + 1) % len(a)
            m.polygon([a[i], a[k], b[k], b[i]], color, (a[i][0], 1 if j >= 5 else .05, a[i][2]), .015)
    m.polygon(rim(.82, .16), floor, (0, 1, 0))
    for j in range(-3, 4):
        z = j * .17
        m.box((-.19 + .5 * (stretch - 1), .21, z), (3.10 * (1 + .3 * (stretch - 1)) - .11 * abs(j), .055, .158), deck_tones[j % 3])
    for x in (-1.34, .12, 1.20):
        w = 1.48 if x < 1 else 1.02
        m.box((x, .56, 0), (.38, .12, w), bench[0])
        m.box((x, .632, 0), (.34, .035, w + .025), bench[1])
    # Ribs and fenders as on the skiff.
    for xx in [-1.56, -.87, -.33, .62, 1.03]:
        for ss in [-1, 1]:
            ww = .76 if abs(xx) < 1 else .67
            m.limb((xx, .23, ss * (ww - .16)), (xx, .62, ss * ww), .042, .038, bench[1], 6)
    for x in [-1.48, -.78, .72]:
        for z in [-1, 1]:
            m.limb((x, .72, .78 * z), (x - .04, .43, .89 * z), .025, .022, 'ead19c')
            m.egg((x - .04, .33, .91 * z), (.095, .21, .095), '293f4a')
    return bow


def puffin():
    # A longer clinker launch in green and cream, with a stubby mast and a furled tan sail at the bow.
    m = Model()
    bow = hull(m, 1.18, ['2a3d36', '2f6a55', 'efe3c4', '2f6a55', 'f2d9a6', 'e0b47a', 'b78a5a'], '9d6b45', ['c99258', 'd8a46c', 'cf9c63'], ['8f6a48', 'e9c48e'])
    # Clinker laps: thin pale strakes along the outside.
    for k in range(3):
        y = .05 + k * .17
        for i in range(12):
            a = -1.9 + i * (bow + 1.6) / 12
            b = a + (bow + 1.6) / 12
            for s in (-1, 1):
                w = lambda x: .9 * (1 - max(0, x / bow) ** 2) * (.8 + .2 * k / 2)
                m.limb((a, y, s * (w(a) + .03)), (b, y, s * (w(b) + .03)), .012, .012, 'f6ecd2', 4)
    m.box((-2.1, .24, 0), (.26, .66, .26), '263d44')
    m.egg((-2.14, .64, 0), (.28, .24, .3), '2f5550')
    m.limb((1.85, .2, 0), (1.85, 3.2, 0), .06, .045, 'b48a5e', 7)
    m.limb((1.85, 1.1, 0), (.6, 1.1, 0), .035, .03, 'b48a5e', 6)
    for k in range(5):
        x = 1.75 - k * .24
        m.egg((x, 1.12, 0), (.17, .13 + .02 * (k % 2), .14), 'c9824e' if k % 2 else 'd39a62', 7)
    m.limb((1.85, 3.2, 0), (bow - .05, .75, 0), .008, .008, 'e3d6b0', 3)
    m.limb((1.85, 3.2, 0), (-1.9, .75, 0), .008, .008, 'e3d6b0', 3)
    m.save('puffin')


def kittiwake():
    # A little motor fishing boat: navy and red with a white cuddy at the bow, a mast light and a working stern.
    m = Model()
    bow = hull(m, 1.32, ['1f2c3a', 'a7392e', 'f0ebe0', '24384f', 'f3e3c0', 'd9b27c', 'a97a4e'], '8c6142', ['b98552', 'c99561', 'bf8a58'], ['7d5a3d', 'e7c18a'])
    # A low cuddy, kept under the rod's reach: white walls, a navy roof and round portholes.
    x0, x1 = 1.55, bow - .45
    m.box(((x0 + x1) / 2, .78, 0), (x1 - x0, .7, 1.05), 'f2efe6')
    m.box(((x0 + x1) / 2, 1.16, 0), (x1 - x0 + .14, .08, 1.18), '24384f')
    m.box((x0 - .01, .78, 0), (.04, .5, .5), '2f4950')
    for s in (-1, 1):
        for k in range(2):
            m.egg((x0 + .3 + k * .42, .85, s * .53), (.08, .08, .03), 'c9a35a', 8)
            m.egg((x0 + .3 + k * .42, .85, s * .545), (.055, .055, .02), '2f4950', 8)
    m.limb(((x0 + x1) / 2, 1.2, 0), ((x0 + x1) / 2, 2.4, 0), .03, .025, 'f2efe6', 6)
    m.egg(((x0 + x1) / 2, 2.43, 0), (.05, .06, .05), 'ffd68d', 6)
    # A bigger inboard engine box at the stern, a fish hatch and a rubbing strake of red.
    m.box((-1.85, .42, 0), (.6, .4, .8), '24384f')
    m.box((-1.85, .63, 0), (.62, .04, .82), 'f2efe6')
    m.box((-2.12, .25, 0), (.08, .4, .2), '2c3134')
    for s in (-1, 1):
        m.limb((-2.0, .7, s * .55), (bow - .2, .78, s * .1), .02, .02, 'a7392e', 4)
    m.save('kittiwake')


def coolers():
    for name, body, walls, lid_tone, latch in [('cooler_tin', '5b6a70', '8d9ca2', 'e8ecea', 'c9a35a'), ('cooler_ice', '27496b', 'e9eef0', 'f6f8f6', '3f6f9e')]:
        m = Model()
        m.box((0, .032, 0), (.70, .05, .45), body)
        for x in [-.33, .33]:
            m.box((x, .205, 0), (.04, .30, .45), walls)
        for z in [-.205, .205]:
            m.box((0, .205, z), (.62, .30, .04), walls)
        for x in [-.22, .22]:
            m.box((x, .31, .241), (.058, .105, .035), latch)
        # Corner caps on the tin cooler, a blue band round the ice chest.
        if name == 'cooler_tin':
            for x in (-.33, .33):
                for z in (-.205, .205):
                    m.box((x, .205, z), (.07, .31, .07), '4b575c')
        else:
            for z in (-.226, .226):
                m.box((0, .14, z), (.66, .05, .012), '3f6f9e')
        m.save(name)
        lid = Model()
        lid.box((0, 0, .24), (.74, .066, .48), lid_tone)
        lid.box((0, .04, .24), (.3, .02, .06), latch)
        lid.save(name + '_lid')


def knife():
    # A filleting knife: a long thin steel blade with a bright edge, a riveted wooden handle. Blade along +x.
    m = Model()
    # Closed mesh so the overhead view always sees one continuous surface.
    outline = [(0, 0), (.32, 0), (.30, .035), (.18, .05), (0, .05)]
    for z, out in ((.007, 1), (-.007, -1)):
        m.polygon([(x, y, z) for x, y in outline], 'c9d3d6', (0, 0, out), .02)
    for (x,y), (u,v) in zip(outline, outline[1:] + outline[:1]):
        m.polygon([(x,y,-.007), (u,v,-.007), (u,v,.007), (x,y,.007)],
                  'edf4f3' if u < x else 'a7b6bd', (v-y,x-u,0))
    m.box((-.01, .025, 0), (.02, .07, .03), '8d969a')
    m.box((-.08, .025, 0), (.14, .05, .028), '6b4632')
    for x in (-.11, -.05):
        m.egg((x, .025, .015), (.007, .007, .004), 'd9c38f', 5)
        m.egg((x, .025, -.015), (.007, .007, .004), 'd9c38f', 5)
    m.save('knife')


if __name__ == '__main__':
    puffin()
    kittiwake()
    coolers()
    knife()
