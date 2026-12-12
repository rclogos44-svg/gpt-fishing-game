"""Tag the walker's arms in assets/walker.glb so the shader can pose them (hanging and swinging when the hands are free).

Rebuilds the walker's shapes in the same order as tools/model_bay.py (positions only; colours are kept from the file),
checks they match the file, then writes the colours as RGBA: alpha 1 for the body, .5 for the upper arms, .25 for the
forearms and hands. Run after tools/model_bay.py rebuilds the walker. Standard library only.
"""
import json
import struct
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from model_bay import Model, OUT  # noqa: E402


def build():
    m = Model()
    tags = []
    def mark(start, value):
        tags.extend([value] * (len(m.pos) - start))
    # The walker: the angler without his seated legs, plus standing legs (model_bay.py, angler then walker).
    s = len(m.pos)
    m.stack(0, .73, 0, [(0, .3, .22), (.15, .34, .24), (.45, .31, .21), (.52, .21, .17)], ['d78336', 'efaa43', 'f4bc55'])
    m.limb((-.18, 1.22, .12), (-.13, .83, .22), .04, .035, '394e54')
    m.limb((.18, 1.22, .12), (.14, .83, .22), .04, .035, '394e54')
    m.box((0, .90, .21), (.36, .22, .05), '4a646b')
    mark(s, 1.0)
    for side in [-1, 1]:
        elbow = (side * .36, .98, .16); hand = (.05 + side * .105, 1.08, .40)
        s = len(m.pos); m.limb((side * .26, 1.19, .01), elbow, .13, .115, 'efa840'); mark(s, .5)
        s = len(m.pos); m.limb(elbow, hand, .115, .08, 'ffbe55'); m.egg(hand, (.088, .09, .085), 'bc7550'); mark(s, .25)
    return m, tags


def main():
    path = OUT / 'walker.glb'
    data = path.read_bytes()
    jlen = struct.unpack('<I', data[12:16])[0]
    doc = json.loads(data[20:20 + jlen])
    binary = data[28 + jlen:]
    acc = doc['accessors']; views = doc['bufferViews']
    prim = doc['meshes'][0]['primitives'][0]['attributes']
    def read(i, width):
        a = acc[i]; v = views[a['bufferView']]
        off = v['byteOffset'] + a.get('byteOffset', 0)
        return [struct.unpack_from('<%df' % width, binary, off + 4 * width * k) for k in range(a['count'])]
    pos = read(prim['POSITION'], 3); norm = read(prim['NORMAL'], 3)
    col = read(prim['COLOR_0'], 4 if acc[prim['COLOR_0']]['type'] == 'VEC4' else 3)
    m, tags = build()
    count = len(m.pos)
    for a, b in zip(m.pos, pos[:count]):
        assert max(abs(x - y) for x, y in zip(a, b)) < 1e-4, 'walker.glb no longer matches model_bay.py'
    alpha = tags + [1.0] * (len(pos) - count)
    out = Model(); out.pos = pos; out.norm = norm
    out.col = [tuple(c[:3]) + (t,) for c, t in zip(col, alpha)]
    # Model.save writes 3-float colours; write the 4-float ones here in the same layout.
    raw = b''; views = []; access = []
    for data_, width in [(out.pos, 3), (out.norm, 3), (out.col, 4)]:
        chunk = b''.join(struct.pack('<%df' % width, *v) for v in data_)
        views.append(dict(buffer=0, byteOffset=len(raw), byteLength=len(chunk), target=34962))
        access.append(dict(bufferView=len(views) - 1, componentType=5126, count=len(data_), type='VEC%d' % width))
        raw += chunk
    access[0].update(min=list(map(min, zip(*out.pos))), max=list(map(max, zip(*out.pos))))
    doc['bufferViews'] = views; doc['accessors'] = access; doc['buffers'] = [dict(byteLength=len(raw))]
    js = json.dumps(doc, separators=(',', ':')).encode(); js += b' ' * (-len(js) % 4)
    with path.open('wb') as f:
        f.write(struct.pack('<4sII', b'glTF', 2, 28 + len(js) + len(raw)))
        for tag, chunk in [(b'JSON', js), (b'BIN\0', raw)]: f.write(struct.pack('<I4s', len(chunk), tag) + chunk)
    print('tagged %d arm vertices of %d' % (sum(1 for t in alpha if t < 1), len(pos)))


if __name__ == '__main__':
    main()
