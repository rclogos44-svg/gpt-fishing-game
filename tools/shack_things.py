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


if __name__ == '__main__':
    stove()
    print('shack things built')
