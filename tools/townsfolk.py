"""Townsfolk for Brindlemouth's square, in the angler's flat-shaded style: same build, their own clothes and hats.

Each stands at the origin facing +z, feet on y=0, legs below y .74 so the game's walking sway moves only the legs.
Run: python3 tools/townsfolk.py
"""
import random
import sys
from math import cos, sin, pi
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
import model_bay  # noqa: E402
from model_bay import Model  # noqa: E402

model_bay.rng = random.Random(2231)


def legs(m, trousers, cuff, boots, skirt=None):
    for x in (-.15, .15):
        m.limb((x, .77, 0), (x, .38, .02), .135, .105, trousers)
        m.limb((x, .40, .02), (x, .105, 0), .118, .088, cuff)
        m.egg((x, .095, .06), (.105, .088, .165), boots)
    if skirt:
        # A full skirt to the shin; it hangs from the waist and stays still while she stands.
        m.stack(0, .26, 0, [(0, .36, .3), (.25, .33, .28), (.52, .25, .2)], [skirt, skirt], 14)


def body(m, coat, trim, skin, arm_pose='down', apron=None, wide=1.0):
    m.stack(0, .73, 0, [(0, .29 * wide, .21), (.15, .33 * wide, .23), (.45, .3 * wide, .2), (.52, .2, .16)], [coat, coat, trim])
    if apron:
        m.box((0, .9, .215), (.38 * wide, .5, .03), apron)
    for side in (-1, 1):
        if arm_pose == 'down':
            elbow, hand = (side * .37, .98, .02), (side * .36, .78, .1)
        elif arm_pose == 'counter':
            elbow, hand = (side * .36, .98, .12), (side * .17, 1.02, .36)
        else:  # one hand raised in a wave
            elbow, hand = ((side * .4, 1.3, .05), (side * .45, 1.62, .08)) if side > 0 else ((side * .37, .98, .02), (side * .36, .78, .1))
        m.limb((side * .26, 1.19, .01), elbow, .12, .105, coat)
        m.limb(elbow, hand, .105, .075, coat)
        m.egg(hand, (.082, .085, .08), skin)


def head(m, skin, hair=None, beard=None):
    m.egg((0, 1.51, .02), (.245, .29, .235), skin)
    m.egg((0, 1.46, .24), (.07, .06, .065), skin)
    for x in (-.09, .09):
        m.egg((x, 1.53, .225), (.025, .03, .018), '352e30')
    m.egg((-.205, 1.46, .05), (.066, .088, .058), skin)
    m.egg((.205, 1.46, .05), (.066, .088, .058), skin)
    if hair:
        m.egg((0, 1.56, -.04), (.255, .25, .23), hair)
    if beard:
        m.egg((0, 1.36, .13), (.22, .14, .14), beard)


def flat_cap(m, cloth, band):
    m.stack(0, 1.66, -.01, [(0, .27, .26), (.07, .28, .27), (.12, .22, .22), (.15, .1, .1)], [cloth, band, cloth], 14)
    m.egg((0, 1.69, .22), (.2, .03, .14), cloth)


def bonnet(m, straw, ribbon):
    m.stack(0, 1.58, -.03, [(0, .3, .29), (.12, .3, .29), (.24, .22, .22), (.3, .08, .08)], [straw, straw, straw], 14)
    m.stack(0, 1.6, -.03, [(0, .305, .295), (.05, .305, .295)], [ribbon], 14)


def boater(m, straw, band):
    m.stack(0, 1.68, 0, [(0, .4, .38), (.03, .4, .38), (.04, .25, .24), (.17, .24, .23), (.18, .22, .21)], [straw, straw, straw, straw], 16)
    m.stack(0, 1.73, 0, [(0, .252, .242), (.06, .25, .24)], [band], 16)


def bowler(m, felt):
    m.stack(0, 1.66, 0, [(0, .34, .33), (.03, .34, .33), (.04, .25, .24), (.2, .24, .23), (.27, .14, .14)], [felt, felt, felt, felt], 16)


def fisherman():
    m = Model()
    legs(m, '3f4a52', '4a5660', '2e2a28')
    body(m, '2c3e5c', '33486a', 'c78b63', 'down')
    # A cable stitch down the guernsey.
    for z in (.205,):
        for y in (.82, .95, 1.08):
            m.egg((0, y, z), (.05, .05, .02), '3a527a')
    head(m, 'c78b63', beard='e6e1d6')
    flat_cap(m, '5a5148', '4a4239')
    m.save('folk_fisherman')


def stall_lady():
    m = Model()
    legs(m, '5b4a63', '5b4a63', '3a2e2a', skirt='6a5070')
    body(m, 'c9b6d6', 'b19dc0', 'e0ab88', 'counter', apron='f3efe6')
    m.stack(0, 1.12, 0, [(0, .35, .25), (.1, .33, .24), (.16, .24, .18)], ['8f3f4f', '8f3f4f'], 14)
    head(m, 'e0ab88', hair='8a5a3a')
    bonnet(m, 'e8d29a', '3f6f8a')
    m.save('folk_stall_lady')


def baker():
    m = Model()
    legs(m, '4b4a45', '4b4a45', '2e2a28')
    body(m, 'e9e2cf', '3f6f8a', 'd69a6e', 'counter', apron='f8f6ef', wide=1.06)
    for y in (.8, .92, 1.04, 1.16):
        m.box((0, y, .205), (.5, .035, .02), '3f6f8a')
    head(m, 'd69a6e', hair='3a2a22')
    boater(m, 'edc98a', '9c3b32')
    m.save('folk_baker')


def child():
    m = Model()
    legs(m, '5a6b7a', 'd8cdb8', '3a2e2a')
    body(m, 'b8463c', 'a33d35', 'e8b58e', 'wave')
    head(m, 'e8b58e', hair='c08a4a')
    flat_cap(m, '3f5f6f', '33505e')
    m.save('folk_child')


def lady():
    m = Model()
    legs(m, '2f3a3c', '2f3a3c', '30282a')
    body(m, '6f8a7a', '5d7868', 'e0ab88', 'down')
    # A long coat down past the knee, and a row of buttons.
    m.stack(0, .45, 0, [(0, .3, .23), (.3, .3, .23)], ['6f8a7a'], 12)
    for y in (.6, .78, .96, 1.12):
        m.egg((0, y, .225), (.025, .025, .015), 'e9c46a')
    head(m, 'e0ab88', hair='4a3428')
    bonnet(m, 'f3efe6', '9c3b32')
    m.save('folk_lady')


def gentleman():
    m = Model()
    legs(m, '4a4239', '4a4239', '1e1c1c')
    body(m, '8a6a4c', '7a5c40', 'c78b63', 'down')
    m.box((0, 1.15, .2), (.1, .16, .02), 'f3efe6')
    m.box((0, 1.12, .215), (.05, .1, .02), '9c3b32')
    head(m, 'c78b63', beard='5a4030')
    bowler(m, '2a2a2c')
    m.save('folk_gentleman')


if __name__ == '__main__':
    for build in (fisherman, stall_lady, baker, child, lady, gentleman):
        build()
    print('townsfolk: 6 figures')
