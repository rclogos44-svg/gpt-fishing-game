"""Keeps the walkways clear: removes bushes and shrubs that stand on a pier ramp or on the wharf's stepping-stone paths.

The island generator (model_bay.py) scattered rounded shrubs along the island rims, and some landed where people walk.
  python3 tools/clear_walkways.py           rewrites assets/bellwater_headlands.glb without them
  python3 tools/clear_walkways.py --check   prints each one still there and exits 1 if any are (the playtest runs this)
"""
import json
import struct
import sys
from collections import defaultdict
from pathlib import Path

MODEL = Path(__file__).resolve().parents[1] / 'assets' / 'bellwater_headlands.glb'
# Pier ramps in model units, as in harbor.gd: centre x and z, rim radius in z, deck height and the pier's far end.
RAMPS = [(-12, -9, 4.9, 1.55, 0.0), (10, -13, 4.8, 2.85, -6.1), (17, 6, 4.1, 1.25, 12.2)]
HALF_WIDTH = .64
# Stepping-stone paths from the top of the wharf ramp to the market and the cabin.
PATHS = [((-12, -6.48), (-14.1, -6.68)), ((-12, -6.48), (-10.90, -7.05))]
PATH_HALF_WIDTH = .32
# Shrubs are 6-sided eggs (68 triangles) and rim bushes 7-sided eggs (80 triangles); flat path stones share the
# second count, so a shape must also stand taller than a stone.
EGGS = (68, 80)
MIN_HEIGHT = .3


def read(path):
    raw = path.read_bytes()
    size = struct.unpack_from('<I', raw, 12)[0]
    doc = json.loads(raw[20:20 + size])
    start = 28 + size
    arrays = []
    for view in doc['bufferViews'][:3]:
        a = start + view['byteOffset']
        arrays.append(list(struct.iter_unpack('<3f', raw[a:a + view['byteLength']])))
    return doc, arrays


def write(path, doc, arrays):
    binary = b''
    for view, accessor, data in zip(doc['bufferViews'], doc['accessors'], arrays):
        chunk = b''.join(struct.pack('<3f', *v) for v in data)
        view.update(byteOffset=len(binary), byteLength=len(chunk))
        accessor['count'] = len(data)
        binary += chunk
    doc['accessors'][0].update(min=list(map(min, zip(*arrays[0]))), max=list(map(max, zip(*arrays[0]))))
    doc['buffers'][0]['byteLength'] = len(binary)
    js = json.dumps(doc, separators=(',', ':')).encode()
    js += b' ' * (-len(js) % 4)
    with path.open('wb') as f:
        f.write(struct.pack('<4sII', b'glTF', 2, 28 + len(js) + len(binary)))
        for tag, chunk in [(b'JSON', js), (b'BIN\0', binary)]:
            f.write(struct.pack('<I4s', len(chunk), tag) + chunk)


def shapes(pos):
    """Groups triangles into separate pieces: triangles of one piece share corner positions."""
    parent = list(range(len(pos) // 3))

    def find(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a
    owner = {}
    for t in range(len(pos) // 3):
        for p in pos[3 * t:3 * t + 3]:
            k = (round(p[0], 5), round(p[1], 5), round(p[2], 5))
            if k in owner:
                parent[find(t)] = find(owner[k])
            else:
                owner[k] = t
    groups = defaultdict(list)
    for t in range(len(pos) // 3):
        groups[find(t)].append(t)
    return list(groups.values())


def deck_height(x, z):
    """Height of the walking surface at a point on a ramp, as the generator lays the planks; None off the ramps."""
    for cx, cz, rz, deck, end in RAMPS:
        top = cz + rz * .47
        if abs(x - cx) <= HALF_WIDTH + 1e-6 and top - 1e-6 <= z <= end + 1e-6:
            f = max(0, min(1, (cz + rz * 1.30 - z) / (rz * .43)))
            crown = max(0, min(1, (z - cz - rz * .48) / (rz * .34)))
            return .64 + (deck + .12 * crown - .64) * f
    return None


def blocking(points):
    """Where a piece stands in someone's way, or None."""
    lo = [min(p[k] for p in points) for k in range(3)]
    hi = [max(p[k] for p in points) for k in range(3)]
    if hi[1] - lo[1] < MIN_HEIGHT:
        return None
    x, z = (lo[0] + hi[0]) / 2, (lo[2] + hi[2]) / 2
    reach = max(hi[0] - lo[0], hi[2] - lo[2]) / 2
    for cx, cz, rz, deck, end in RAMPS:
        top = cz + rz * .47
        if cx - HALF_WIDTH < hi[0] and lo[0] < cx + HALF_WIDTH and top - reach <= z <= end + reach:
            # Only what stands on the planks or above them; rocks below the ramp are left alone.
            surface = deck_height(max(cx - HALF_WIDTH, min(cx + HALF_WIDTH, x)), max(top, min(end, z)))
            if surface is not None and hi[1] > surface + .1:
                return 'the pier ramp at %.1f, %.1f' % (x, z)
    for (ax, az), (bx, bz) in PATHS:
        t = max(0, min(1, ((x - ax) * (bx - ax) + (z - az) * (bz - az)) / ((bx - ax) ** 2 + (bz - az) ** 2)))
        if ((x - ax - t * (bx - ax)) ** 2 + (z - az - t * (bz - az)) ** 2) ** .5 < PATH_HALF_WIDTH + reach * .6:
            return 'the stepping-stone path at %.1f, %.1f' % (x, z)
    return None


def main():
    doc, arrays = read(MODEL)
    pos = arrays[0]
    found = []
    for tris in shapes(pos):
        if len(tris) not in EGGS:
            continue
        where = blocking([pos[3 * t + i] for t in tris for i in range(3)])
        if where:
            found.append((where, tris))
    if '--check' in sys.argv:
        for where, _ in found:
            print('FAIL walkway: a bush stands on ' + where)
        sys.exit(1 if found else 0)
    drop = {t for _, tris in found for t in tris}
    keep = [i for t in range(len(pos) // 3) if t not in drop for i in range(3 * t, 3 * t + 3)]
    write(MODEL, doc, [[data[i] for i in keep] for data in arrays])
    print('removed %d bushes from the walkways' % len(found))


if __name__ == '__main__':
    main()
