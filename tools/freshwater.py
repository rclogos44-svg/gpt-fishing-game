"""Freshwater catch for the creek and the pond, flat-shaded like the sea fish (same Body, fins and eyes).

Creek and pond: minnow, perch, brown trout, rainbow trout. Pond only: common carp, golden orfe, pike.
Every model faces +x (head), tail toward -x, back up, flank toward +z. Run: python3 tools/freshwater.py
"""
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
from model_bay import Model  # noqa: E402
from sea_life import Body, fin, side_fin, eyes, spots  # noqa: E402


def top(body, x):
    return body.at(x, 1, 1)[1]


def low(body, x):
    return body.at(x, -1, 1)[1]


def dorsal(m, body, x0, x1, h, hue, peak=.5):
    xm = x0 + (x1 - x0) * peak
    fin(m, [(x0, top(body, x0) - .01), (xm, top(body, xm) + h), (x1, top(body, x1) - .01)], (xm, top(body, xm) - .03), hue)


def ventral(m, body, x0, x1, h, hue):
    xm = (x0 + x1) / 2
    fin(m, [(x0, low(body, x0) + .01), (xm, low(body, xm) - h), (x1, low(body, x1) + .01)], (xm, low(body, xm) + .03), hue)


def tail(m, x, spread, depth, hue, fork=.4):
    fin(m, [(x, .03), (x - depth, spread), (x - depth * (1 - fork), 0), (x - depth, -spread), (x, -.03)], (x + .02, 0), hue)


def pectorals(m, body, x, hue, size=1.0):
    for s in (-1, 1):
        b = body.at(x, -.25, s)
        side_fin(m, b, (b[0] - .14 * size, b[1] - .06 * size, b[2] + s * .07 * size), (b[0] - .08 * size, b[1] + .03, b[2]), hue, s)


def minnow():
    m = Model()
    rows = [(-.5, 0, .03, .025), (-.36, 0, .07, .05), (-.05, .005, .12, .08), (.25, .01, .1, .07), (.42, 0, .05, .045), (.48, -.005, .02, .02)]
    body = Body(m, rows, '5d6b4f', 'b9b48a', 'efe6cf')

    def band(x, up, pigment):
        return '3c4436' if abs(up) < .22 and -.4 < x < .3 else pigment
    body.build(band)
    tail(m, -.48, .14, .2, '8d8a6a')
    dorsal(m, body, -.02, -.18, .1, '7c7a5c')
    pectorals(m, body, .2, 'c9a08a', .7)
    eyes(m, body, .36, .35, .03)
    m.save('minnow')


def perch():
    m = Model()
    rows = [(-.62, 0, .04, .03), (-.48, .0, .1, .07), (-.2, .03, .22, .12), (.12, .04, .25, .14), (.38, .02, .18, .11), (.56, -.01, .08, .06), (.62, -.02, .03, .03)]
    body = Body(m, rows, '556b38', 'a8b45a', 'efe2c0')

    def bars(x, up, pigment):
        if up > -.35 and int((x + 1) * 9.5) % 2 == 0 and -.5 < x < .35:
            return '3d4e2a'
        return pigment
    body.build(bars)
    tail(m, -.6, .19, .24, 'd86a3a')
    # A spiny first dorsal, dark-tipped, and a softer second one.
    fin(m, [(.3, top(body, .3) - .01), (.24, top(body, .24) + .17), (.16, top(body, .16) + .2), (.06, top(body, .06) + .19), (-.04, top(body, -.04) + .15), (-.1, top(body, -.1) - .01)], (.1, top(body, .1) - .03), '58653a')
    dorsal(m, body, -.16, -.4, .13, '8f9a55')
    ventral(m, body, .2, .04, .12, 'e0703c')
    ventral(m, body, -.2, -.38, .1, 'e0703c')
    pectorals(m, body, .3, 'd9884a')
    eyes(m, body, .47, .35, .045, iris='f0c040')
    m.save('perch')


def trout(name, back, flank, belly, spot_colors, stripe=None):
    m = Model()
    rows = [(-.72, 0, .045, .035), (-.58, 0, .1, .065), (-.3, .01, .17, .1), (.05, .02, .2, .12), (.36, .01, .17, .1), (.58, -.01, .09, .07), (.68, -.025, .035, .035)]
    body = Body(m, rows, back, flank, belly)

    def pink(x, up, pigment):
        if stripe and abs(up + .05) < .3 and -.6 < x < .5:
            return stripe
        return pigment
    body.build(pink)
    tail(m, -.7, .2, .22, back, .25)
    dorsal(m, body, .12, -.12, .14, back)
    # The trout's little fleshy adipose fin near the tail.
    dorsal(m, body, -.44, -.52, .05, back)
    ventral(m, body, -.12, -.28, .09, belly)
    ventral(m, body, -.38, -.5, .07, belly)
    pectorals(m, body, .36, flank)
    places = [(x, f) for x, f in [(-.5, .4), (-.38, .55), (-.25, .3), (-.12, .6), (0, .35), (.12, .55), (.22, .25), (.3, .6), (-.3, -.1), (-.05, .05), (.15, -.05), (-.45, .1)]]
    spots(m, body, places, spot_colors[0], .022)
    if len(spot_colors) > 1:
        spots(m, body, [(-.42, -.15), (-.18, -.2), (.06, -.18), (.26, -.1)], spot_colors[1], .018)
    eyes(m, body, .56, .35, .04)
    m.save(name)


def carp():
    m = Model()
    rows = [(-.72, 0, .05, .04), (-.58, .01, .14, .08), (-.3, .06, .3, .16), (.05, .07, .35, .19), (.35, .04, .28, .16), (.56, .0, .15, .1), (.66, -.03, .06, .05)]
    body = Body(m, rows, '6b5a30', 'b08a45', 'e8cf92')

    def scales(x, up, pigment):
        if up > -.4 and int(x * 22 + up * 4) % 3 == 0:
            return '8f7038'
        return pigment
    body.build(scales)
    tail(m, -.7, .3, .3, '8a6a38', .35)
    dorsal(m, body, .18, -.42, .16, '7a6234', .15)
    ventral(m, body, -.05, -.22, .13, 'b0763c')
    ventral(m, body, -.38, -.5, .1, 'b0763c')
    pectorals(m, body, .38, 'a8783c', 1.2)
    # Barbels at the corners of the mouth.
    for s in (-1, 1):
        lip = body.at(.64, -.4, s)
        m.limb(lip, (lip[0] + .02, lip[1] - .08, lip[2] + s * .02), .008, .005, 'c9a46a', 4)
    eyes(m, body, .5, .3, .042)
    m.save('carp')


def golden_orfe():
    m = Model()
    rows = [(-.62, 0, .04, .03), (-.5, .0, .1, .06), (-.22, .02, .19, .1), (.1, .03, .21, .11), (.36, .01, .16, .09), (.54, -.01, .08, .06), (.6, -.02, .03, .03)]
    body = Body(m, rows, 'e2782a', 'f2a83c', 'f8e2a8')
    body.build()
    tail(m, -.6, .21, .23, 'ef8a3a')
    dorsal(m, body, .02, -.18, .14, 'ec8436')
    ventral(m, body, -.1, -.24, .1, 'f0a050')
    ventral(m, body, -.32, -.46, .09, 'f0a050')
    pectorals(m, body, .32, 'f2a850')
    eyes(m, body, .46, .35, .04)
    m.save('golden_orfe')


def pike():
    m = Model()
    rows = [(-.98, 0, .04, .03), (-.85, 0, .09, .06), (-.6, .0, .14, .09), (-.2, .0, .17, .11), (.25, .0, .16, .1), (.55, -.01, .11, .08), (.78, -.03, .06, .06), (.92, -.04, .025, .035)]
    body = Body(m, rows, '3e5232', '6f8a4a', 'e6e0b8')

    def mottle(x, up, pigment):
        if -.6 < up < .7 and (int(x * 17) + int(up * 6)) % 3 == 0:
            return 'c9c27a'
        return pigment
    body.build(mottle)
    tail(m, -.96, .22, .22, '6a6a3a', .3)
    # Dorsal and anal fins set far back, by the tail, as a pike's are.
    dorsal(m, body, -.55, -.82, .13, '6f6a3a', .35)
    ventral(m, body, -.55, -.8, .11, '8a7c42')
    ventral(m, body, -.1, -.24, .07, 'a08a4a')
    pectorals(m, body, .5, '8a7c42')
    eyes(m, body, .7, .45, .038, iris='e8d060')
    m.save('pike')


if __name__ == '__main__':
    minnow()
    perch()
    trout('brown_trout', '5e5034', 'a98c52', 'eedbae', ['3b2c1e', 'c8463c'])
    trout('rainbow_trout', '4c6a5a', 'a9b8a0', 'f0ece0', ['2f3a32'], stripe='d77a86')
    carp()
    golden_orfe()
    pike()
