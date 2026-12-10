"""Clears the mainland behind Brindlemouth so the town and its square sit on level ground:
lowers the nearest range of hills under the town and takes out the pines that stood there.
Runs on assets/bellwater_headlands.glb in place; running it again changes nothing.
  python3 tools/town_clearing.py
"""
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
from clear_walkways import MODEL, read, write, shapes  # noqa: E402

SCALE = (2.5, 1.9, 2.5)
# World x from 30 to 104 and z from -122 to -76, in the model's units.
X0, X1, Z0, Z1 = 30 / 2.5, 104 / 2.5, -122 / 2.5, -76 / 2.5
FLOOR = -1.2 / 1.9


def inside(p):
    return X0 <= p[0] <= X1 and Z0 <= p[2] <= Z1


def main():
    doc, arrays = read(MODEL)
    pos = arrays[0]
    drop = set()
    for tris in shapes(pos):
        if len(tris) > 400:
            continue
        pts = [pos[3 * t + i] for t in tris for i in range(3)]
        c = [sum(p[k] for p in pts) / len(pts) for k in range(3)]
        if inside(c) and max(p[1] for p in pts) > .3:
            drop.update(tris)
    keep = [i for t in range(len(pos) // 3) if t not in drop for i in range(3 * t, 3 * t + 3)]
    arrays = [[data[i] for i in keep] for data in arrays]
    lowered = 0
    for i, p in enumerate(arrays[0]):
        if inside(p) and p[1] > FLOOR:
            arrays[0][i] = (p[0], FLOOR, p[2])
            lowered += 1
    write(MODEL, doc, arrays)
    print('town clearing: removed %d triangles of trees, lowered %d hill points' % (len(drop), lowered))


if __name__ == '__main__':
    main()
