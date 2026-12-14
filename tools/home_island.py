"""The home island: one big island in open water, where the new game starts.

Builds, in world units (a person is about 1.4 tall):
- assets/home_island.glb: the land and everything on it, in the flat painted vertex-colour style of the old harbor.
- assets/home_island_map.json: what the game needs to walk and sail: the ground's heights on a grid (the same
  triangles as the model), flat decks and ramps (the wharf, the jetty, porches, the slipway), round and square
  blockers (trees, rocks, walls), the creek, and named spots (shop doors, the bench, the jetty, the boat berth).
- assets/island_door.glb: a shop door on its own, hinged at the origin, so the game can swing it.

Places, going round from the start (south, the wharf):
- The wharf: a timber boardwalk along a sheltered bay with the jetty where your boat ties up, and on it Grandad's
  shack, the lure shop, the fish house (bench and fish buyer), the clothing shop, the pet shop and the boat shop
  with its slipway and the truck that launches new boats.
- The sandy beach to the west, where the creek comes out.
- Pine woods on the hill in the middle, with the creek running down through them under two footbridges.
- Cliffs along the north shore, with a lookout on top and a sea cave you can sail into.
- A rocky point to the east, with tide pools.
Run: python3 tools/home_island.py
"""
import json
import random
import sys
from math import atan2, cos, sin, pi, sqrt, exp, floor, hypot
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
import model_bay  # noqa: E402
from model_bay import Model, OUT  # noqa: E402

rng = random.Random(2412)
model_bay.rng = rng
m = Model()

CELL = 1.5
X0, Z0 = -126.0, -102.0
NX, NZ = 169, 137
CENTER = (0.0, -4.0)
VILLAGE_Y = 1.75
DECK_Y = 1.8

decks = []      # [x0, z0, x1, z1, y]  flat walking surfaces (over land or water)
ramps = []      # [x0, z0, x1, z1, y_at_z0, y_at_z1]
blockers = []   # [x, z, rx, rz, round, top]
spots = {}
lamps = []


def ss(a, b, x):
    t = max(0.0, min(1.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def lerp(a, b, t):
    return a + (b - a) * t


def tint(color, f):
    r, g, b = (int(color[i:i + 2], 16) for i in (0, 2, 4))
    return '%02x%02x%02x' % tuple(max(0, min(255, int(v * f))) for v in (r, g, b))


def solid(x, z, rx, rz, round_shape=False, top=100.0):
    blockers.append([round(x, 3), round(z, 3), round(rx, 3), round(rz, 3), int(round_shape), round(top, 3)])


def save_with_glass(model, name):
    """Model.save, but with RGBA colours: alpha .7 on the window glass listed in GLASS, 1 elsewhere."""
    import struct
    alpha = [1.0] * len(model.col)
    for a, b in GLASS:
        for i in range(a, b):
            alpha[i] = .7
    binary, views, access = b'', [], []
    for data, fmt, kind in [(model.pos, '<3f', 'VEC3'), (model.norm, '<3f', 'VEC3'), ([c + (al,) for c, al in zip(model.col, alpha)], '<4f', 'VEC4')]:
        raw = b''.join(struct.pack(fmt, *v) for v in data)
        views.append(dict(buffer=0, byteOffset=len(binary), byteLength=len(raw), target=34962))
        access.append(dict(bufferView=len(views) - 1, componentType=5126, count=len(data), type=kind))
        binary += raw
    access[0].update(min=list(map(min, zip(*model.pos))), max=list(map(max, zip(*model.pos))))
    doc = dict(asset=dict(version='2.0', generator='Bellwater model workshop'), scene=0, scenes=[dict(nodes=[0])], nodes=[dict(mesh=0, name=name)],
               meshes=[dict(primitives=[dict(attributes=dict(POSITION=0, NORMAL=1, COLOR_0=2), material=0)])],
               materials=[dict(doubleSided=True, pbrMetallicRoughness=dict(metallicFactor=0, roughnessFactor=.88))],
               buffers=[dict(byteLength=len(binary))], bufferViews=views, accessors=access)
    js = json.dumps(doc, separators=(',', ':')).encode()
    js += b' ' * (-len(js) % 4)
    with (OUT / (name + '.glb')).open('wb') as f:
        f.write(struct.pack('<4sII', b'glTF', 2, 28 + len(js) + len(binary)))
        for tag, chunk in [(b'JSON', js), (b'BIN\0', binary)]:
            f.write(struct.pack('<I4s', len(chunk), tag) + chunk)


def unseen(fn, *args, **kw):
    """Builds into a scrap model: takes the same random numbers as before, so removing a part leaves the trees put."""
    global m
    keep, m = m, Model()
    try:
        fn(*args, **kw)
    finally:
        m = keep


def box(c, s, color, var=.02):
    x, y, z = c
    a, b, d = [v / 2 for v in s]
    m.loft([[(x + i * a, y + j * b, z + k * d) for i, k in [(-1, -1), (1, -1), (1, 1), (-1, 1)]] for j in (-1, 1)], [color], var)


def quad(pts, color, out, var=.02):
    m.polygon(pts, color, out, var)


def plate(x, y, z, w, h, color, var=.02, face=1):
    """A flat panel facing +z (or -z with face=-1)."""
    quad([(x - w / 2, y - h / 2, z), (x + w / 2, y - h / 2, z), (x + w / 2, y + h / 2, z), (x - w / 2, y + h / 2, z)], color, (0, 0, face), var)


def side_plate(x, y, z, d, h, color, face=1, var=.02):
    """A flat panel facing +x (or -x)."""
    quad([(x, y - h / 2, z - d / 2), (x, y - h / 2, z + d / 2), (x, y + h / 2, z + d / 2), (x, y + h / 2, z - d / 2)], color, (face, 0, 0), var)


# ---------------------------------------------------------------- the coastline
ANGLES = [0, 22.5, 45, 67.5, 90, 112.5, 135, 157.5, 180, 202.5, 225, 247.5, 270, 292.5, 315, 337.5]
RADII = [72, 66, 60, 52, 47, 52, 62, 72, 80, 74, 64, 58, 54, 56, 64, 80]


def wrap(a):
    return a % 360.0


def coast_radius(theta):
    """How far the shore lies from the island's centre at this bearing (degrees from east, toward the south)."""
    t = wrap(theta) / 22.5
    i = int(floor(t)) % 16
    f = t - floor(t)
    p0, p1, p2, p3 = RADII[(i - 1) % 16], RADII[i], RADII[(i + 1) % 16], RADII[(i + 2) % 16]
    r = .5 * ((2 * p1) + (-p0 + p2) * f + (2 * p0 - 5 * p1 + 4 * p2 - p3) * f * f + (-p0 + 3 * p1 - 3 * p2 + p3) * f ** 3)
    a = theta * pi / 180
    r += 1.6 * sin(3 * a + .7) + 1.1 * sin(7 * a + 2.1) + .6 * sin(13 * a)
    # The harbour bay is a straight shore along z = 43 between the two horns.
    th = wrap(theta)
    w = ss(50, 64, th) * (1 - ss(116, 130, th))
    if w > 0:
        r = lerp(r, (43 - CENTER[1]) / max(.2, sin(a)), w)
    return r


def bump(th, a, b, soft=10.0):
    """1 between bearings a and b (degrees), easing off over `soft` degrees either side."""
    th = wrap(th)
    if a > b:
        return max(bump(th, a, 360 + soft, soft), bump(th, -soft - 1, b, soft))
    return ss(a - soft, a, th) * (1 - ss(b, b + soft, th))


def zones(th):
    harbour = bump(th, 58, 122, 6)
    beach = bump(th, 140, 222, 14)
    cliff = bump(th, 244, 300, 12)
    rocky = bump(th, 318, 15, 12)
    total = harbour + beach + cliff + rocky
    plain = max(0.0, 1 - total)
    return harbour, beach, cliff, rocky, plain


def inland(x, z):
    dx, dz = x - CENTER[0], z - CENTER[1]
    th = atan2(dz, dx) * 180 / pi
    return coast_radius(th) - hypot(dx, dz), th


# ---------------------------------------------------------------- the creek and the paths
# It runs out of the pond on the hilltop, down through the western woods to the sea by the beach.
CREEK = [(-6, -28.2), (-7, -22), (-9, -15), (-10.5, -8), (-12.5, -1), (-16, 5), (-27, 12), (-38, 17), (-48, 22), (-58, 27), (-68, 31), (-80, 36)]
PATHS = [
    [(-1, 37), (0, 26), (1, 14), (2, 2), (1, -9), (3, -18), (7, -27), (13, -37), (18, -46)],        # wharf to the woods and the cliff lookout
    [(-31, 37), (-36, 32), (-44, 28), (-52, 25), (-60, 21), (-66, 16)],                              # wharf to the beach, over the creek
    [(42, 36), (50, 30), (58, 22), (64, 12), (70, 2), (74, -8)],                                     # wharf to the rocky point
    [(1, -9), (-6, -13.5), (-14, -15), (-22, -16), (-34, -14)],                                       # through the western woods, over the creek
    [(-6, -13.5), (-4.5, -19), (-2, -24), (-.5, -29)],                                                 # up beside the creek to the pond
    [(13, -37), (24, -42), (34, -44)],                                                               # along the cliff top
]
BRIDGES = [(-9.1, -14.1), (-52, 25)]
# The pond on the hilltop in the woods, where the creek begins: centre and radius of open water.
POND = (-6.0, -33.0, 4.8)
BRIDGE_DECKS = []
# The slipway beside the boat shop: its footprint and the depth its foot reaches.
SLIP_X0, SLIP_X1, SLIP_Z0, SLIP_Z1 = 48.5, 54.0, 37.0, 62.0
SLIP_Y1 = -2.4


def seg_dist(px, pz, a, b):
    ax, az = a
    bx, bz = b
    vx, vz = bx - ax, bz - az
    t = max(0.0, min(1.0, ((px - ax) * vx + (pz - az) * vz) / (vx * vx + vz * vz)))
    return hypot(px - ax - vx * t, pz - az - vz * t), t


def line_dist(px, pz, pts):
    best, where = 1e9, 0.0
    run = 0.0
    for a, b in zip(pts, pts[1:]):
        d, t = seg_dist(px, pz, a, b)
        length = hypot(b[0] - a[0], b[1] - a[1])
        if d < best:
            best, where = d, run + t * length
        run += length
    return best, where


def path_dist(x, z):
    return min(line_dist(x, z, p)[0] for p in PATHS)


CREEK_LEN = sum(hypot(b[0] - a[0], b[1] - a[1]) for a, b in zip(CREEK, CREEK[1:]))


# ---------------------------------------------------------------- the ground's height
def hills(x, z):
    h = 6.5 * exp(-((x - 4) ** 2 + (z + 28) ** 2) / (2 * 18 ** 2))
    h += 5.5 * exp(-((x + 32) ** 2 + (z + 20) ** 2) / (2 * 14 ** 2))
    h += 4.0 * exp(-((x - 44) ** 2 + (z + 18) ** 2) / (2 * 12 ** 2))
    h += .55 * (sin(x * .11) + sin(z * .13 + 1) + .5 * sin((x + z) * .21))
    return h


def village_weight(x, z):
    """1 on the flat ground of the wharf village, easing off round its edges."""
    wx = ss(-60, -52, x) * (1 - ss(60, 68, x))
    wz = ss(12, 22, z)
    return wx * wz


def plateau(x, z):
    """The land's general level away from the shore: low by the wharf, rising toward the north cliffs."""
    return 2.1 + 7.2 * ss(-14, -48, z) * (1 - ss(46, 72, abs(x - 4)))


def base_height(x, z):
    s, th = inland(x, z)
    harbour, beach, cliff, rocky, plain = zones(th)
    top = plateau(x, z)
    # Each kind of shore has its own profile across the waterline; away from it they all reach the plateau.
    if s >= 0:
        h_plain = .3 + (top - .3) * ss(0, 8, s)
        h_beach = .2 + (top - .2) * ss(0, 20, s)
        h_cliff = top
        h_harb = VILLAGE_Y
        h_rock = .6 + (top - .6) * ss(0, 10, s)
    else:
        h_plain = .3 + s * .42
        h_beach = .2 + s * .12
        h_cliff = lerp(-4.0, top, (s + 1.3) / 1.3) if s > -1.3 else -4.0 + (s + 1.3) * .5
        h_harb = lerp(-3.2, VILLAGE_Y, (s + 1.0) / 1.0) if s > -1.0 else -3.2 + (s + 1.0) * .25
        h_rock = .6 + s * .32
    total = harbour + beach + cliff + rocky + plain
    h = (h_plain * plain + h_beach * beach + h_cliff * cliff + h_harb * harbour + h_rock * rocky) / total
    if s > 0:
        h += hills(x, z) * ss(6, 26, s) * (1 - .8 * village_weight(x, z))
        if rocky > 0:
            h += rocky * .9 * max(0, sin(x * .7) * sin(z * .63)) * ss(0, 4, s)
    h = max(h, -15.0)
    # The wharf village sits on one flat terrace.
    v = village_weight(x, z)
    if v > 0 and s > -.4:
        h = lerp(h, VILLAGE_Y, v * ss(-.4, .6, s))
    # The creek's bed and banks.
    d, where = line_dist(x, z, CREEK)
    if d < 7:
        depth = 1.1 * (1 - ss(1.0, 3.4, d)) + .5 * (1 - ss(3.4, 7.5, d))
        h -= depth * ss(0, 6, where)
    return h


def pond_join():
    """Where the pond meets the creek, and the water level there (the creek's water sits .32 over its bed)."""
    best = None
    for a, b in zip(CREEK, CREEK[1:]):
        d, t = seg_dist(POND[0], POND[1], a, b)
        if best is None or d < best[0]:
            best = (d, (lerp(a[0], b[0], t), lerp(a[1], b[1], t)))
    return best[1]


POND_JOIN = pond_join()
POND_LEVEL = base_height(*POND_JOIN) + .32


def raw_height(x, z):
    h = base_height(x, z)
    # The pond: a bowl under a flat water level. Its shore rises just above the water all round (dug into the hill
    # above, banked up below), except where the creek runs out of it.
    d = hypot(x - POND[0], z - POND[1])
    r = POND[2]
    if d < r + 6:
        if d < r:
            h = POND_LEVEL - .3 - 1.0 * (1 - ss(r * .3, r, d))
        else:
            bank = lerp(POND_LEVEL - .3, POND_LEVEL + .2, ss(r, r + .8, d))
            shore = lerp(bank, h, ss(r + .8, r + 6, d))
            cd, where = line_dist(x, z, CREEK)
            outlet = (1 - ss(1.4, 3.4, cd)) * (1 - ss(5, 8, where))
            h = lerp(shore, min(shore, h), outlet)
    # The slipway runs out on a spit of land: the ground either side rises to the ramp's edge until the ramp
    # goes under the water, so there's no gap of sea between the ramp and the shore.
    if 38.0 < x < SLIP_X1 + 7 and SLIP_Z0 - 1 < z < SLIP_Z1:
        ramp_y = lerp(VILLAGE_Y, SLIP_Y1, max(0.0, (z - SLIP_Z0) / (SLIP_Z1 - SLIP_Z0)))
        # West of the ramp the land reaches all the way over to the boardwalk's end, so no inlet is left between.
        side = max(45.0 - x, x - SLIP_X1, 0.0)
        fade = (1 - ss(3.5, 8.5, side)) * (1 - ss(-.2, -1.6, ramp_y))
        h = max(h, lerp(h, ramp_y - .06, fade))
    # The yard between the boat shop and the ramp's head is solid, level ground, so the truck's whole run from where
    # it waits to the top of the ramp is on land (the coast used to cut in there).
    if 40.0 < x < SLIP_X1 + 9 and 20.0 < z < SLIP_Z0 + .5:
        h = max(h, lerp(h, VILLAGE_Y, 1 - ss(SLIP_X1 + 3.5, SLIP_X1 + 8.5, x)))
    return h


heights = [[raw_height(X0 + i * CELL, Z0 + j * CELL) for i in range(NX)] for j in range(NZ)]


# Keep the original stream gradient as the water line. Scour a deeper
# swimming hole in the bend below the woods without lowering the surface.
stream_grade = [row[:] for row in heights]
stream_sections = []
for j in range(NZ):
    for i in range(NX):
        x, z = X0 + i * CELL, Z0 + j * CELL
        if -33 < x < -18 and 4 < z < 18:
            distance, _ = line_dist(x, z, CREEK)
            heights[j][i] -= 1.18 * (1 - ss(.5, 2.3, distance)) * (1 - ss(2, 6, hypot(x + 25, z - 11)))


def H(x, z, grid=heights):
    """The ground's height at (x, z): the same two triangles per cell as the model (split corner to corner)."""
    fi = (x - X0) / CELL
    fj = (z - Z0) / CELL
    i = max(0, min(NX - 2, int(floor(fi))))
    j = max(0, min(NZ - 2, int(floor(fj))))
    u, v = fi - i, fj - j
    h00, h10, h01, h11 = grid[j][i], grid[j][i + 1], grid[j + 1][i], grid[j + 1][i + 1]
    if u >= v:
        return h00 + (h10 - h00) * u + (h11 - h10) * v
    return h00 + (h11 - h01) * u + (h01 - h00) * v



# ---------------------------------------------------------------- painted signs
# Hand-painted timber signs in the island's style: a hanging sign on an iron bracket at each building's corner (with a
# little cut-out emblem: a fish, a lure, a boat, a paw, a shirt, a cottage) and wooden fingerposts where the paths
# leave the lane. The game paints the words on (Label3D), from the list exported as 'signs'.
SIGNS = []   # [text, x, y, z, yaw, font px, colour]


def card(c, yaw, w, h, t, color):
    """A flat board turned to face yaw (its face normal is (sin yaw, 0, cos yaw)), as a thin box."""
    r = (cos(yaw), 0.0, -sin(yaw))
    n = (sin(yaw), 0.0, cos(yaw))

    def p(u, v, k):
        return (c[0] + r[0] * u + n[0] * k, c[1] + v, c[2] + r[2] * u + n[2] * k)
    hw, hh, ht = w / 2, h / 2, t / 2
    for k in (ht, -ht):
        out = n if k > 0 else (-n[0], 0, -n[2])
        m.polygon([p(-hw, -hh, k), p(hw, -hh, k), p(hw, hh, k), p(-hw, hh, k)], color, out, .02)
    edge = tint(color, .8)
    m.polygon([p(-hw, hh, ht), p(hw, hh, ht), p(hw, hh, -ht), p(-hw, hh, -ht)], edge, (0, 1, 0), .02)
    m.polygon([p(-hw, -hh, ht), p(hw, -hh, ht), p(hw, -hh, -ht), p(-hw, -hh, -ht)], edge, (0, -1, 0), .02)
    for u in (-hw, hw):
        m.polygon([p(u, -hh, ht), p(u, hh, ht), p(u, hh, -ht), p(u, -hh, -ht)], edge, (r[0] * u, 0, r[2] * u), .02)


def cutout(c, yaw, outline, color, t=.05):
    """A flat cut-out shape (points in the board's plane, metres) standing at c, both faces painted."""
    r = (cos(yaw), 0.0, -sin(yaw))
    n = (sin(yaw), 0.0, cos(yaw))
    for k in (t / 2, -t / 2):
        pts = [(c[0] + r[0] * u + n[0] * k, c[1] + v, c[2] + r[2] * u + n[2] * k) for u, v in outline]
        out = n if k > 0 else (-n[0], 0, -n[2])
        m.polygon(pts if k > 0 else pts[::-1], color, out, .02)


def words(text, c, yaw, w, t, color='f6ead0', px=None):
    """Paint text on both faces of a board of width w (the game draws it)."""
    px = px or int(min(72, w * .82 / (max(4, len(text)) * .0021)))
    for face in (1, -1):
        a = yaw if face > 0 else yaw + pi
        off = (t / 2 + .006) * face
        SIGNS.append([text, round(c[0] + sin(yaw) * off, 3), round(c[1], 3), round(c[2] + cos(yaw) * off, 3), round(a, 4), px, color])


EMBLEMS = {
    'fish': [(-.2, 0), (-.28, .07), (-.27, -.07), (-.19, -.01), (-.08, .07), (.1, .08), (.2, .02), (.2, -.03), (.1, -.08), (-.08, -.07)],
    'lure': [(-.2, 0), (-.12, .07), (.04, .08), (.14, .03), (.2, 0), (.14, -.03), (.04, -.08), (-.12, -.07)],
    'boat': [(-.24, .02), (.24, .02), (.17, -.08), (-.15, -.08)],
    'shirt': [(-.08, .09), (-.2, .04), (-.24, -.02), (-.14, -.02), (-.13, -.1), (.13, -.1), (.14, -.02), (.24, -.02), (.2, .04), (.08, .09), (0, .06)],
    'house': [(-.16, -.1), (.16, -.1), (.16, .02), (.1, .02), (.1, .1), (.06, .1), (.06, .05), (0, .1), (-.2, .02), (-.16, .02)],
}


def emblem(kind, c, yaw, color):
    if kind == 'paw':
        cutout(c, yaw, [(.09 * cos(a * pi / 5), -.03 + .08 * sin(a * pi / 5)) for a in range(10)], color)
        for u, v in ((-.12, .07), (-.04, .11), (.04, .11), (.12, .07)):
            cutout(c, yaw, [(u + .035 * cos(a * pi / 4), v + .035 * sin(a * pi / 4)) for a in range(8)], color)
        return
    cutout(c, yaw, EMBLEMS[kind], color)
    if kind == 'fish':
        r = (cos(yaw), 0, -sin(yaw))
        n = (sin(yaw), 0, cos(yaw))
        for k in (1, -1):
            m.egg((c[0] + r[0] * .13 + n[0] * .03 * k, c[1] + .015, c[2] + r[2] * .13 + n[2] * .03 * k), (.018, .018, .006), '1d3139', 5)


def hanging_sign(text, x, z_wall, y_arm, board, trim, ink, kind):
    """A sign swinging from an iron bracket fixed to a corner post, sticking out toward the water (+z)."""
    iron = '2f3434'
    m.limb((x, y_arm, z_wall), (x, y_arm, z_wall + 1.75), .03, .025, iron, 5)
    m.limb((x, y_arm - .55, z_wall), (x, y_arm, z_wall + .95), .022, .02, iron, 4)
    m.egg((x, y_arm, z_wall + 1.78), (.045, .045, .045), iron, 5)
    yaw = pi / 2
    zc = z_wall + 1.0
    for dz in (-.62, .62):
        m.limb((x, y_arm, zc + dz), (x, y_arm - .42, zc + dz), .01, .01, iron, 3)
    w, h, t = 1.45, .5, .06
    yc = y_arm - .42 - h / 2
    card((x, yc, zc), yaw, w + .1, h + .1, t * .8, trim)
    card((x, yc, zc), yaw, w, h, t, board)
    emblem(kind, (x, y_arm - .26, zc), yaw, board)
    words(text, (x, yc, zc), yaw, w, t, ink)


def fingerpost(x, z, arms, post='6b4f3a', board='e9dcc0', ink='3d3a32'):
    """A wooden fingerpost: arms are (text, direction x, direction z); each board points the way."""
    y = H(x, z)
    m.limb((x, y - .2, z), (x, y + 2.35, z), .07, .065, post, 6)
    m.stack(x, y + 2.35, z, [(0, .1, .1), (.08, .1, .1), (.16, .02, .02)], [tint(post, .85), tint(post, .85)], 6)
    solid(x, z, .12, .12, True, y + 2.4)
    for k, (text, dx, dz) in enumerate(arms):
        d = hypot(dx, dz)
        dx, dz = dx / d, dz / d
        yaw = atan2(-dz, dx)
        yb = y + 2.0 - k * .36
        w, h, t = 1.25, .26, .05
        c = (x + dx * (w / 2 + .02), yb, z + dz * (w / 2 + .02))
        card(c, yaw, w, h, t, board)
        # The pointed tip.
        cutout((x + dx * (w + .02), yb, z + dz * (w + .02)), yaw, [(0, -.13), (.16, 0), (0, .13)], board, t)
        words(text, (c[0] - dx * .03, yb, c[2] - dz * .03), yaw, w - .1, t, ink, 54 if len(text) < 12 else 44)


def arch_sign(text, x0, x1, z, y0):
    """A timber arch with a name board across the top, over the way onto the jetty."""
    for x in (x0, x1):
        m.limb((x, y0 - .1, z), (x, y0 + 2.75, z), .08, .08, '6b4f3a', 6)
        solid(x, z, .12, .12, True, y0 + 2.8)
    m.limb((x0 - .2, y0 + 2.62, z), (x1 + .2, y0 + 2.62, z), .06, .06, '5e4632', 5)
    c = ((x0 + x1) / 2, y0 + 2.3, z)
    card(c, 0.0, x1 - x0 - .3, .46, .07, 'f3efe4')
    card(c, 0.0, x1 - x0 - .18, .56, .05, '2b3f47')
    words(text, c, 0.0, x1 - x0 - .6, .07, '2b3f47')
    for x in (x0, x1):
        m.egg((x, y0 + 2.82, z), (.11, .07, .11), '5e4632', 6)


def signs():
    base = VILLAGE_Y
    top1 = base + 2.75
    hanging_sign('Your Shack', -42.0 + 3.2 + .15, 31.0, top1 - .1, '6f6a5e', 'd8d0bd', 'f6ead0', 'house')
    hanging_sign('Lures & Tackle', -24.0 + 3.6 + .15, 36.0, top1 - .1, '2b3f47', 'f3e6c8', 'f6ead0', 'lure')
    hanging_sign('Fish House', -9.5 + 4.5 + .15, 36.0, base + 2.6, '2b3f47', 'f3efe6', 'f6ead0', 'fish')
    hanging_sign('Clothing', 6.5 + 3.5 + .15, 36.0, top1 - .1, '3f6b6a', 'e8d9b5', 'f6ead0', 'shirt')
    hanging_sign('Pet Shop', 19.5 + 3.5 + .15, 36.0, top1 - .1, '7a5c40', 'f3efe6', 'f6ead0', 'paw')
    hanging_sign('Boat Shop', 35.5 + 6.0 + .15, 35.0, base + 2.9, '3f5f4a', 'd9cfb7', 'f6ead0', 'boat')
    # Fingerposts where the paths leave the lane, and at the woods footbridge.
    def leaving(path, k=0):
        (ax, az), (bx, bz) = PATHS[path][k], PATHS[path][k + 1]
        return bx - ax, bz - az
    gate = PATHS[0][0][0] + (PATHS[0][1][0] - PATHS[0][0][0]) * (34.6 - PATHS[0][0][1]) / (PATHS[0][1][1] - PATHS[0][0][1])
    fingerpost(gate + 1.55, 35.9, [('Woods & Pond', *leaving(0)), ('Lookout', *leaving(0)), ('Wharf', 0, 1)])
    gate1 = PATHS[1][0][0] + (PATHS[1][1][0] - PATHS[1][0][0]) * (34.6 - PATHS[1][0][1]) / (PATHS[1][1][1] - PATHS[1][0][1])
    fingerpost(gate1 + 1.55, 35.9, [('Sandy Beach', *leaving(1)), ('Wharf', 1, .2)])
    fingerpost(PATHS[2][0][0] - 1.6, PATHS[2][0][1] + .4, [('Rocky Point', *leaving(2)), ('Wharf', -1, .1)])
    bx, bz = PATHS[4][0]
    fingerpost(bx + 1.4, bz + .9, [("Pond", *leaving(4)), ('Woods', -8, -1.5), ('Wharf', 7, 4.5)])
    # The way onto the jetty, and a board by the slipway.
    arch_sign('Jetty', -2.75, .75, 46.7, DECK_Y)
    sx, sy, sz = spots['slip_top']
    fingerpost(sx - 3.4, sz - 1.2, [('Slipway', 0, 1)])

# ---------------------------------------------------------------- the sea cave in the north cliffs
CAVE_TH = 286.0
cave_r = coast_radius(CAVE_TH)
CAVE_OUT = (cos(CAVE_TH * pi / 180), sin(CAVE_TH * pi / 180))
CAVE_AT = (CENTER[0] + CAVE_OUT[0] * cave_r, CENTER[1] + CAVE_OUT[1] * cave_r)
CAVE_ALONG = (-CAVE_OUT[1], CAVE_OUT[0])
POOL_CENTER, POOL_RADIUS, THROAT = 18., 12.5, 3.15
# Original surface exclusion footprint keeps the trees and cliff scenery in place.
CAVE_HALF, CAVE_DEEP, CAVE_ROOF = 3.4, 9.0, 4.6


def cave_local(x, z):
    dx, dz = x - CAVE_AT[0], z - CAVE_AT[1]
    return dx * CAVE_ALONG[0] + dz * CAVE_ALONG[1], -(dx * CAVE_OUT[0] + dz * CAVE_OUT[1])


def cave_world(u, v):
    return (CAVE_AT[0] + CAVE_ALONG[0] * u - CAVE_OUT[0] * v, CAVE_AT[1] + CAVE_ALONG[1] * u - CAVE_OUT[1] * v)


def in_cave(x, z, grow=0.0):
    u, v = cave_local(x, z)
    return abs(u) < CAVE_HALF + grow and -2.5 < v < CAVE_DEEP + grow


# ---------------------------------------------------------------- the terrain model
GRASS = ['93b25c', '8aab55', '9dba63', '86a650', '98b45e']
WOODS = ['6f8a4a', '76924f', '688646']
SAND = ['e6d3a0', 'e0cc96', 'e9d8a8']
WET = ['cdb985', 'c9b27e']
PATH = ['b99d6c', 'b2966a', 'c0a473']
CLIFF = ['9d9384', 'b0a593', '8c8478', 'a89c8a', '978d7f']
ROCK = ['a49d8f', '978f83', 'aea698']
STONE = ['a8a091', '9c9486', 'b3ab9b']


def forest(x, z):
    """How wooded a place is, 0 to 1: thick on the hill, thinning to the meadows and the shore."""
    s, th = inland(x, z)
    w = ss(8, 22, s)
    w *= ss(10, -6, z) * .85 + .15 * ss(4, -10, z)
    w *= 1 - .7 * ss(55, 70, x)
    w += .35 * (1 - ss(2, 9, line_dist(x, z, CREEK)[0])) * ss(4, 12, s)
    w *= .75 + .25 * sin(x * .19 + 1.3) * sin(z * .17)
    return max(0.0, min(1.0, w))


def patch(x, z, scale=1.0):
    """Smooth 0..1 noise for patches of colour (sand, rock, flowers) rather than a confetti of single triangles."""
    v = sin(x * .23 * scale + 1.7) * sin(z * .19 * scale - .4) + .5 * sin((x - z) * .41 * scale + 2.2) + .25 * sin(x * .9 * scale + z * .7 * scale)
    return max(0.0, min(1.0, .5 + .36 * v))


def ground_color(x, z, y, ny):
    s, th = inland(x, z)
    harbour, beach, cliff, rocky, plain = zones(th)
    n = patch(x, z, 2.0)
    if y < -.15:
        base = '9d978a' if rocky + cliff > .5 else 'cdbc8c'
        return tint(base, max(.5, 1 + y * .045))
    coastal = s < 4
    if ny < .62 and (coastal or ny < .42):
        if harbour > .5 and s < 2:
            return STONE[int(abs(y * 2.2 + x * .7)) % 3]
        # Strata: bands of slightly different stone by height.
        return tint(CLIFF[int(abs(y * 1.6)) % 5], .96 + .08 * n)
    if ny < .72:
        # A steep grassy bank: darker, earthier green.
        return tint(rng.choice(['7f9a4e', '78924a', '86a052']), .95 + .1 * n)
    pd = path_dist(x, z)
    # Paths show all the way to the lane's fence gaps (behind the lane the village's ground is grass too).
    if pd < 1.25 and (village_weight(x, z) < .5 or z < 34.9):
        return tint(PATH[int(n * 2.99)], .97 + .06 * rng.random())
    if village_weight(x, z) > .6:
        if 36.2 < z < 41.9 and -40 < x < 47:
            return tint(rng.choice(['b9ad94', 'b2a68c', 'c0b49b']), .97 + .05 * n)
        return tint(rng.choice(['8fac5a', '97b260', '89a656']), .97 + .06 * n)
    sand_line = beach * 2.0 + plain * .75 + harbour * .6 + rocky * .4
    if y < sand_line * (.8 + .4 * n) and s < 26:
        return tint(rng.choice(WET), 1.0) if y < .45 else tint(rng.choice(SAND), .97 + .05 * n)
    if rocky > .4 and s < 11 and n > .38:
        return tint(rng.choice(ROCK), .95 + .1 * n)
    if cliff > .5 and s < 2.5:
        return rng.choice(ROCK)
    if forest(x, z) > .45:
        return tint(rng.choice(WOODS), .96 + .08 * n)
    high = ss(7, 13, y)
    base = rng.choice(GRASS) if high < .5 else rng.choice(['9fb565', 'a7b86a', '93ad5d'])
    return tint(base, .95 + .1 * n)


def terrain():
    for j in range(NZ - 1):
        for i in range(NX - 1):
            x0, z0 = X0 + i * CELL, Z0 + j * CELL
            p00 = (x0, heights[j][i], z0)
            p10 = (x0 + CELL, heights[j][i + 1], z0)
            p01 = (x0, heights[j + 1][i], z0 + CELL)
            p11 = (x0 + CELL, heights[j + 1][i + 1], z0 + CELL)
            for tri in ((p00, p10, p11), (p00, p11, p01)):
                ys = [p[1] for p in tri]
                if max(ys) < -10:
                    continue
                cx = sum(p[0] for p in tri) / 3
                cz = sum(p[2] for p in tri) / 3
                cy = sum(ys) / 3
                if in_cave(cx, cz) and cy < CAVE_ROOF + 2.6:
                    continue
                a, b, c = tri
                ux, uy, uz = b[0] - a[0], b[1] - a[1], b[2] - a[2]
                vx, vy, vz = c[0] - a[0], c[1] - a[1], c[2] - a[2]
                nx_, ny_, nz_ = uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx
                ln = sqrt(nx_ * nx_ + ny_ * ny_ + nz_ * nz_) or 1
                ny_ = abs(ny_ / ln)
                u,v = cave_local(cx,cz)
                color = ground_color(cx, cz, cy, ny_)
                # Cut back the cliff behind the collar, including triangles
                # straddling the opening. Preserve the island generation seed.
                if abs(u)<4.6 and -3.6<v<3.3 and min(ys)<8.8:
                    rng.random()
                    continue
                m.polygon(list(tri), color, (0, 1, 0), .035)


# ---------------------------------------------------------------- plants and rocks
def pine(x, z, h, y=None):
    y = H(x, z) - .1 if y is None else y
    m.limb((x, y, z), (x + .1, y + h * .85, z), .065 * h, .022 * h, '70583f', 6)
    palette = rng.choice([('315d56', '447b64', '629878'), ('365953', '52816a', '72a278'), ('386d67', '559078', '78a981'), ('2f5a4c', '467a5c', '64946f')])
    turn = rng.uniform(0, 6.28)
    for j in range(3):
        r = h * (.3 - .055 * j)
        base = y + h * (.2 + .23 * j)
        pts = [(x + r * (1 if i % 2 == 0 else .74) * cos(i * pi / 5 + j + turn), base + (.12 if i % 2 else 0) * h, z + r * (1 if i % 2 == 0 else .74) * sin(i * pi / 5 + j + turn)) for i in range(10)]
        for i, a in enumerate(pts):
            m.polygon([a, pts[(i + 1) % 10], (x + .1, base + h * (.46 - .055 * j), z)], palette[j], (a[0] - x, .2, a[2] - z), .07)
        m.polygon(pts[::-1], tint(palette[j], .72), (0, -1, 0), .03)
    solid(x, z, max(.3, .05 * h), max(.3, .05 * h), True)


def broadleaf(x, z, h):
    """A rounded alder or oak by the creek and in the meadows: a forked trunk and clustered crowns."""
    y = H(x, z) - .1
    m.limb((x, y, z), (x, y + h * .45, z), .06 * h, .045 * h, '6e5640', 6)
    greens = rng.choice([('5f8a45', '6f9a4f', '7fa957'), ('6b8f3e', '7c9f48', '8daf55'), ('557f48', '668f52', '79a05e')])
    for k in range(3):
        a = k * 2.1 + rng.uniform(-.3, .3)
        m.limb((x, y + h * .4, z), (x + .22 * h * cos(a), y + h * .62, z + .22 * h * sin(a)), .03 * h, .02 * h, '6e5640', 5)
    for k in range(6):
        a = rng.uniform(0, 6.28)
        r = rng.uniform(0, .25) * h
        m.egg((x + r * cos(a), y + h * rng.uniform(.68, .86), z + r * sin(a)), (h * rng.uniform(.2, .28), h * rng.uniform(.16, .22), h * rng.uniform(.2, .28)), greens[k % 3], 7)
    solid(x, z, .35, .35, True)


def bush(x, z, size=1.0, flowers=None):
    y = H(x, z)
    greens = rng.choice([('6f9a4f', '7fa957'), ('5f8a45', '74a050'), ('7a9f52', '8cb05c')])
    for k in range(3):
        a = k * 2.2 + rng.uniform(0, 1)
        m.egg((x + .3 * size * cos(a), y + .25 * size, z + .3 * size * sin(a)), (.45 * size, .36 * size, .42 * size), greens[k % 2], 7)
    if flowers:
        for k in range(6):
            a = rng.uniform(0, 6.28)
            m.egg((x + .5 * size * cos(a), y + .45 * size + rng.uniform(0, .2), z + .5 * size * sin(a)), (.06, .05, .06), flowers, 4)


def tuft(x, z, color=None, tall=1.0):
    y = H(x, z) - .02
    color = color or rng.choice(['83974e', 'd0b870', 'bdc47b', '9aaa5a', 'a6b35f'])
    for k in range(3):
        v = k * 2.1 + rng.uniform(0, .6)
        m.polygon([(x - .05, y, z), (x + .07, y, z + .05), (x + .14 * cos(v), y + rng.uniform(.3, .5) * tall, z + .12 * sin(v))], color, (0, 1, 0))


def flower(x, z, color):
    y = H(x, z)
    m.limb((x, y, z), (x, y + .28, z), .012, .01, '5f7d3f', 3)
    for k in range(5):
        a = k * 2 * pi / 5
        m.egg((x + .045 * cos(a), y + .3, z + .045 * sin(a)), (.04, .015, .04), color, 4)
    m.egg((x, y + .31, z), (.025, .02, .025), 'f2c94c', 4)


def boulder(x, z, r, y=None, colors=None, block=True):
    y = H(x, z) if y is None else y
    colors = colors or ['9f9287', 'b5a99a', '8f857b', 'aaa092']
    m.egg((x, y + r * .15, z), (r * rng.uniform(.9, 1.2), r * rng.uniform(.55, .85), r * rng.uniform(.8, 1.1)), rng.choice(colors), 7)
    if block and r > .45:
        solid(x, z, r * .85, r * .85, True, y + r * .8)


def crag(x, z, rx, rz, h, y0=None, palette=None):
    """A broken rock stack: rings of jagged radius stepping in like layered strata, a ragged top."""
    y0 = H(x, z) if y0 is None else y0
    palette = palette or ['8d8478', 'a39a8c', '978d80', 'b0a697', '857c71', '9a9183', 'a8a092']
    n = 10
    angles = [2 * pi * i / n + rng.uniform(-.12, .12) for i in range(n)]
    rings = []
    for y, s in [(-1.2, 1.1), (.0, 1.06), (h * .3, .96), (h * .55, .86), (h * .78, .66), (h * .93, .4), (h, .14)]:
        rings.append([(x + rx * s * rng.uniform(.84, 1.1) * cos(a), y0 + y + rng.uniform(-.05, .05) * h, z + rz * s * rng.uniform(.84, 1.1) * sin(a)) for a in angles])
    m.loft(rings, [rng.choice(palette) for _ in rings], .05)
    solid(x, z, rx * .9, rz * .9, True, y0 + h)


def log(x, z, length, angle):
    """A fallen log resting on the ground along its whole length (each end on the ground under it)."""
    dx, dz = cos(angle) * length / 2, sin(angle) * length / 2
    ya, yb = H(x - dx, z - dz) + .15, H(x + dx, z + dz) + .14
    ym = H(x, z) + .15
    if ym > (ya + yb) / 2 + .05:
        return False
    m.limb((x - dx, ya, z - dz), (x + dx, yb, z + dz), .17, .15, '7d6249', 7)
    m.egg((x + dx, yb, z + dz), (.03, .14, .14), 'c9a77a', 6)
    return True


# ---------------------------------------------------------------- timber details
PLANKS = ['90664a', 'ab7e57', '9b7150', 'af855f', '856249', 'a57c58']
GREY_PLANKS = ['8f8779', '9b9384', '857e72', 'a29a8b', '8a8376']


def plank_deck(x0, z0, x1, z1, y, run='x', colors=PLANKS, piles=True, solid_under=False):
    """A timber deck: planks across `run`, joists and piles under it down to the sea bed."""
    if run == 'x':
        z = z0
        k = 0
        while z < z1 - .01:
            w = min(.34, z1 - z)
            box(((x0 + x1) / 2, y - .05, z + w / 2), (x1 - x0, .1, w - .025), colors[(k * 3 + k // 2) % len(colors)], .03)
            z += .34
            k += 1
    else:
        x = x0
        k = 0
        while x < x1 - .01:
            w = min(.34, x1 - x)
            box((x + w / 2, y - .05, (z0 + z1) / 2), (w - .025, .1, z1 - z0), colors[(k * 3 + k // 2) % len(colors)], .03)
            x += .34
            k += 1
    # A darker fascia board round the edge.
    box(((x0 + x1) / 2, y - .17, z0), (x1 - x0, .2, .08), '6b4f3a')
    box(((x0 + x1) / 2, y - .17, z1), (x1 - x0, .2, .08), '6b4f3a')
    box((x0, y - .17, (z0 + z1) / 2), (.08, .2, z1 - z0), '6b4f3a')
    box((x1, y - .17, (z0 + z1) / 2), (.08, .2, z1 - z0), '6b4f3a')
    if piles:
        step = 2.6
        nx_ = max(1, int((x1 - x0) / step))
        nz_ = max(1, int((z1 - z0) / step))
        for a in range(nx_ + 1):
            for b in range(nz_ + 1):
                px = x0 + .15 + (x1 - x0 - .3) * a / nx_
                pz = z0 + .15 + (z1 - z0 - .3) * b / nz_
                g = H(px, pz)
                if g < y - .25:
                    m.limb((px, g - .3, pz), (px, y - .1, pz), .14, .12, '6f5a47', 6)
                    if g < .2:
                        # A band of weed and barnacles where the tide washes.
                        m.limb((px, -.25, pz), (px, .22, pz), .155, .155, '4f5b45', 6)


def rail(x0, z0, x1, z1, y, posts=1.6):
    length = hypot(x1 - x0, z1 - z0)
    n = max(1, int(length / posts))
    for k in range(n + 1):
        t = k / n
        x, z = lerp(x0, x1, t), lerp(z0, z1, t)
        m.limb((x, y, z), (x, y + .95, z), .055, .05, '6b4f3a', 5)
    m.limb((x0, y + .95, z0), (x1, y + .95, z1), .045, .045, '8a6a4c', 5)
    m.limb((x0, y + .5, z0), (x1, y + .5, z1), .03, .03, '7a5c40', 5)


def bollard(x, z, y):
    m.stack(x, y, z, [(0, .17, .17), (.38, .15, .15), (.45, .2, .2), (.52, .12, .12)], ['3a4044', '30373a', '3a4044'], 8)
    solid(x, z, .2, .2, True, y + .5)


def barrel(x, z, y, color='986a48'):
    m.stack(x, y, z, [(0, .26, .26), (.15, .3, .3), (.45, .3, .3), (.6, .26, .26)], [tint(color, 1.08), color, tint(color, .95)], 10)
    for dy in (.12, .48):
        m.stack(x, y + dy, z, [(0, .305, .305), (.04, .305, .305)], ['53615b'], 10)
    solid(x, z, .3, .3, True, y + .6)


def crate(x, z, y, a=0.0, color='8a6448', s=.55):
    box((x, y + s / 2, z), (s, s, s), color)
    for k in (-1, 1):
        box((x, y + s / 2 + k * s * .3, z + s / 2 + .01), (s * 1.01, .06, .02), tint(color, 1.25))
    solid(x, z, s * .6, s * .6, False, y + s)


def lobster_pot(x, z, y):
    box((x, y + .02, z), (.7, .04, .45), '7a5c40')
    for k in range(5):
        a = pi * k / 4
        m.limb((x - .33, y + .02, z + .22 * cos(a)), (x + .33, y + .02, z + .22 * cos(a)), .012, .012, '5a4535', 3)
        m.limb((x - .33 + .165 * k, y + .02, z - .22), (x - .33 + .165 * k, y + .3, z), .012, .012, '6f8a7a', 3)
        m.limb((x - .33 + .165 * k, y + .3, z), (x - .33 + .165 * k, y + .02, z + .22), .012, .012, '6f8a7a', 3)
    m.limb((x - .35, y + .3, z), (x + .35, y + .3, z), .015, .015, '6f8a7a', 3)


def coil(x, z, y, color='c3a276'):
    for k in range(3):
        r = .26 - k * .06
        for j in range(12):
            a, b = 2 * pi * j / 12, 2 * pi * (j + 1) / 12
            m.limb((x + r * cos(a), y + .03 + k * .04, z + r * sin(a)), (x + r * cos(b), y + .03 + k * .04, z + r * sin(b)), .028, .028, color, 4)


def lamp_post(x, z, y):
    m.stack(x, y, z, [(0, .16, .16), (.22, .12, .12), (.3, .07, .07), (2.9, .055, .055), (3.0, .09, .09)], ['262b2e', '2d3336', '262b2e', '2d3336'], 8)
    m.limb((x, y + 2.95, z), (x + .32, y + 2.95, z), .03, .03, '262b2e', 4)
    m.stack(x + .36, y + 2.5, z, [(0, .1, .1), (.08, .14, .14), (.36, .14, .14), (.42, .07, .07), (.5, .02, .02)], ['262b2e', 'f0d58f', '30373a', '262b2e'], 6)
    solid(x, z, .18, .18, True, y + 3)
    lamps.append([round(x + .36, 3), round(y + 2.72, 3), round(z, 3)])


def bench(x, z, y, angle=0.0):
    c, s_ = cos(angle), sin(angle)

    def at(u, v, w):
        return (x + u * c - w * s_, y + v, z + u * s_ + w * c)
    for u in (-.7, .7):
        m.limb(at(u, 0, -.15), at(u, .42, -.15), .04, .04, '3a4044', 4)
        m.limb(at(u, 0, .15), at(u, .42, .15), .04, .04, '3a4044', 4)
        m.limb(at(u, .42, -.2), at(u, .9, -.28), .035, .035, '3a4044', 4)
    for k in range(3):
        m.limb(at(-.85, .44, -.18 + k * .15), at(.85, .44, -.18 + k * .15), .04, .04, 'a87a4f', 4)
    for k in range(2):
        m.limb(at(-.85, .62 + k * .18, -.23 - k * .03), at(.85, .62 + k * .18, -.23 - k * .03), .04, .04, 'a87a4f', 4)
    solid(x, z, .8, .8, True, y + .45)


def flower_tub(x, z, y, color=None):
    m.stack(x, y, z, [(0, .26, .26), (.35, .32, .32), (.4, .34, .34)], ['8a6a4c', '9b7150'], 8)
    m.egg((x, y + .5, z), (.3, .2, .3), '5f8a45', 6)
    color = color or rng.choice(['d23a4a', 'f2efe6', 'e8a33a', 'b44a8a'])
    for k in range(7):
        a = rng.uniform(0, 6.28)
        m.egg((x + .2 * cos(a), y + .62, z + .2 * sin(a)), (.06, .05, .06), color, 4)
    solid(x, z, .35, .35, True, y + .5)


def life_ring(x, z, y, face=1):
    m.limb((x, y, z), (x, y + 1.3, z), .05, .05, '6b4f3a', 5)
    for j in range(16):
        a, b = 2 * pi * j / 16, 2 * pi * (j + 1) / 16
        color = 'e85a3a' if (j // 2) % 2 == 0 else 'f3efe6'
        m.limb((x + .3 * cos(a), y + .95 + .3 * sin(a), z + face * .07), (x + .3 * cos(b), y + .95 + .3 * sin(b), z + face * .07), .07, .07, color, 5)
    solid(x, z, .1, .1, True, y + 1.3)


# ---------------------------------------------------------------- buildings
DOOR_W, DOOR_H = 1.05, 2.05
# Vertex ranges of window glass: saved with alpha .7 so the paint shader lights them at night (and nothing else).
GLASS = []
doors = {}


def window(x, y, z, w=.95, h=1.15, frame='f3efe4', shutters=None, face=1):
    """A timber sash window: a painted frame, dark glazing (it glows at night), glazing bars and a sill box."""
    plate(x, y, z + face * .03, w + .22, h + .22, frame, .01, face)
    start = len(m.col)
    plate(x, y, z + face * .05, w, h, '2f4950', .01, face)
    GLASS.append((start, len(m.col)))
    plate(x, y, z + face * .06, .05, h, frame, 0, face)
    plate(x, y + h * .08, z + face * .061, w, .05, frame, 0, face)
    box((x, y - h / 2 - .1, z + face * .1), (w + .3, .08, .2), frame)
    if shutters:
        for side in (-1, 1):
            plate(x + side * (w / 2 + .3), y, z + face * .02, .42, h + .1, shutters, .02, face)
            for k in range(4):
                plate(x + side * (w / 2 + .3), y - h / 2 + .22 + k * (h - .3) / 3, z + face * .03, .32, .045, tint(shutters, .8), 0, face)


def window_side(x, y, z, w=.9, h=1.1, frame='f3efe4', face=1):
    side_plate(x + face * .03, y, z, w + .22, h + .22, frame, face, .01)
    start = len(m.col)
    side_plate(x + face * .05, y, z, w, h, '2f4950', face, .01)
    GLASS.append((start, len(m.col)))
    side_plate(x + face * .06, y, z, .05, h, frame, face, 0)
    box((x + face * .1, y - h / 2 - .1, z), (.2, .08, w + .3), frame)


def clapboard(x0, x1, z0, z1, base, top, color):
    """Walls of overlapping painted weatherboards: a dark core box with boards standing proud on all four sides."""
    box(((x0 + x1) / 2, (base + top) / 2, (z0 + z1) / 2), (x1 - x0 - .06, top - base, z1 - z0 - .06), tint(color, .7), 0)
    rows = int((top - base) / .24)
    for k in range(rows):
        y = base + (k + .5) * (top - base) / rows
        f = 1 + .05 * ((k * 7) % 3 - 1)
        c = tint(color, f)
        plate((x0 + x1) / 2, y, z1, x1 - x0, (top - base) / rows - .03, c, .01, 1)
        plate((x0 + x1) / 2, y, z0, x1 - x0, (top - base) / rows - .03, c, .01, -1)
        side_plate(x0, y, (z0 + z1) / 2, z1 - z0, (top - base) / rows - .03, c, -1, .01)
        side_plate(x1, y, (z0 + z1) / 2, z1 - z0, (top - base) / rows - .03, c, 1, .01)
    for x in (x0, x1):
        for z in (z0, z1):
            box((x, (base + top) / 2, z), (.16, top - base + .02, .16), 'efe6d2')


def roof(x0, x1, z0, z1, eave, rise, color, sheets=False, over=.45):
    """A gabled roof, ridge running along x: rows of shingles (or tin sheets) on both slopes, gable ends filled."""
    zm = (z0 + z1) / 2
    ridge = eave + rise
    for z_edge, out in ((z1 + over, 1), (z0 - over, -1)):
        rows = 7
        for k in range(rows):
            t0, t1 = k / rows, (k + 1) / rows
            za, zc = lerp(z_edge, zm, t0), lerp(z_edge, zm, t1)
            ya, yc = lerp(eave - .1, ridge, t0), lerp(eave - .1, ridge, t1)
            if sheets:
                n = int((x1 - x0 + 2 * over) / .8)
                for i in range(n):
                    xa = x0 - over + (x1 - x0 + 2 * over) * i / n
                    xb = x0 - over + (x1 - x0 + 2 * over) * (i + 1) / n
                    c = tint(color, rng.uniform(.88, 1.08)) if rng.random() > .08 else 'a5704f'
                    quad([(xa, ya + .02, za), (xb, ya + .02, za), (xb, yc + .02, zc), (xa, yc + .02, zc)], c, (0, 1, out), .02)
                    m.limb((xa, ya + .04, za), (xa, yc + .04, zc), .02, .02, tint(color, .8), 4)
                if k == 0:
                    pass
                continue
            # Shingle courses, each a little proud of the one above and offset.
            n = int((x1 - x0 + 2 * over) / .45)
            for i in range(n):
                xa = x0 - over + (x1 - x0 + 2 * over) * (i + (.5 if k % 2 else 0)) / n
                xb = min(x1 + over, xa + (x1 - x0 + 2 * over) / n - .02)
                if xb <= xa:
                    continue
                c = tint(color, rng.uniform(.86, 1.1))
                quad([(xa, ya + .03, za), (xb, ya + .03, za), (xb, yc + .05, zc), (xa, yc + .05, zc)], c, (0, 1, out), .02)
        quad([(x0 - over, eave - .16, z_edge), (x1 + over, eave - .16, z_edge), (x1 + over, ridge - .1, zm), (x0 - over, ridge - .1, zm)], tint(color, .6), (0, -1, 0), 0)
        box(((x0 + x1) / 2, eave - .12, z_edge), (x1 - x0 + 2 * over, .14, .1), 'efe6d2')
    m.limb((x0 - over, ridge + .06, zm), (x1 + over, ridge + .06, zm), .1, .1, tint(color, .75), 6)
    return ridge, zm


def gable_ends(x0, x1, z0, z1, eave, ridge, color):
    zm = (z0 + z1) / 2
    for x, side in ((x0, -1), (x1, 1)):
        rows = 6
        for k in range(rows):
            ya, yb = lerp(eave, ridge, k / rows), lerp(eave, ridge, (k + 1) / rows)
            ha, hb = (z1 - z0) / 2 * (1 - k / rows), (z1 - z0) / 2 * (1 - (k + 1) / rows)
            quad([(x + side * .01, ya, zm - ha), (x + side * .01, ya, zm + ha), (x + side * .01, yb, zm + hb), (x + side * .01, yb, zm - hb)], tint(color, 1 + .05 * ((k * 7) % 3 - 1)), (side, 0, 0), .01)


def doorway(x, z_front, base, color, frame='efe6d2', hinge_left=True):
    """A real doorway in a front wall: a dark lobby behind it and a frame round it. The door itself is a separate model.
    Returns the hinge position for the game."""
    half = DOOR_W / 2
    # A recessed entry with room for the door to swing and for the walker to cross.
    depth = 2.35
    back = z_front - depth
    box((x, base + DOOR_H / 2, back), (DOOR_W + .3, DOOR_H + .1, .04), '302c2c', 0)
    for side in (-1, 1):
        side_plate(x + side * (half + .006), base + DOOR_H / 2, z_front - depth / 2,
                   depth, DOOR_H, '584238', -side, 0)
    box((x, base + DOOR_H + .005, z_front - depth / 2), (DOOR_W + .3, .04, depth), '382f2c', 0)
    box((x, base + .01, z_front - depth / 2), (DOOR_W + .2, .02, depth), '604537', 0)
    # Keep the island's random decoration sequence independent of the interior details.
    state = rng.getstate()
    for i in range(9):
        box((x, base + .025, z_front - .13 - i*.26), (DOOR_W + .04, .014, .25), '896349' if i < 4 else '654533')
    for side in (-1, 1):
        box((x + side*.51, base + 1., back + .14), (.07, 2., .08), '734e36')
    box((x, base + .74, back + .18), (1.06, .09, .34), '865838')
    box((x + .23, base + .93, back + .21), (.16, .26, .16), 'ffbf68')
    for y in (.81, 1.08):
        box((x + .23, base + y, back + .21), (.21, .04, .21), '392f29')
    for i in range(3):
        box((x - .36 + .095*i, base + .91, back + .19), (.08, .24, .19), ['876348','6a4137','39605a'][i])
    rng.setstate(state)
    # The frame, standing proud of the wall.
    for side in (-1, 1):
        box((x + side * (half + .1), base + DOOR_H / 2, z_front + .06), (.16, DOOR_H + .1, .14), frame)
    box((x, base + DOOR_H + .12, z_front + .06), (DOOR_W + .5, .18, .16), frame)
    box((x, base + .03, z_front + .2), (DOOR_W + .4, .06, .4), '8a8070')
    hinge = (x - half + .04, base, z_front - .08) if hinge_left else (x + half - .04, base, z_front - .08)
    return hinge


def front_wall_with_door(x0, x1, z, base, top, color, door_x):
    """The front wall's weatherboards, leaving the doorway open."""
    rows = int((top - base) / .24)
    half = DOOR_W / 2 + .02
    for k in range(rows):
        y = base + (k + .5) * (top - base) / rows
        hgt = (top - base) / rows - .03
        c = tint(color, 1 + .05 * ((k * 7) % 3 - 1))
        if y + hgt / 2 > base + DOOR_H + .02:
            plate((x0 + x1) / 2, y, z, x1 - x0, hgt, c, .01, 1)
        else:
            a, b = x0, door_x - half
            plate((a + b) / 2, y, z, b - a, hgt, c, .01, 1)
            a, b = door_x + half, x1
            plate((a + b) / 2, y, z, b - a, hgt, c, .01, 1)


def shop(name, cx, z_front, w, d, wall, trim, roof_color, door_dx=0.0, floors=1.0, sign=None, sheets=False, shutters=None, chimney_at=None, front_windows=True):
    """A timber shop facing the water (+z): weatherboard walls, a real doorway, windows, a gabled roof."""
    base = VILLAGE_Y
    x0, x1 = cx - w / 2, cx + w / 2
    z1, z0 = z_front, z_front - d
    top = base + 2.75 * floors
    # Stop the building core behind the vestibule. Back the weatherboards on both sides of the opening.
    door_x = cx + door_dx
    state = rng.getstate()
    for a, b in [(x0+.03, door_x-DOOR_W/2-.02), (door_x+DOOR_W/2+.02, x1-.03)]:
        box(((a+b)/2, (base+top)/2, z1-1.34), (b-a, top-base, 2.56), tint(wall,.7), 0)
    box((door_x, (base+DOOR_H+top)/2, z1-1.34), (DOOR_W+.04, top-base-DOOR_H, 2.56), tint(wall,.7), 0)
    rng.setstate(state)
    box((cx, (base + top) / 2, (z0 + z1) / 2 - 1.24), (w - .06, top - base, d - 2.54), tint(wall, .7), 0)
    rows = int((top - base) / .24)
    for k in range(rows):
        y = base + (k + .5) * (top - base) / rows
        hgt = (top - base) / rows - .03
        c = tint(wall, 1 + .05 * ((k * 7) % 3 - 1))
        plate(cx, y, z0, w, hgt, c, .01, -1)
        side_plate(x0, y, (z0 + z1) / 2, d, hgt, c, -1, .01)
        side_plate(x1, y, (z0 + z1) / 2, d, hgt, c, 1, .01)
    front_wall_with_door(x0, x1, z1, base, top, wall, door_x)
    for x in (x0, x1):
        for z in (z0, z1):
            box((x, (base + top) / 2, z), (.16, top - base + .02, .16), trim)
    # Keep the foundation out of the threshold and the swinging panel.
    if name == 'shack':
        # The creek bank falls away at the rear. Tuck the sill inside the siding
        # and keep its top clear of the level grass at the uphill corner.
        foot = min(H(x, z) for x in (x0, x1) for z in (z0, z1)) - .12
        sill = base + .012
        box((cx, (foot + sill) / 2, (z0 + z1) / 2), (w - .03, sill - foot, d - .03), '7d7466')
    else:
        box((cx, base - .07, (z0 + z1) / 2), (w + .1, .14, d + .1), '7d7466')
    hinge = doorway(door_x, z1, base, trim)
    # Windows either side of the door, and one or two in each side wall.
    for wx in (x0 + (door_x - DOOR_W / 2 - x0) / 2, door_x + DOOR_W / 2 + (x1 - door_x - DOOR_W / 2) / 2):
        if abs(wx - door_x) > 1.4 and x0 + .8 < wx < x1 - .8:
            (window if front_windows else lambda *a: unseen(window, *a))(wx, base + 1.45, z1, 1.15, 1.15, trim, shutters)
    for side, x in ((-1, x0), (1, x1)):
        window_side(x, base + 1.5, (z0 + z1) / 2, .9, 1.05, trim, side)
    if floors > 1.2:
        for wx in (cx - w / 4, cx + w / 4):
            (window if front_windows else lambda *a: unseen(window, *a))(wx, base + 2.75 + 1.2, z1, .9, 1.0, trim, shutters)
    ridge, zm = roof(x0, x1, z0, z1, top, d * .42, roof_color, sheets)
    gable_ends(x0, x1, z0, z1, top, ridge, wall)
    if chimney_at is not None:
        cxx = chimney_at
        box((cxx, (top + ridge + .8) / 2, zm - .7), (.55, ridge + .8 - top, .5), 'a0796a', .03)
        box((cxx, ridge + .85, zm - .7), (.68, .1, .62), '8a6a5a')
    # A sign board over the door (the game writes the shop's name on it).
    if sign:
        box((door_x, top - .45, z1 + .12), (min(w - 1.2, 4.2), .62, .08), sign[1])
        box((door_x, top - .45, z1 + .08), (min(w - 1.2, 4.2) + .14, .74, .04), trim)
        spots[name + '_sign'] = [round(door_x, 3), round(top - .45, 3), round(z1 + .17, 3)]
    solid(cx, (z0 + z1) / 2 - .1, w / 2 + .05, d / 2 + .05, False, top)
    doors[name] = hinge
    spots[name + '_door'] = [round(door_x, 3), base, round(z1 + .95, 3)]
    return x0, x1, z0, z1, top


def awning(x0, x1, z, y, color_a, color_b, depth=1.3):
    n = int((x1 - x0) / .45)
    for i in range(n):
        xa = x0 + (x1 - x0) * i / n
        xb = x0 + (x1 - x0) * (i + 1) / n
        quad([(xa, y, z), (xb, y, z), (xb, y - .5, z + depth), (xa, y - .5, z + depth)], color_a if i % 2 == 0 else color_b, (0, 1, 1), .01)
        quad([(xa, y - .5, z + depth), (xb, y - .5, z + depth), (xb, y - .75, z + depth + .02), (xa, y - .75, z + depth + .02)], color_a if i % 2 == 0 else color_b, (0, 0, 1), .01)


def window_box(x, y, z, w=1.2):
    box((x, y, z + .2), (w, .22, .26), '7a5c40')
    for k in range(int(w / .16)):
        m.egg((x - w / 2 + .1 + k * .16, y + .17, z + .2), (.09, .08, .09), '5f8a45', 5)
        m.egg((x - w / 2 + .1 + k * .16, y + .24, z + .22), (.04, .04, .04), rng.choice(['d23a4a', 'f2efe6', 'e8a33a', 'b44a8a']), 4)


# ---------------------------------------------------------------- the wharf village
BOARD_X0, BOARD_X1, BOARD_Z0, BOARD_Z1 = -36.0, 46.0, 41.8, 46.5
JETTY_X0, JETTY_X1, JETTY_Z1 = -2.6, .6, 67.0


def wharf():
    # The boardwalk along the bay and the jetty out from its middle.
    plank_deck(BOARD_X0, BOARD_Z0, BOARD_X1, BOARD_Z1, DECK_Y, 'x')
    decks.append([BOARD_X0, BOARD_Z0, BOARD_X1, BOARD_Z1, DECK_Y])
    plank_deck(JETTY_X0, BOARD_Z1 - .05, JETTY_X1, JETTY_Z1, DECK_Y, 'z')
    decks.append([JETTY_X0, BOARD_Z1 - .05, JETTY_X1, JETTY_Z1, DECK_Y])
    # Bollards along the front and the jetty, a low rail on the seaward edge either side of the jetty and the slipway.
    for x in [BOARD_X0 + 1.2 + k * 4.2 for k in range(20)]:
        if JETTY_X0 - .8 < x < JETTY_X1 + .8 or x > SLIP_X0 - 2.5:
            continue
        bollard(x, BOARD_Z1 - .35, DECK_Y)
    for z in (50, 55, 60, 65):
        bollard(JETTY_X1 - .3, z, DECK_Y)
        bollard(JETTY_X0 + .3, z, DECK_Y)
    rail(BOARD_X0 + .1, BOARD_Z0 + .2, BOARD_X0 + .1, BOARD_Z1 - .1, DECK_Y)
    solid(BOARD_X0 + .1, (BOARD_Z0 + BOARD_Z1) / 2, .12, (BOARD_Z1 - BOARD_Z0) / 2, False, DECK_Y + 1)
    # A ladder down the jetty's end, a life ring, a lamp at the end.
    for k in range(5):
        box((JETTY_X1 - 1, DECK_Y - .3 - k * .35, JETTY_Z1 + .08), (.7, .05, .05), '6b5440')
    for dx in (-.35, .35):
        m.limb((JETTY_X1 - 1 + dx, -.6, JETTY_Z1 + .08), (JETTY_X1 - 1 + dx, DECK_Y + .55, JETTY_Z1 + .08), .035, .035, '6b5440', 5)
    life_ring(JETTY_X0 + .25, 58, DECK_Y, -1)
    lamp_post(JETTY_X0 + .3, JETTY_Z1 - .5, DECK_Y)
    spots['jetty_board'] = [round(JETTY_X1 - .7, 3), DECK_Y, 60.5]
    spots['boat_berth'] = [round(JETTY_X1 + 2.25, 3), 0, 60.5]
    spots['start'] = [-1.0, DECK_Y, 40.5]
    # Lamps along the boardwalk.
    for x in (-30, -16, -2.5 if False else -5, 13, 27, 41):
        lamp_post(x, BOARD_Z1 - 1.0, DECK_Y)
    # Benches facing the water, flower tubs, barrels, crates and pots, coiled ropes.
    for x, a in ((-20.5, pi), (9.5, pi), (32.5, pi)):
        bench(x, BOARD_Z1 - 1.5, DECK_Y, a)
    for x in (-33.5, -9.0, 24.0, 44.5):
        flower_tub(x, BOARD_Z0 + .8, DECK_Y)
    barrel(-28.6, BOARD_Z0 + .7, DECK_Y)
    barrel(-28.0, BOARD_Z0 + 1.3, DECK_Y, '8a6448')
    crate(-27.3, BOARD_Z0 + .65, DECK_Y)
    crate(-27.3, BOARD_Z0 + .65, DECK_Y + .55, color='9b7150', s=.45)
    unseen(lobster_pot, 3.2, BOARD_Z1 - .9, DECK_Y)
    unseen(lobster_pot, 3.3, BOARD_Z1 - .9, DECK_Y + .31)
    unseen(lobster_pot, 4.1, BOARD_Z1 - 1.5, DECK_Y)
    coil(JETTY_X1 - .7, 52.5, DECK_Y)
    coil(18.0, BOARD_Z1 - .9, DECK_Y, 'b8463c')
    # A notice board by the jetty, with pinned notes.
    nx_, nz_ = -4.4, BOARD_Z0 + .6
    for dx in (-.7, .7):
        m.limb((nx_ + dx, DECK_Y, nz_), (nx_ + dx, DECK_Y + 2.0, nz_), .06, .06, '6b4f3a', 5)
    box((nx_, DECK_Y + 1.45, nz_), (1.6, 1.0, .08), '7a5c40')
    box((nx_, DECK_Y + 1.45, nz_ + .05), (1.45, .86, .02), 'c9a77a')
    for k in range(5):
        plate(nx_ - .5 + k * .25, DECK_Y + 1.4 + .15 * sin(k * 2.0), nz_ + .07, .22, .28, rng.choice(['f3efe6', 'efe2c0', 'dfe8e6']), .02)
    box((nx_, DECK_Y + 2.02, nz_), (1.8, .1, .3), '6b4f3a')
    solid(nx_, nz_, .85, .15, False, DECK_Y + 2)
    # Nets drying on a frame at the sea edge of the boardwalk, west end.
    fx, fz = -31.0, 46.1
    for dx in (-1.4, 1.4):
        m.limb((fx + dx, VILLAGE_Y, fz), (fx + dx, VILLAGE_Y + 2.1, fz), .06, .06, '6b4f3a', 5)
    m.limb((fx - 1.5, VILLAGE_Y + 2.05, fz), (fx + 1.5, VILLAGE_Y + 2.05, fz), .05, .05, '6b4f3a', 5)
    for k in range(13):
        x = fx - 1.3 + k * .217
        m.limb((x, VILLAGE_Y + 2.02, fz), (x + .03, VILLAGE_Y + .7 + .2 * sin(k * 1.3), fz + .02), .012, .012, '6f8a7a', 3)
    for k in range(4):
        y = VILLAGE_Y + 1.85 - k * .3
        m.limb((fx - 1.3, y, fz + .02), (fx + 1.3, y + .03 * sin(k), fz + .02), .01, .01, '6f8a7a', 3)
    for k, dx in enumerate((-.9, 0, .9)):
        m.egg((fx + dx, VILLAGE_Y + .95, fz + .05), (.12, .12, .12), ['d97a3a', 'f3efe6', 'b8463c'][k], 6)
    solid(fx, fz, 1.5, .25, False, VILLAGE_Y + 2)


def shack():
    """Grandad's shack: weathered grey boards, a rusty tin roof, a porch with a rocking chair, a stovepipe."""
    cx, zf, w, d = -42.0, 31.0, 6.4, 5.4
    x0, x1, z0, z1, top = shop('shack', cx, zf, w, d, '9b9384', 'd8d0bd', '8e9a92', door_dx=-.6, sign=None, sheets=True, chimney_at=None)
    # The porch: a raised deck across the front with a little step, posts and a lean-to roof.
    py = VILLAGE_Y + .2
    plank_deck(x0 - .2, z1 + .02, x1 + .2, z1 + 1.9, py, 'x', GREY_PLANKS, piles=False)
    decks.append([x0 - .2, z1 + .02, x1 + .2, z1 + 1.9, py])
    for x in (x0, x1, cx + 1.6):
        m.limb((x, py, z1 + 1.75), (x, top - .1, z1 + 1.75), .07, .07, '7a7266', 5)
        solid(x, z1 + 1.75, .1, .1, True, top)
    for i in range(10):
        xa = x0 - .4 + (x1 - x0 + .8) * i / 10
        xb = x0 - .4 + (x1 - x0 + .8) * (i + 1) / 10
        quad([(xa, top + .05, z1), (xb, top + .05, z1), (xb, top - .35, z1 + 2.1), (xa, top - .35, z1 + 2.1)], tint('8e9a92', rng.uniform(.85, 1.08)) if rng.random() > .15 else 'a5704f', (0, 1, 1), .02)
    # A rocking chair, an old crate with a lantern, a bucket and a tabby's cushion.
    rx_, rz_ = cx + 1.9, z1 + .9
    for dx in (-.25, .25):
        m.limb((rx_ + dx, py + .05, rz_ - .3), (rx_ + dx, py + .05, rz_ + .3), .025, .025, '6b4f3a', 4)
        m.limb((rx_ + dx, py + .05, rz_), (rx_ + dx, py + .45, rz_), .03, .03, '6b4f3a', 4)
        m.limb((rx_ + dx, py + .45, rz_ - .15), (rx_ + dx, py + 1.05, rz_ - .3), .03, .03, '6b4f3a', 4)
    box((rx_, py + .47, rz_), (.6, .06, .5), '8a6a4c')
    box((rx_, py + .8, rz_ - .22), (.6, .5, .05), '8a6a4c')
    box((rx_ + .05, py + .52, rz_ + .02), (.5, .05, .42), 'b8463c')
    crate(cx - 2.4, z1 + 1.0, py, color='857e72', s=.5)
    m.stack(cx - 2.4, py + .5, z1 + 1.0, [(0, .1, .1), (.25, .12, .12), (.3, .05, .05)], ['2f3a3c', 'f0d58f'], 6)
    m.stack(cx + 3.6, VILLAGE_Y, z1 + .6, [(0, .16, .16), (.32, .2, .2)], ['8f9a9c', '9fabac'], 8)
    spots['porch_cat'] = [round(cx + .9, 3), round(py, 3), round(z1 + .8, 3)]
    # The stovepipe and a woodpile by the side wall, a water butt, an old upturned dinghy behind.
    m.limb((x1 - 1.0, top + 1.0, z0 + 1.6), (x1 - 1.0, top + 2.6, z0 + 1.6), .12, .12, '3a4044', 6)
    m.stack(x1 - 1.0, top + 2.6, z0 + 1.6, [(0, .2, .2), (.12, .2, .2), (.2, .05, .05)], ['30373a', '30373a'], 6)
    for k in range(4):
        for j in range(6 - k):
            m.limb((x0 - .7, VILLAGE_Y + .14 + k * .26, z0 + .8 + j * .3 + k * .15), (x0 - 1.6, VILLAGE_Y + .14 + k * .26, z0 + .8 + j * .3 + k * .15), .13, .13, rng.choice(['8a6a4c', '9b7150', '7d6249']), 6)
    solid(x0 - 1.15, z0 + 1.7, .55, 1.1, False, VILLAGE_Y + 1.2)
    m.stack(x1 + .6, VILLAGE_Y, z1 - 1.0, [(0, .4, .4), (.9, .42, .42), (.95, .38, .38)], ['6b5440', '7a5c40'], 10)
    solid(x1 + .6, z1 - 1.0, .45, .45, True, VILLAGE_Y + 1)
    dx_, dz_ = cx - 1.0, z0 - 2.5
    # Tilt the hull with the bank, bedding only its rim into the uneven grass.
    bank = H(dx_, dz_)
    rise_x = (H(dx_ + 1.7, dz_) - H(dx_ - 1.7, dz_)) / 3.4
    rise_z = (H(dx_, dz_ + .55) - H(dx_, dz_ - .55)) / 1.1
    rings = []
    for height, rx, rz in [(0, 1.7, .55), (.45, 1.8, .7), (.55, 1.5, .5)]:
        ring = []
        for i in range(12):
            u, v = rx * cos(pi * i / 6), rz * sin(pi * i / 6)
            x, z = dx_ + u, dz_ + v
            y = bank + height + rise_x * u + rise_z * v if height else H(x, z) - .045
            ring.append((x, y, z))
        rings.append(ring)
    m.loft(rings, ['3f6b6a', '4b7a76', '3f6b6a'], .025)
    solid(dx_, dz_, 1.8, .7, False, max(y for ring in rings for _, y, _ in ring))
    # A washing line from the shack to a pole.
    m.limb((x0 - 2.5, VILLAGE_Y, z1 - 1.5), (x0 - 2.5, VILLAGE_Y + 2.1, z1 - 1.5), .05, .05, '6b4f3a', 5)
    solid(x0 - 2.5, z1 - 1.5, .1, .1, True)
    m.limb((x0 - 2.5, VILLAGE_Y + 2.05, z1 - 1.5), (x0, VILLAGE_Y + 2.1, z1 - 1.5), .01, .01, 'e9e2cf', 3)
    for k, c in enumerate(('d9c7a0', '3f6f8a', 'b8463c')):
        x = x0 - 2.1 + k * .7
        plate(x, VILLAGE_Y + 1.75, z1 - 1.5, .45, .55, c, .02)
        plate(x, VILLAGE_Y + 1.75, z1 - 1.5, .45, .55, c, .02, -1)


def lure_shop():
    x0, x1, z0, z1, top = shop('lures', -24.0, 36.0, 7.2, 6.0, 'a8473a', 'f3e6c8', '4f5d63', door_dx=.0, sign=('LURES', '2b3f47'), shutters='2f5d55', chimney_at=-25.8)
    awning(x0 + .3, x1 - .3, z1 + .02, VILLAGE_Y + 2.55, 'f3efe6', '3f6f8a')
    window_box(x0 + 1.6, VILLAGE_Y + .75, z1)
    window_box(x1 - 1.6, VILLAGE_Y + .75, z1)
    # A giant painted lure hanging from a bracket as the shop sign.
    bx, by, bz = x1 - .2, top - .2, z1 + .4
    m.limb((bx, by, bz - .3), (bx + 1.1, by, bz - .3), .04, .04, '2f3a3c', 4)
    m.limb((bx + .9, by, bz - .3), (bx + .9, by - .5, bz - .3), .01, .01, 'c9c9c0', 3)
    m.egg((bx + .9, by - .75, bz - .3), (.18, .26, .1), 'e8c35a', 8)
    m.egg((bx + .9, by - .75, bz - .2), (.1, .16, .05), 'b8463c', 6)
    m.egg((bx + .9, by - .6, bz - .2), (.04, .04, .03), '173e42', 5)
    for k in range(3):
        a = k * 2.1
        m.limb((bx + .9, by - 1.0, bz - .3), (bx + .9 + .08 * cos(a), by - 1.15, bz - .3 + .08 * sin(a)), .012, .008, 'c9c9c0', 3)


def fish_house():
    """An open-fronted fish house: the scaling and filleting bench under a canopy, the fish buyer at a counter on ice."""
    cx, zf, w, d = -9.5, 36.0, 9.0, 5.6
    x0, x1 = cx - w / 2, cx + w / 2
    z1, z0 = zf, zf - d
    base, top = VILLAGE_Y, VILLAGE_Y + 2.9
    clapboard(x0, x1, z0, z0 + .3, base, top, 'c9d3cf')
    clapboard(x0, x0 + .3, z0, z1, base, top, 'c9d3cf')
    clapboard(x1 - .3, x1, z0, z1, base, top, 'c9d3cf')
    solid(cx, z0 + .15, w / 2, .3, False, top)
    solid(x0 + .15, (z0 + z1) / 2, .3, d / 2, False, top)
    solid(x1 - .15, (z0 + z1) / 2, .3, d / 2, False, top)
    # Concrete floor, a drain channel, posts and the canopy reaching out over the boardwalk.
    box((cx, base + .03, (z0 + z1) / 2 + .6), (w, .06, d + 1.2), 'b3b0a6', .01)
    box((cx, base + .065, z1 - .6), (w - .8, .01, .14), '7d7a72', 0)
    ridge, zm = roof(x0, x1, z0, z1, top, d * .38, '6f8f8a', sheets=True)
    gable_ends(x0, x1, z0, z1, top, ridge, 'c9d3cf')
    awning(x0, x1, z1 + .4, top - .05, 'f3efe6', '5f8f8a', 1.6)
    for x in (x0 + .2, x1 - .2):
        m.limb((x, base, z1 + 1.9), (x, top - .55, z1 + 1.9), .07, .07, 'e9e2cf', 5)
        solid(x, z1 + 1.9, .1, .1, True, top)
    box((cx, top - .3, z1 + .45), (3.4, .6, .08), '2b3f47')
    box((cx, top - .3, z1 + .41), (3.55, .72, .04), 'f3efe6')
    spots['fishhouse_sign'] = [cx, round(top - .3, 3), round(z1 + .5, 3)]
    # The bench on the left: a thick chopping board on a steel-legged table, a bucket and a hose.
    bx, bz = cx - 2.2, z0 + 1.6
    for dx in (-.85, .85):
        for dz in (-.35, .35):
            m.limb((bx + dx, base, bz + dz), (bx + dx, base + .92, bz + dz), .035, .035, 'a9b0b2', 4)
    box((bx, base + .95, bz), (1.95, .07, .9), 'c9cdd0')
    box((bx, base + .99, bz), (1.5, .06, .62), 'd9b98a')
    spots['board'] = [round(bx, 3), round(base + 1.02, 3), round(bz, 3)]
    spots['bench'] = [round(bx, 3), base, round(bz + 1.35, 3)]
    m.stack(bx + 1.3, base, bz + .2, [(0, .17, .17), (.38, .21, .21)], ['8fa3a8', '9fb3b8'], 8)
    solid(bx, bz, 1.0, .5, False, base + 1)
    # Hooks and a rack of knives on the wall, a scale for weighing fish.
    box((bx, base + 1.9, z0 + .33), (1.4, .1, .05), '6b4f3a')
    for k in range(5):
        m.limb((bx - .5 + k * .25, base + 1.9, z0 + .36), (bx - .5 + k * .25, base + 1.55, z0 + .38), .012, .012, 'c9cdd0', 3)
    # The buyer's counter on the right, fish laid out on ice in a tray.
    cx2, cz2 = cx + 2.3, z0 + 1.6
    box((cx2, base + .5, cz2), (2.4, 1.0, .8), '5f8f8a')
    box((cx2, base + 1.03, cz2), (2.5, .06, .9), 'e9e2cf')
    box((cx2, base + 1.1, cz2 + .05), (2.1, .08, .6), 'dfeef0')
    for k in range(6):
        m.egg((cx2 - .8 + k * .32, base + 1.18, cz2 + .05 + .1 * sin(k)), (.14, .05, .05), rng.choice(['9fb3b8', 'c9a07a', 'b8463c', '8aa0b0']), 6)
    solid(cx2, cz2, 1.25, .45, False, base + 1.1)
    spots['buyer'] = [round(cx2, 3), base, round(cz2 - .9, 3)]
    spots['buyer_front'] = [round(cx2, 3), base, round(cz2 + 1.3, 3)]
    # Ice chests and fish boxes stacked by the wall.
    for k in range(3):
        box((x1 - .9, base + .2 + k * .32, z1 - 1.2), (.9, .3, .6), ['3f6f8a', 'e9e2cf', '3f6f8a'][k])
    solid(x1 - .9, z1 - 1.2, .5, .35, False, base + 1)


def clothes_shop():
    x0, x1, z0, z1, top = shop('clothes', 6.5, 36.0, 7.0, 6.0, 'e8d9b5', '3f6b6a', '9c5a47', door_dx=.0, sign=('CLOTHES', '3f6b6a'), shutters='3f6b6a', chimney_at=8.6)
    awning(x0 + .3, x1 - .3, z1 + .02, VILLAGE_Y + 2.55, 'f3efe6', 'b8463c')
    # A mannequin in the window and a hat stand by the door.
    for sx in (x0 + 1.6, x1 - 1.6):
        m.stack(sx, VILLAGE_Y + .3, z1 - .4, [(0, .2, .2), (.05, .05, .05), (.6, .05, .05)], ['6b4f3a', '6b4f3a'], 6)
    hx = x1 + .6
    m.limb((hx, VILLAGE_Y, z1 + .5), (hx, VILLAGE_Y + 1.6, z1 + .5), .04, .04, '6b4f3a', 5)
    m.stack(hx, VILLAGE_Y + 1.55, z1 + .5, [(0, .3, .3), (.04, .3, .3), (.05, .16, .16), (.2, .14, .14)], ['e2c27a', 'e2c27a', 'd9b56a'], 10)
    m.stack(hx, VILLAGE_Y + 1.2, z1 + .5, [(0, .22, .22), (.03, .22, .22), (.04, .14, .14), (.16, .12, .12)], ['3f6f8a', '3f6f8a', '35607a'], 10)
    solid(hx, z1 + .5, .3, .3, True)
    window_box(x0 + 1.6, VILLAGE_Y + .75, z1)
    window_box(x1 - 1.6, VILLAGE_Y + .75, z1)


def pet_shop():
    x0, x1, z0, z1, top = shop('pets', 19.5, 36.0, 7.0, 6.0, 'a9c7b8', 'f3efe6', '7a5c40', door_dx=.0, sign=('PETS', '7a5c40'), shutters='c47450', chimney_at=17.4)
    awning(x0 + .3, x1 - .3, z1 + .02, VILLAGE_Y + 2.55, 'f3efe6', 'e8a33a')
    # A water bowl and a kennel outside, a bird cage hanging by the door.
    kx, kz = x1 + 1.0, z1 - 1.2
    box((kx, VILLAGE_Y + .4, kz), (.9, .8, 1.0), 'b8463c')
    quad([(kx - .55, VILLAGE_Y + .8, kz - .55), (kx + .55, VILLAGE_Y + .8, kz - .55), (kx + .55, VILLAGE_Y + 1.15, kz), (kx - .55, VILLAGE_Y + 1.15, kz)], '6b4f3a', (0, 1, -1))
    quad([(kx - .55, VILLAGE_Y + .8, kz + .55), (kx + .55, VILLAGE_Y + .8, kz + .55), (kx + .55, VILLAGE_Y + 1.15, kz), (kx - .55, VILLAGE_Y + 1.15, kz)], '6b4f3a', (0, 1, 1))
    plate(kx - .47, VILLAGE_Y + .35, kz, .01, .01, '2a2420')
    side_plate(kx - .46, VILLAGE_Y + .32, kz, .45, .5, '2a2420', -1, 0)
    solid(kx, kz, .5, .55, False, VILLAGE_Y + 1.2)
    m.stack(kx - .4, VILLAGE_Y, kz + 1.0, [(0, .16, .16), (.08, .2, .2)], ['3f6f8a', '3f6f8a'], 10)
    cx_, cy_, cz_ = x0 + .2, VILLAGE_Y + 2.2, z1 + .5
    m.limb((cx_, top - .2, z1 + .1), (cx_, top - .2, cz_), .03, .03, '2f3a3c', 4)
    m.limb((cx_, top - .2, cz_), (cx_, cy_ + .55, cz_), .01, .01, 'c9a24f', 3)
    for k in range(8):
        a = k * pi / 4
        m.limb((cx_ + .22 * cos(a), cy_, cz_ + .22 * sin(a)), (cx_ + .05 * cos(a), cy_ + .55, cz_ + .05 * sin(a)), .008, .008, 'c9a24f', 3)
    m.stack(cx_, cy_, cz_, [(0, .23, .23), (.03, .23, .23)], ['c9a24f'], 10)
    m.egg((cx_, cy_ + .2, cz_), (.07, .1, .06), '4fae6a', 6)
    m.egg((cx_, cy_ + .28, cz_ + .04), (.05, .05, .05), 'e8c35a', 5)
    window_box(x0 + 1.6, VILLAGE_Y + .75, z1)
    window_box(x1 - 1.6, VILLAGE_Y + .75, z1)


def boat_shop():
    """A tall boat shed: big doors standing half open on a boat inside, a person door, and the slipway beside it."""
    x0, x1, z0, z1, top = shop('boats', 35.5, 35.0, 12.0, 9.0, 'd9cfb7', '3f5f4a', '5c6e72', door_dx=-4.0, floors=1.55, sign=('BOATS', '3f5f4a'), sheets=True, front_windows=False)
    # The big doors: two leaves on a rail, one slid aside, showing the dark shed and a hull on its cradle.
    gx = 36.8
    box((gx, VILLAGE_Y + 1.9, z1 + .02), (4.6, 3.6, .04), '2a2420', 0)
    unseen(box, (gx - .4, VILLAGE_Y + 1.0, z1 - .2), (3.2, .8, .9), '3f6b6a', .02)
    unseen(box, (gx - .4, VILLAGE_Y + .45, z1 - .2), (2.6, .4, .4), '6b4f3a')
    # A frame round the opening and a sill along its foot (the random stream is put back after, so the trees stay put).
    saved = rng.getstate()
    for fx in (gx - 2.35, gx + 2.35):
        box((fx, VILLAGE_Y + 1.9, z1 + .025), (.16, 3.8, .04), 'efe6d2')
    box((gx, VILLAGE_Y + 3.78, z1 + .025), (4.86, .16, .04), 'efe6d2')
    box((gx, VILLAGE_Y + .04, z1 + .1), (4.7, .08, .2), '8f8a80')
    # In the gloom through the open half: a lantern on a hook (the doorway itself kept clear).
    bx, bz = gx + 1.15, z1 + .045
    m.limb((bx - .6, VILLAGE_Y + 3.6, bz + .05), (bx - .6, VILLAGE_Y + 3.15, bz + .05), .015, .015, '30373a', 4)
    m.stack(bx - .6, VILLAGE_Y + 2.8, bz + .12, [(0, .07, .07), (.05, .1, .1), (.3, .1, .1), (.36, .05, .05)], ['262b2e', 'f0d58f', '262b2e'], 6)
    rng.setstate(saved)
    for k in range(2):
        lx = gx - 1.15 + k * 4.6
        box((lx, VILLAGE_Y + 1.9, z1 + .1), (2.3, 3.7, .1), '3f5f4a')
        for j in range(8):
            plate(lx - 1.0 + j * .29, VILLAGE_Y + 1.9, z1 + .16, .24, 3.6, tint('3f5f4a', 1.05 + .05 * (j % 2)), .01)
        m.limb((lx - 1.1, VILLAGE_Y + 3.4, z1 + .2), (lx + 1.1, VILLAGE_Y + 1.0, z1 + .2), .04, .04, 'efe6d2', 4)
        m.limb((lx - 1.1, VILLAGE_Y + 1.0, z1 + .2), (lx + 1.1, VILLAGE_Y + 3.4, z1 + .2), .04, .04, 'efe6d2', 4)
    box((gx + 1.2, VILLAGE_Y + 3.85, z1 + .15), (7.4, .12, .12), '30373a')
    # Oars, a buoy and a stack of fenders against the wall; a painted hull on trestles outside.
    for k in range(3):
        m.limb((x0 - .3 - k * .2, VILLAGE_Y, z1 - 1.0 - k * .3), (x0 - .1 - k * .2, VILLAGE_Y + 2.6, z1 - 1.2 - k * .3), .04, .04, 'c9a77a', 4)
        box((x0 - .3 - k * .2, VILLAGE_Y + .3, z1 - 1.0 - k * .3), (.06, .5, .2), 'c9a77a')
    solid(x0 - .4, z1 - 1.3, .4, .6, False, VILLAGE_Y + 2.6)
    tx, tz = 27.0, 33.0
    for dx in (-1.0, 1.0):
        m.limb((tx + dx - .4, VILLAGE_Y, tz), (tx + dx, VILLAGE_Y + .7, tz), .05, .05, '6b4f3a', 4)
        m.limb((tx + dx + .4, VILLAGE_Y, tz), (tx + dx, VILLAGE_Y + .7, tz), .05, .05, '6b4f3a', 4)
    m.stack(tx, VILLAGE_Y + .65, tz, [(0, .0, .0), (.05, 1.7, .45), (.5, 1.9, .65), (.6, 1.85, .6)], ['b8463c', 'b8463c', 'f3efe6'], 12)
    solid(tx, tz, 1.9, .6, False, VILLAGE_Y + 1.3)
    # The slipway: a concrete ramp from the yard down into the bay, with timber rails.
    ramps.append([SLIP_X0, SLIP_Z0, SLIP_X1, SLIP_Z1, VILLAGE_Y, SLIP_Y1])
    n = 30
    for k in range(n):
        za, zb = lerp(SLIP_Z0, SLIP_Z1, k / n), lerp(SLIP_Z0, SLIP_Z1, (k + 1) / n)
        ya, yb = lerp(VILLAGE_Y, SLIP_Y1, k / n), lerp(VILLAGE_Y, SLIP_Y1, (k + 1) / n)
        c = tint('aaa59a', 1 + .04 * ((k * 5) % 3 - 1))
        quad([(SLIP_X0, ya + .03, za), (SLIP_X1, ya + .03, za), (SLIP_X1, yb + .03, zb), (SLIP_X0, yb + .03, zb)], c, (0, 1, 0), .01)
        for side, x in ((-1, SLIP_X0), (1, SLIP_X1)):
            quad([(x, ya + .03, za), (x, yb + .03, zb), (x, min(yb - .4, H(x, zb) - .3), zb), (x, min(ya - .4, H(x, za) - .3), za)], '8f8a80', (side, 0, 0), .01)
    for x in (SLIP_X0 + 1.2, SLIP_X1 - 1.2):
        m.limb((x, VILLAGE_Y + .1, SLIP_Z0), (x, SLIP_Y1 + .1, SLIP_Z1), .08, .08, '6f5a47', 5)
    spots['slip_top'] = [round((SLIP_X0 + SLIP_X1) / 2, 3), VILLAGE_Y, SLIP_Z0 + 1.0]
    spots['slip_water'] = [round((SLIP_X0 + SLIP_X1) / 2, 3), 0, 57.0]
    spots['truck_park'] = [55.5, VILLAGE_Y, 28.0]
    # A post with a winch at the slipway head.
    m.stack(SLIP_X1 + .6, VILLAGE_Y, SLIP_Z0 + .5, [(0, .3, .3), (.9, .26, .26)], ['3f5f4a', '3f5f4a'], 8)
    m.limb((SLIP_X1 + .3, VILLAGE_Y + .75, SLIP_Z0 + .5), (SLIP_X1 + .9, VILLAGE_Y + .75, SLIP_Z0 + .5), .16, .16, '30373a', 8)
    solid(SLIP_X1 + .6, SLIP_Z0 + .5, .35, .35, True, VILLAGE_Y + 1)


def village_greenery():
    # Low stone walls and planting round the village's back edge, a few people-sized trees in the yard.
    for x, z in ((-50, 28), (-36, 24), (-15, 26), (0, 25), (14, 26), (28, 24), (46, 26), (-56, 34), (62, 32)):
        args = (x, z, rng.uniform(.8, 1.2), rng.choice([None, 'f2efe6', 'd23a4a', 'b44a8a']))
        if (x, z) == (-50, 28):  # South bridge landing: leave the path clear.
            unseen(bush, *args)
            continue
        bush(*args)
        solid(x, z, .8, .8, True, VILLAGE_Y + .8)
    for x, z in ((-48, 24), (-30, 22), (20, 21), (54, 22), (-6, 21)):
        broadleaf(x, z, rng.uniform(4.2, 5.6))
    for k in range(60):
        x = rng.uniform(-56, 64)
        z = rng.uniform(16, 33)
        if path_dist(x, z) < 1.8 or near_building(x, z, 1.0):
            continue
        tuft(x, z)


def picket(x0, x1, z, y=VILLAGE_Y, color='efe6d2'):
    n = int((x1 - x0) / .16)
    for k in range(n + 1):
        x = x0 + (x1 - x0) * k / n
        plate(x, y + .38, z, .08, .76, color, .02)
        plate(x, y + .38, z, .08, .76, color, .02, -1)
        quad([(x - .04, y + .76, z), (x + .04, y + .76, z), (x, y + .84, z)], color, (0, 0, 1), 0)
    for yy in (.25, .58):
        box(((x0 + x1) / 2, y + yy, z - .03), (x1 - x0, .07, .04), tint(color, .9))
    solid((x0 + x1) / 2, z, (x1 - x0) / 2, .08, False, y + .8)


def lane_life():
    """The gravel lane between the shops and the boardwalk: fences and flower beds, a handcart, a pump, fish boxes."""
    y = VILLAGE_Y
    # Picket fences and beds between the shop fronts.
    # Where a footpath leaves the lane, the fence opens between two gateposts so the path runs on into the lane.
    gaps = []
    for p in PATHS:
        (ax, az), (bx, bz) = p[0], p[1]
        if min(az, bz) <= 34.6 <= max(az, bz):
            gaps.append(ax + (bx - ax) * (34.6 - az) / (bz - az))
    spans = []
    for x0, x1 in ((-37.8, -28.3), (-19.6, -14.6), (-4.4, 2.4), (11.0, 15.4), (24.0, 28.0)):
        cuts = [g for g in gaps if x0 < g < x1]
        edges = [x0] + [c for g in cuts for c in (g - 1.0, g + 1.0)] + [x1]
        for a, b in zip(edges[::2], edges[1::2]):
            if b - a > .5: spans.append((a, b))
        for g in cuts:
            for gx in (g - 1.0, g + 1.0):
                box((gx, y + .5, 34.6), (.16, 1.0, .16), 'e2d8c2')
                box((gx, y + 1.02, 34.6), (.22, .06, .22), 'cfc4ad')
    for x0, x1 in spans:
        picket(x0, x1, 34.6)
        for k in range(int((x1 - x0) / .6)):
            m.egg((x0 + .3 + k * .6, y + .16, 35.1), (.22, .16, .2), '5f8a45', 5)
            m.egg((x0 + .3 + k * .6, y + .3, 35.1), (.07, .06, .07), rng.choice(['d23a4a', 'f2efe6', 'e8a33a', 'b44a8a', '8fa8e0']), 4)
        solid((x0 + x1) / 2, 35.1, (x1 - x0) / 2, .3, False, y + .4)
    # A handcart loaded with fish boxes, its handles down on the gravel.
    cx, cz = -16.0, 39.2
    for side in (-1, 1):
        m.stack(cx - .4, y + .42, cz + side * .62, [(-.04, .0, .0)], ['30373a'], 8)
        for j in range(10):
            a, b = 2 * pi * j / 10, 2 * pi * (j + 1) / 10
            m.limb((cx - .4 + .42 * cos(a), y + .42 + .42 * sin(a), cz + side * .62), (cx - .4 + .42 * cos(b), y + .42 + .42 * sin(b), cz + side * .62), .04, .04, '5a4535', 4)
        m.limb((cx - .4, y + .42, cz + side * .62), (cx - .4, y + .42, cz), .02, .02, '5a4535', 3)
        m.limb((cx + .5, y + .7, cz + side * .45), (cx + 1.7, y + .05, cz + side * .45), .04, .04, '7a5c40', 4)
    box((cx, y + .75, cz), (1.6, .1, 1.1), '8a6448')
    for k in range(3):
        box((cx - .4 + (k % 2) * .8, y + .95 + (k // 2) * .3, cz), (.75, .3, .95), ['3f6f8a', 'e9e2cf', '3f6f8a'][k])
    solid(cx + .3, cz, 1.3, .7, False, y + 1.2)
    # A green iron water pump with a bucket.
    px, pz = 13.2, 38.0
    m.stack(px, y, pz, [(0, .22, .22), (.15, .16, .16), (1.2, .14, .14), (1.3, .2, .2)], ['3f5f4a', '3f5f4a', '3f5f4a'], 8)
    m.limb((px, y + 1.25, pz), (px + .55, y + 1.45, pz), .03, .03, '3f5f4a', 4)
    m.limb((px, y + .95, pz), (px, y + .95, pz + .3), .05, .04, '3f5f4a', 5)
    m.stack(px, y, pz + .45, [(0, .15, .15), (.3, .19, .19)], ['8fa3a8', '9fb3b8'], 8)
    solid(px, pz + .2, .35, .45, False, y + 1.3)
    # A bait stand outside the lure shop.
    sx, sz = -28.6, 38.6
    box((sx, y + .45, sz), (1.4, .9, .7), '2f5d55')
    box((sx, y + .92, sz), (1.5, .06, .8), 'efe6d2')
    for k in range(3):
        m.stack(sx - .45 + k * .45, y + .95, sz, [(0, .14, .14), (.18, .14, .14), (.2, .1, .1)], [rng.choice(['b8463c', '3f6f8a', 'e8c35a']), 'c9c9c0'], 8)
    solid(sx, sz, .75, .4, False, y + 1)
    # Lamps along the lane.
    for x in (-36.0, -17.0, 2.0, 15.2, 28.5):
        lamp_post(x, 37.0, y)
    # A bicycle leaning on the clothing shop, a cat's dish on the pet shop step.
    bx, bz = 2.6, 36.6
    for dx in (-.55, .55):
        for j in range(12):
            a, b = 2 * pi * j / 12, 2 * pi * (j + 1) / 12
            m.limb((bx + dx + .32 * cos(a), y + .32 + .32 * sin(a), bz), (bx + dx + .32 * cos(b), y + .32 + .32 * sin(b), bz), .02, .02, '2f3a3c', 3)
    m.limb((bx - .55, y + .32, bz), (bx, y + .75, bz), .025, .025, '3f6f8a', 4)
    m.limb((bx, y + .75, bz), (bx + .55, y + .32, bz), .025, .025, '3f6f8a', 4)
    m.limb((bx, y + .75, bz), (bx - .1, y + .3, bz), .025, .025, '3f6f8a', 4)
    m.limb((bx + .45, y + .95, bz - .2), (bx + .45, y + .95, bz + .2), .02, .02, '2f3a3c', 3)
    m.limb((bx - .1, y + .85, bz), (bx - .1, y + .3, bz), .02, .02, '3f6f8a', 3)
    box((bx - .12, y + .9, bz), (.22, .05, .1), '5a4535')
    box((bx + .55, y + .68, bz), (.3, .2, .25), 'c9a77a')
    solid(bx, bz, .9, .25, False, y + 1)


BUILDINGS = [(-42.0, 28.3, 3.6, 3.1), (-24.0, 33.0, 4.0, 3.4), (-9.5, 33.2, 5.0, 3.2), (6.5, 33.0, 3.9, 3.4), (19.5, 33.0, 3.9, 3.4), (35.5, 30.5, 6.4, 4.9), (-42.0, 22.5, 2.4, 1.3), (27.0, 33.0, 2.2, 1.0)]


def on_deck(x, z, pad=1.0):
    for d in decks:
        if d[0] - pad < x < d[2] + pad and d[1] - pad < z < d[3] + pad:
            return True
    return SLIP_X0 - pad < x < SLIP_X1 + pad and SLIP_Z0 - pad < z < SLIP_Z1 + pad


def near_building(x, z, pad):
    if hypot(x - POND[0], z - POND[1]) < POND[2] + 1.5 + pad:
        return True
    for bx, bz, hx, hz in BUILDINGS:
        if abs(x - bx) < hx + pad and abs(z - bz) < hz + pad:
            return True
    return x > 47 and x < 63 and z > 25 and z < 40


# ---------------------------------------------------------------- the creek
# Pond and stream share one mesh and the ocean material. Keep the old number
# of colour samples so the seeded scenery downstream of this build stays put.
fresh = Model()
OUTLET_HALF = 3.4

def creek():
    """Water running down the creek bed: a ribbon that never climbs, a few stones, reeds and two footbridges."""
    samples = []
    run = 0.0
    for a, b in zip(CREEK, CREEK[1:]):
        length = hypot(b[0] - a[0], b[1] - a[1])
        n = max(1, int(length / 1.0))
        for k in range(n):
            t = k / n
            samples.append((lerp(a[0], b[0], t), lerp(a[1], b[1], t), (b[0] - a[0]) / length, (b[1] - a[1]) / length, run + t * length))
        run += length
    level = 99.0
    rows = []
    for x, z, dx, dz, where in samples:
        bed = H(x, z, stream_grade)
        if bed < -.2:
            break
        level = min(level, lerp(POND_LEVEL, bed + .32, ss(0, 2.4, where)))
        # Extend the edges into the banks so the terrain shapes the shoreline.
        width = lerp(OUTLET_HALF, 2.3, ss(0, 15, where)) + .75 * ss(49, 56, -x)
        turn = ss(0, 6, where)
        nx_, nz_ = lerp(-1., -dz, turn), dx * turn
        rows.append(((x + nx_ * width, level, z + nz_ * width), (x - nx_ * width, level, z - nz_ * width)))
    for k, (a, b) in enumerate(zip(rows, rows[1:])):
        c = rng.choice(['6fb2b6', '79bcbd', '68aaae']) if k % 5 else 'a7d7cf'
        fresh.polygon([a[0], a[1], b[1], b[0]], c, (0, 1, 0), .02)
    # Ease down through sea level, ending below the lowest trough.
    state = rng.getstate()
    for x,z,y,w in [(-56,26,.10,3.1),(-57,26.5,.025,3.2),(-58,27,-.10,3.3)]:
        a=rows[-1]
        b=((x-.447*w,y,z-.894*w),(x+.447*w,y,z+.894*w))
        fresh.polygon([a[0],a[1],b[1],b[0]], '68aaae', (0,1,0))
        rows.append(b)
    rng.setstate(state)
    for left, right in rows:
        stream_sections.append([round((left[0]+right[0])/2, 3), round((left[2]+right[2])/2, 3), round(left[1], 3)])
    for k in range(40):
        i = rng.randrange(len(samples) - 4)
        x, z, dx, dz, where = samples[i]
        side = rng.choice((-1, 1)) * rng.uniform(1.4, 2.6)
        px, pz = x - dz * side, z + dx * side
        if H(px, pz) > .3:
            if rng.random() < .5:
                boulder(px, pz, rng.uniform(.18, .38), block=False)
            else:
                for j in range(4):
                    m.limb((px + j * .08, H(px, pz), pz), (px + j * .08 + .05, H(px, pz) + rng.uniform(.7, 1.1), pz + .03), .02, .008, rng.choice(['6f8f4a', '83974e', '9aaa5a']), 3)
    # Footbridges where the paths cross.
    for bxz in BRIDGES:
        d, where = line_dist(bxz[0], bxz[1], CREEK)
        best = min(range(len(samples)), key=lambda i: hypot(samples[i][0] - bxz[0], samples[i][1] - bxz[1]))
        x, z, dx, dz, _ = samples[best]
        nx_, nz_ = -dz, dx
        half = 3.0
        ya = max(H(x + nx_ * half, z + nz_ * half), H(x - nx_ * half, z - nz_ * half)) + .05
        # The deck is one run of planks: arched over the water, then sloping down each end to rest on the bank,
        # carried on two beams and set on a stone footing at each bank, so nothing hangs in the air.
        def deck_y(t):
            if abs(t) <= 1:
                return ya + .25 * (1 - t * t)
            ground = H(x + nx_ * half * t, z + nz_ * half * t) + .06
            return lerp(ya, ground, min(1.0, (abs(t) - 1) / .4))
        steps = 16
        for k in range(steps):
            t0 = -1.4 + 2.8 * k / steps
            t1 = -1.4 + 2.8 * (k + 1) / steps
            ta, tb = t0 + .01, t1 - .01
            pa = (x + nx_ * half * ta, z + nz_ * half * ta)
            pb = (x + nx_ * half * tb, z + nz_ * half * tb)
            ya_, yb_ = deck_y(ta), deck_y(tb)
            color = rng.choice(PLANKS)
            m.polygon([(pa[0] - dx * .8, ya_, pa[1] - dz * .8), (pb[0] - dx * .8, yb_, pb[1] - dz * .8),
                       (pb[0] + dx * .8, yb_, pb[1] + dz * .8), (pa[0] + dx * .8, ya_, pa[1] + dz * .8)], color, (0, 1, 0), .03)
            # The planks' front edges, so the deck has thickness.
            for side in (-1, 1):
                m.polygon([(pa[0] + dx * .8 * side, ya_, pa[1] + dz * .8 * side), (pb[0] + dx * .8 * side, yb_, pb[1] + dz * .8 * side),
                           (pb[0] + dx * .8 * side, yb_ - .09, pb[1] + dz * .8 * side), (pa[0] + dx * .8 * side, ya_ - .09, pa[1] + dz * .8 * side)],
                          tint(color, .8), (dx * side, 0, dz * side), .02)
        for side in (-1, 1):
            pts = []
            for k in range(15):
                t = -1.4 + 2.8 * k / 14
                pts.append((x + nx_ * half * t + dx * side * .55, deck_y(t) - .14, z + nz_ * half * t + dz * side * .55))
            for p, q in zip(pts, pts[1:]):
                m.limb(p, q, .07, .07, '5e4632', 5)
        # Stone footings under the deck where it meets each bank, their tops kept under the planks all the way across
        # (the deck slopes down there, so a footing as high as the arch's foot poked up through it).
        for t in (-1.0, 1.0):
            fx, fz = x + nx_ * half * t, z + nz_ * half * t
            g = H(fx, fz)
            top = min(deck_y(t * (1 + .55 / half)), deck_y(t * (1 - .55 / half))) - .16
            if top > g - .1:
                box((fx, (g - .4 + top) / 2, fz), (1.1, top - g + .4, 1.9), 'a39b8c')
        for side in (-1, 1):
            pts = []
            for k in range(5):
                t = -1 + 2 * k / 4
                px, pz = x + nx_ * half * t + dx * side * .85, z + nz_ * half * t + dz * side * .85
                y = deck_y(t)
                ground = min(H(px, pz), y - .3)
                m.limb((px, ground - .2, pz), (px, y + .85, pz), .05, .05, '6b4f3a', 5)
                pts.append((px, y + .85, pz))
            for a_, b_ in zip(pts, pts[1:]):
                m.limb(a_, b_, .04, .04, '8a6a4c', 4)
        spots['bridge_%d' % len([k for k in spots if k.startswith('bridge')])] = [round(x, 3), round(ya, 3), round(z, 3)]
        BRIDGE_DECKS.append([round(x, 3), round(ya, 3), round(z, 3), round(nx_, 4), round(nz_, 4)])


def pond():
    """The pond's still water, lily pads, reeds round its shore and a flat stone to fish from."""
    px, pz, r = POND
    n = 28
    # The straight final chord is exactly the first edge of the creek.
    angle = atan2(OUTLET_HALF, r)
    rim = [(px - OUTLET_HALF, POND_LEVEL, pz + r)]
    for k in range(1, n - 1):
        a = pi/2 + angle + (2*pi - 2*angle) * k / (n - 1)
        rim.append((px + (r+1.)*cos(a), POND_LEVEL, pz + (r+1.)*sin(a)))
    rim.append((px + OUTLET_HALF, POND_LEVEL, pz + r))
    for k in range(n):
        fresh.polygon([(px, POND_LEVEL, pz), rim[(k + 1) % n], rim[k]], rng.choice(['5f9fa4', '64a6aa', '5a9a9f']), (0, 1, 0), .02)
    fresh.save('inland_water')
    for k in range(9):
        a = rng.uniform(0, 2 * pi)
        d = rng.uniform(1.0, r - .6)
        lx, lz = px + d * cos(a), pz + d * sin(a)
        m.stack(lx, POND_LEVEL + .01, lz, [(0, .32, .32), (.01, .32, .32)], ['6f9a4f'], 9, .05, a)
        if k % 3 == 0:
            m.egg((lx + .1, POND_LEVEL + .06, lz), (.07, .05, .07), rng.choice(['f2efe6', 'f0b8c8']), 6)
    for k in range(70):
        a = 2 * pi * k / 70 + rng.uniform(-.03, .03)
        if abs(((a - atan2(POND_JOIN[1] - pz, POND_JOIN[0] - px) + pi) % (2 * pi)) - pi) < .7:
            continue
        d = r + rng.uniform(.6, 1.5)
        rx, rz = px + d * cos(a), pz + d * sin(a)
        if rng.random() < .55:
            y = H(rx, rz)
            for j in range(3):
                m.limb((rx + j * .07, y - .05, rz), (rx + j * .07 + .04, y + rng.uniform(.6, 1.1), rz + .03), .02, .008, rng.choice(['6f8f4a', '83974e', '9aaa5a']), 3)
            if rng.random() < .25:
                m.egg((rx + .05, y + 1.0, rz), (.035, .11, .035), '6b4a30', 5)
    spots['pond'] = [round(px, 3), round(POND_LEVEL, 3), round(pz, 3)]


# ---------------------------------------------------------------- the woods, meadows, beach, cliffs and the point
def woods():
    count = 0
    for gx in range(int(X0), int(-X0), 3):
        for gz in range(int(Z0), int(-Z0), 3):
            x = gx + rng.uniform(-1.3, 1.3)
            z = gz + rng.uniform(-1.3, 1.3)
            s, th = inland(x, z)
            if s < 3:
                continue
            f = forest(x, z)
            pd = path_dist(x, z)
            cd = line_dist(x, z, CREEK)[0]
            y = H(x, z)
            if pd < 2.4 or cd < 2.8 or near_building(x, z, 2.5) or village_weight(x, z) > .3 or in_cave(x, z, 3) or on_deck(x, z, 2):
                continue
            harbour, beach, cliff, rocky, plain = zones(th)
            if cliff > .3 and s < 5:
                continue
            slope = abs(H(x + 1, z) - H(x - 1, z)) + abs(H(x, z + 1) - H(x, z - 1))
            if slope > 2.2:
                continue
            r = rng.random()
            if r < f * .62:
                pine(x, z, rng.uniform(4.2, 8.8))
                count += 1
                if rng.random() < .3:
                    tuft(x + rng.uniform(-1, 1), z + rng.uniform(-1, 1), rng.choice(['5f7d3f', '6f8f4a']), 1.2)
            elif r < f * .62 + .05 * (1 - f) and y > 1.6 and beach < .5:
                broadleaf(x, z, rng.uniform(3.5, 5.5))
            elif r < f * .7 + .1:
                if y > 1.0 and beach < .6:
                    bush(x, z, rng.uniform(.6, 1.1), rng.choice([None, None, 'f2efe6', 'e8a33a', 'b44a8a']))
            elif r < .55 and y > .9:
                for k in range(rng.randrange(1, 4)):
                    tuft(x + rng.uniform(-1.2, 1.2), z + rng.uniform(-1.2, 1.2))
            elif r < .62 and y > 1.4 and f < .4:
                flower(x, z, rng.choice(['f2efe6', 'f2c94c', 'b44a8a', 'd23a4a', '8fa8e0']))
            elif r < .64 and y > 1.0:
                boulder(x, z, rng.uniform(.3, .9))
    # Mushrooms, fallen logs and ferns under the pines.
    for k in range(40):
        x, z = rng.uniform(-50, 50), rng.uniform(-50, 5)
        if forest(x, z) < .5 or path_dist(x, z) < 2 or line_dist(x, z, CREEK)[0] < 3:
            continue
        if k % 3 == 0:
            length, angle = rng.uniform(2.2, 3.6), rng.uniform(0, pi)
            ex, ez = cos(angle) * length / 2, sin(angle) * length / 2
            # Only on gentle ground, clear of the paths: a log's ends must sit on the ground, not stick out of a slope.
            if abs(H(x + ex, z + ez) - H(x - ex, z - ez)) > .45 or path_dist(x + ex, z + ez) < 2.5 or path_dist(x - ex, z - ez) < 2.5:
                continue
            if log(x, z, length, angle):
                solid(x, z, 1.2, 1.2, True, H(x, z) + .3)
        else:
            y = H(x, z)
            for j in range(3):
                px, pz = x + rng.uniform(-.4, .4), z + rng.uniform(-.4, .4)
                m.limb((px, y, pz), (px, y + .14, pz), .025, .02, 'efe6d2', 4)
                m.egg((px, y + .16, pz), (.08, .045, .08), rng.choice(['b8463c', 'c9a07a']), 6)
    return count


def beach():
    """Driftwood, shells and pebbles along the tide line, a pair of deck chairs and an upturned rowing boat."""
    for k in range(260):
        th = rng.uniform(140, 222) * pi / 180
        r = coast_radius(th * 180 / pi) - rng.uniform(1.5, 12)
        x, z = CENTER[0] + r * cos(th), CENTER[1] + r * sin(th)
        y = H(x, z)
        if y < .25 or line_dist(x, z, CREEK)[0] < 3:
            continue
        roll = rng.random()
        if roll < .5:
            m.egg((x, y + .02, z), (.06, .03, .05), rng.choice(['f3efe6', 'e8c9b0', 'd9b38c', 'f0d8d0', 'c9d6d8']), 5)
        elif roll < .7:
            m.egg((x, y + .03, z), (.12, .06, .1), rng.choice(['9f9287', 'b5a99a', '8f857b']), 5)
        elif roll < .8 and y > .9:
            tuft(x, z, rng.choice(['c8c07a', 'b8b070', 'd0c486']), 1.4)
    for k in range(9):
        th = (150 + k * 8.5) * pi / 180
        r = coast_radius(th * 180 / pi) - rng.uniform(3.5, 6)
        x, z = CENTER[0] + r * cos(th), CENTER[1] + r * sin(th)
        if line_dist(x, z, CREEK)[0] < 4:
            continue
        y = H(x, z) + .1
        a = rng.uniform(0, pi)
        L = rng.uniform(1.6, 3.2)
        m.limb((x - cos(a) * L / 2, y, z - sin(a) * L / 2), (x + cos(a) * L / 2, y + .05, z + sin(a) * L / 2), .12, .07, rng.choice(['c9b8a0', 'bfae96', 'd2c3ab']), 6)
        m.limb((x, y, z), (x + cos(a + 1.2) * .8, y + .25, z + sin(a + 1.2) * .8), .05, .03, 'c9b8a0', 5)
    # Deck chairs under a striped umbrella, facing the sea; a rowing boat upturned on the sand.
    th = 196 * pi / 180
    r = coast_radius(196) - 9
    ux, uz = CENTER[0] + r * cos(th), CENTER[1] + r * sin(th)
    uy = H(ux, uz)
    m.limb((ux, uy - .3, uz), (ux, uy + 2.4, uz), .04, .04, 'efe6d2', 4)
    for k in range(10):
        a, b = 2 * pi * k / 10, 2 * pi * (k + 1) / 10
        quad([(ux, uy + 2.6, uz), (ux + 1.6 * cos(a), uy + 1.95, uz + 1.6 * sin(a)), (ux + 1.6 * cos(b), uy + 1.95, uz + 1.6 * sin(b))], 'e85a3a' if k % 2 else 'f3efe6', (0, 1, 0), .01)
    solid(ux, uz, .15, .15, True)
    for side in (-1, 1):
        cx, cz = ux - 1.0, uz + side * .8
        cy = H(cx, cz)
        for dz in (-.28, .28):
            m.limb((cx + .45, cy, cz + dz), (cx - .4, cy + .85, cz + dz), .03, .03, 'c9a77a', 4)
            m.limb((cx - .45, cy, cz + dz), (cx + .2, cy + .4, cz + dz), .03, .03, 'c9a77a', 4)
        quad([(cx + .4, cy + .3, cz - .27), (cx + .4, cy + .3, cz + .27), (cx - .38, cy + .82, cz + .27), (cx - .38, cy + .82, cz - .27)], '3f6f8a' if side < 0 else 'e8c35a', (1, 1, 0), .01)
        solid(cx, cz, .45, .35, False, cy + .8)
    spots['beach'] = [round(ux - 3, 3), round(H(ux - 3, uz), 3), round(uz, 3)]
    th = 172 * pi / 180
    r = coast_radius(172) - 7
    bx, bz = CENTER[0] + r * cos(th), CENTER[1] + r * sin(th)
    by = H(bx, bz)
    m.stack(bx, by, bz, [(0, .55, 1.6), (.4, .7, 1.75), (.5, .5, 1.4)], ['f3efe6', '3f6f8a', '3f6f8a'], 12)
    solid(bx, bz, .7, 1.7, False, by + .5)
    # A sandcastle with a little flag.
    sx, sz = bx + 3.0, bz - 2.0
    sy = H(sx, sz)
    m.stack(sx, sy, sz, [(0, .5, .5), (.3, .42, .42), (.32, .3, .3), (.55, .26, .26)], ['d9c08a', 'dcc490', 'd9c08a'], 8)
    for k in range(4):
        a = k * pi / 2 + .4
        m.stack(sx + .45 * cos(a), sy, sz + .45 * sin(a), [(0, .14, .14), (.38, .12, .12), (.42, .0, .0)], ['d9c08a', 'd9c08a'], 6)
    m.limb((sx, sy + .55, sz), (sx, sy + 1.0, sz), .01, .01, '6b4f3a', 3)
    quad([(sx, sy + 1.0, sz), (sx + .22, sy + .92, sz), (sx, sy + .84, sz)], 'e85a3a', (0, 0, 1), 0)


def cliffs():
    """Rocks at the cliff foot, the lookout on top with a bench, a fence and a cairn, and the sea cave."""
    for k in range(70):
        th = rng.uniform(238, 306)
        r = coast_radius(th) + rng.uniform(-.2, 3.0)
        x, z = CENTER[0] + r * cos(th * pi / 180), CENTER[1] + r * sin(th * pi / 180)
        if in_cave(x, z, 1.5):
            continue
        y = min(H(x, z), -.3)
        crag(x, z, rng.uniform(.7, 1.9), rng.uniform(.7, 1.6), rng.uniform(.8, 2.6), y)
    for k in range(70):
        th = rng.uniform(240, 304)
        r = coast_radius(th) + rng.uniform(.1, .6)
        x, z = CENTER[0] + r * cos(th * pi / 180), CENTER[1] + r * sin(th * pi / 180)
        if in_cave(x, z, 2.5):
            continue
        top = H(CENTER[0] + (r - 2.5) * cos(th * pi / 180), CENTER[1] + (r - 2.5) * sin(th * pi / 180))
        y = rng.uniform(-1.0, top - 1.2)
        m.egg((x, y, z), (rng.uniform(.7, 1.4), rng.uniform(.6, 1.2), rng.uniform(.7, 1.3)), tint(rng.choice(CLIFF), rng.uniform(.85, 1.02)), 6)
        if rng.random() < .25 and y > 1:
            for j in range(3):
                tuft(x + rng.uniform(-.4, .4), z + rng.uniform(-.4, .4), rng.choice(['8fa35a', 'a6b35f']), .8)
    # The lookout at the end of the path.
    lx, lz = PATHS[0][-1]
    ly = H(lx, lz)
    bench(lx + 1.5, lz - .4, ly, .2)
    spots['lookout'] = [lx, round(ly, 3), lz]
    for k in range(5):
        y = H(lx - 2.2, lz + .8)
        m.egg((lx - 2.2, y + .2 + k * .32, lz + .8), (.5 - k * .08, .2, .45 - k * .07), rng.choice(['9f9287', 'b5a99a', '8f857b']), 7)
    solid(lx - 2.2, lz + .8, .55, .55, True)
    # A post-and-rail fence along the cliff edge near the lookout and round the ground over the cave.
    for th0, th1 in ((262, 300),):
        prev = None
        for k in range(40):
            th = lerp(th0, th1, k / 39)
            r = coast_radius(th) - 2.4
            x, z = CENTER[0] + r * cos(th * pi / 180), CENTER[1] + r * sin(th * pi / 180)
            if in_cave(x, z, 3.5):
                r -= 0
            y = H(x, z)
            m.limb((x, y - .2, z), (x, y + 1.0, z), .05, .05, '7a6a55', 4)
            solid(x, z, .45, .45, True, y + 1)
            if prev:
                m.limb((prev[0], prev[1] + .9, prev[2]), (x, y + .9, z), .035, .035, '8a7a62', 4)
                m.limb((prev[0], prev[1] + .5, prev[2]), (x, y + .5, z), .03, .03, '8a7a62', 4)
            prev = (x, y, z)
    # Wildflowers and sea pinks on the cliff top.
    for k in range(120):
        th = rng.uniform(240, 312)
        r = coast_radius(th) - rng.uniform(2.6, 10)
        x, z = CENTER[0] + r * cos(th * pi / 180), CENTER[1] + r * sin(th * pi / 180)
        if path_dist(x, z) < 1.4:
            continue
        if rng.random() < .55:
            flower(x, z, rng.choice(['f0a8c0', 'f2efe6', 'f2c94c', 'e08ab0']))
        else:
            tuft(x, z, rng.choice(['b8b070', 'a6b35f', 'c8c07a']))


def sea_cave():
    """Shared arch sections form a narrow passage opening into a domed pool."""
    center, radius, half = POOL_CENTER, POOL_RADIUS, THROAT
    join = center - sqrt(radius**2-half**2)
    dice = random.Random(429)
    rock = Model()
    # Isolate the cave from the seeded shoreline. Resume the island RNG at
    # the same position as the original cave build (32-bit words).
    for _ in range(5699): rng.getrandbits(32)
    old_rng = model_bay.rng
    model_bay.rng = dice

    def point(u, y, v):
        x,z = cave_world(u,v)
        return x,y,z

    def face(points, pigment, toward):
        mid = [sum(p[i] for p in points)/len(points) for i in range(3)]
        rock.polygon(points, pigment, tuple(a-b for a,b in zip(toward,mid)), .055)

    def stitch(a,b,palette,toward):
        for j in range(len(a)-1):
            face([a[j],a[j+1],b[j+1],b[j]],dice.choice(palette),toward)

    # Width follows the circle right up to its chord at the throat.
    slices = [-3.6,-2.4,-1.,.5,2.,3.7,join]
    start = atan2(half,center-join)
    slices += [center-radius*cos(lerp(start,pi-.04,i/32)) for i in range(1,33)]
    def width(v):
        return half if v<=join else sqrt(max(0,radius**2-(v-center)**2))

    def roof(u,v):
        dome = max(0.,1.-((v-center)**2+u*u)/radius**2)
        arch = max(0.,1.-(u/width(v))**2)
        return 4.3+1.35*arch+4.05*dome

    walls = ['39425a','434761','354558','414f61','36485b']
    stone = ['515770','49576c','455064','4b5166']
    vault = ['293448','2c394f','333c55','344359']
    sections=[]
    for k,v in enumerate(slices):
        w=width(v)
        def side(s):
            return [point(s*(w+d),y,v) for d,y in
                    [(.16,-4.),(dice.uniform(-.1,.26),.3),(.12,1.5+sin(k)*.36),
                     (dice.uniform(-.16,.16),3.+.28*cos(k)),(0.,4.3)]]
        ring=side(-1)
        for j in range(1,16):
            u=w*(j/8-1)
            ring.append(point(u,roof(u,v)+dice.uniform(-.14,.14),v))
        ring.extend(reversed(side(1)))
        if sections:
            prev=sections[-1]
            eye=point(0,1.2,min(center,v))
            for j in range(len(ring)-1):
                band=min(j,len(ring)-2-j)
                colors=CLIFF if v<-.8 else vault if band>=4 else stone if band==2 else walls
                face([prev[j],prev[j+1],ring[j+1],ring[j]],dice.choice(colors),eye)
        sections.append(ring)
    for a,b in zip(sections[-1],sections[-1][1:]):
        face([a,b,point(0,-4.,slices[-1])],dice.choice(walls),point(0,2,center))

    # Continuous outer collar returns into solid ground on all three sides.
    edge=sections[0]
    for span,top,depth in [(4.1,6.8,-3.85),(5.55,8.05,-3.05),(7.2,9.06,-1.7),(8.4,9.18,3.9)]:
        left=[point(-span,y,depth) for y in [-4.,.25,2.,4.,top-.95]]
        right=[point(span,y,depth) for y in [-4.,.25,2.,4.,top-.95]]
        outer=left+[point(span*(j/8-1),top-.95*(j/8-1)**2+dice.uniform(-.09,.09),depth) for j in range(1,16)]+right[::-1]
        stitch(edge,outer,CLIFF,point(0,5,-12))
        edge=outer
    for s in (-1,1):
        for k in range(5):
            p=point(s*(4.5+k*.83),-.85,-3.6+.34*k)
            rock.stack(p[0],p[1],p[2],[(0,1.1,1.05),(2,1,.9),(3.5+k%3,.69,.75),(4.2+k%3,.42,.43)],CLIFF,7,.08,k)

    # Root each dripstone inside the ceiling, with a clear route for tall masts.
    for i in range(68):
        v=dice.uniform(8.,28.4)
        u=dice.uniform(-.84,.84)*width(v)
        for j in range(dice.randint(1,3)):
            x=u+dice.uniform(-.38,.38)
            z=v+dice.uniform(-.32,.32)
            y=roof(x,z)
            length=min(y-4.5,dice.uniform(.85,3.5) if j==0 else dice.uniform(.45,1.45))
            if length<.38: continue
            r=.14+length*.115
            p=point(x,y-length,z)
            rock.stack(p[0],p[1],p[2],[(0,.025,.025),(length*.64,r*.54,r*.48),(length,r,r*.92),(length+.85,r*1.38,r*1.44)],
                       ['81999d','647888','475267','344055'],6,.08,i)

    # Basalt shelves, tide pools and clusters of luminous sea glass.
    for i in range(36):
        a=lerp(.39,2*pi-.39,i/35)
        u,v=sin(a),-cos(a)
        x,y,z=point(u*12.14,-1.,center+v*12.14)
        h=dice.uniform(1.3,2.5)
        rock.stack(x,y,z,[(0,1.35,1.35),(h*.77,1.23,1.12),(h,.88,.78)],
                   ['334257','4d6471','61747b'],7,.1,a)
        if i%3==1:
            # Hexagonal prisms with separate root, clear shaft and pyramidal termination.
            palette = (['236079','388eb0','43c7cb','75edda','c9fff1','edfff9'] if i%2 else
                       ['84435e','bf6054','f79853','ffbd65','ffe2a2','fff6d9'])
            for j in range(7):
                angle = a + j * 2.4
                spread = .0 if j == 0 else .34 + .13*(j%2)
                length = 1.66 if j == 0 else dice.uniform(.59,1.29)
                r = length*.157
                lean = spread*length*1.03
                def crystal(f, side, width):
                    theta = angle + pi*side/3
                    return (x+(spread+lean*f)*cos(angle)+r*width*cos(theta), y+h-.1+length*f,
                            z+(spread+lean*f)*sin(angle)+r*width*sin(theta))
                tip=crystal(1,0,0)
                for side in range(6):
                    normal=(cos(angle+pi*(side+.5)/3),.42,sin(angle+pi*(side+.5)/3))
                    tone=[1,2,4,2,1,3][side]
                    for bottom,upper,base,width,col in [(0,.21,.82,1,tone-1),(.21,.74,1,.87,tone)]:
                        rock.polygon([crystal(bottom,side,base),crystal(bottom,side+1,base),
                                      crystal(upper,side+1,width),crystal(upper,side,width)],palette[col],normal)
                    rock.polygon([crystal(.74,side,.87),crystal(.74,side+1,.87),tip],palette[min(tone+2,5)],normal)
        for j in range(4):
            p=point(u*12.06,dice.uniform(2.1,4.2),center+v*12.06)
            rock.egg((p[0]+dice.uniform(-.27,.27),p[1],p[2]),(.05,.056,.05),'85dcd1',5)
    lp=point(-1.4,.84,center+radius-1.35)
    spots['cave_mouth']=list(point(0,0,-3.6))
    spots['cave_light']=list(lp)
    spots['cave_pool']=list(point(0,0,center))
    rock.save('tide_cavern')
    model_bay.rng = old_rng


def rocky_point():
    """Crags along the shore, a ledge of tide pools with starfish and anemones, and a small beacon on the tip."""
    for k in range(60):
        th = rng.uniform(312, 380) % 360
        r = coast_radius(th) + rng.uniform(-4, 2.5)
        x, z = CENTER[0] + r * cos(th * pi / 180), CENTER[1] + r * sin(th * pi / 180)
        if path_dist(x, z) < 2.5:
            continue
        crag(x, z, rng.uniform(.6, 1.6), rng.uniform(.6, 1.4), rng.uniform(.6, 2.2), min(H(x, z), .6))
    pools = 0
    for k in range(200):
        if pools >= 9:
            break
        th = rng.uniform(320, 372) % 360
        r = coast_radius(th) - rng.uniform(1, 6)
        x, z = CENTER[0] + r * cos(th * pi / 180), CENTER[1] + r * sin(th * pi / 180)
        y = H(x, z)
        if y < .5 or y > 2.2 or path_dist(x, z) < 2.5:
            continue
        rad = rng.uniform(.8, 1.5)
        flat = all(abs(H(x + rad * cos(a), z + rad * sin(a)) - y) < .5 for a in (0, 1.6, 3.2, 4.7))
        if not flat:
            continue
        pools += 1
        level = max(H(x + rad * cos(a), z + rad * sin(a)) for a in [i * pi / 4 for i in range(8)]) + .04
        ring = [(x + rad * (1 + .15 * sin(i * 2.3)) * cos(i * pi / 6), level, z + rad * (1 + .15 * sin(i * 2.3)) * sin(i * pi / 6)) for i in range(12)]
        m.polygon(ring, '7fc0bf', (0, 1, 0), .02)
        inner = [(x + .55 * (p[0] - x), level + .005, z + .55 * (p[2] - z)) for p in ring]
        m.polygon(inner, '5fa6aa', (0, 1, 0), .02)
        for p in ring[::2]:
            m.egg((p[0], level, p[2]), (.25, .15, .22), rng.choice(['8d8478', 'a39a8c', '978d80']), 6)
        for j in range(3):
            a = rng.uniform(0, 6.28)
            px, pz = x + rad * .5 * cos(a), z + rad * .5 * sin(a)
            if j == 0:
                star = [(px + (.16 if i % 2 == 0 else .06) * cos(i * pi / 5), level + .02, pz + (.16 if i % 2 == 0 else .06) * sin(i * pi / 5)) for i in range(10)]
                m.polygon(star, rng.choice(['e8743a', 'd65a8a', 'e8a33a']), (0, 1, 0), .02)
            else:
                m.egg((px, level + .02, pz), (.07, .06, .07), rng.choice(['c94f5e', '4fae6a', 'e8a33a']), 5)
        solid(x, z, rad * .8, rad * .8, True, level + .1)
        spots['tidepool_%d' % pools] = [round(x, 3), round(level, 3), round(z, 3)]
    # A little day beacon on the tip: a striped iron post on a concrete base.
    th = 340
    r = coast_radius(th) - 3.5
    x, z = CENTER[0] + r * cos(th * pi / 180), CENTER[1] + r * sin(th * pi / 180)
    y = H(x, z)
    m.stack(x, y - .2, z, [(0, .8, .8), (.6, .7, .7)], ['b3b0a6', 'aaa59a'], 8)
    for k in range(4):
        m.stack(x, y + .4 + k * .7, z, [(0, .14, .14), (.7, .12, .12)], ['e85a3a' if k % 2 == 0 else 'f3efe6'], 8)
    m.stack(x, y + 3.2, z, [(0, .3, .3), (.5, .0, .0)], ['30373a'], 4, .02, pi / 4)
    solid(x, z, .8, .8, True, y + 3)
    spots['point'] = [round(x, 3), round(y, 3), round(z, 3)]


def shoreline_rocks():
    """Boulders along the plainer shores, and pebbles in the shallows."""
    for k in range(140):
        th = rng.uniform(0, 360)
        harbour, beach, cliff, rocky, plain = zones(th)
        if plain < .5:
            continue
        r = coast_radius(th) + rng.uniform(-2.5, 2.5)
        x, z = CENTER[0] + r * cos(th * pi / 180), CENTER[1] + r * sin(th * pi / 180)
        if near_building(x, z, 3) or path_dist(x, z) < 2 or on_deck(x, z, 2.5):
            continue
        boulder(x, z, rng.uniform(.4, 1.3))


def door_leaf():
    """A shop door on its own, hinged at the origin and running along +x, closed facing +z."""
    d = Model()
    w, h, color = DOOR_W - .1, DOOR_H - .05, '5a4535'
    t = .07
    # Separate the bottom from the sill. Recess details into the slab so
    # there are no coplanar panel backs or flashing edges during the swing.
    d.box((w / 2, (h + .065) / 2, -t / 2), (w, h - .065, t), color)
    raised = tint(color, 1.18)
    for face, zc in ((1, .008), (-1, -t - .008)):
        for k in range(2):
            d.box((w / 2, .42 + k * .55, zc), (w * .66, .44, .024), raised)
        d.box((w / 2, 1.58, zc), (w * .64, .5, .024), '2f4950')
        for x in (w*.18,w*.82):
            d.box((x,1.58,zc+face*.014),(.036,.54,.028),'a37b50')
        for y in (1.32,1.84):
            d.box((w*.5,y,zc+face*.014),(w*.61,.035,.028),'a37b50')
        d.egg((w - .12, .95, face * .045 + (-t if face < 0 else 0)), (.04, .04, .035), 'd9b25a', 6)
    d.save('island_door')


def export_map():
    data = {
        'cell': CELL, 'x0': X0, 'z0': Z0, 'nx': NX, 'nz': NZ,
        'h': [int(round(heights[j][i] * 100)) for j in range(NZ) for i in range(NX)],
        'decks': [[round(v, 3) for v in d] for d in decks],
        'ramps': [[round(v, 3) for v in r] for r in ramps],
        'blockers': blockers,
        'creek': [list(p) for p in CREEK],
        'pond': [POND[0], POND[1], POND[2], round(POND_LEVEL, 3)],
        'bridges': BRIDGE_DECKS,
        'stream_sections': stream_sections,
        'cave': {'at': [round(CAVE_AT[0], 3), round(CAVE_AT[1], 3)], 'out': [round(CAVE_OUT[0], 4), round(CAVE_OUT[1], 4)], 'half': THROAT, 'center': POOL_CENTER, 'radius': POOL_RADIUS, 'entry': -3.6},
        'doors': {k: [round(v, 3) for v in p] for k, p in doors.items()},
        'spots': spots,
        'lamps': lamps,
        'signs': SIGNS,
        'center': list(CENTER),
        'coast': [round(coast_radius(a), 2) for a in range(0, 360, 2)],
    }
    with (OUT / 'home_island_map.json').open('w') as f:
        json.dump(data, f, separators=(',', ':'))


if __name__ == '__main__':
    terrain()
    wharf()
    shack()
    lure_shop()
    fish_house()
    clothes_shop()
    pet_shop()
    boat_shop()
    village_greenery()
    lane_life()
    creek()
    pond()
    trees = woods()
    beach()
    cliffs()
    sea_cave()
    rocky_point()
    shoreline_rocks()
    signs()
    save_with_glass(m, 'home_island')
    door_leaf()
    export_map()
    print('home island: %d triangles, %d trees, %d blockers' % (len(m.pos) // 3, trees, len(blockers)))
