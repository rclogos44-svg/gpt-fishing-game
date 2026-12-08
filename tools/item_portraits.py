"""Orthographic inventory portraits rendered from the in-game glTF triangles."""
import json
import struct
from pathlib import Path
from PIL import Image, ImageDraw

assets=Path(__file__).resolve().parents[1]/'assets'
dest=assets/'portraits'
dest.mkdir(exist_ok=True)
for name in ['sprat','wrasse','bass','mackerel','bream','grouper','moonfin','sunscale','bread','water_flask']:
    raw=(assets/(name+'.glb')).read_bytes()
    size=struct.unpack_from('<I',raw,12)[0]
    doc=json.loads(raw[20:20+size]); start=28+size
    arrays=[]
    for view in doc['bufferViews'][:3]:
        a=start+view['byteOffset']
        arrays.append(list(struct.iter_unpack('<fff',raw[a:a+view['byteLength']])))
    pos,norm,color=arrays
    points=[(x*.985-z*.17,-y*.95+z*.30+x*.05) for x,y,z in pos]
    xs,ys=zip(*points); scale=min(435/max(.01,max(xs)-min(xs)),200/max(.01,max(ys)-min(ys)))
    cx=(min(xs)+max(xs))/2;cy=(min(ys)+max(ys))/2
    im=Image.new('RGBA',(480,240)); draw=ImageDraw.Draw(im)
    def depth(i):
        return sum(.17*x+.30*y+.94*z for x,y,z in pos[i:i+3])
    for i in sorted(range(0,len(pos),3),key=depth):
        n=norm[i]; light=.80+.23*max(0,-.45*n[0]+.8*n[1]+.45*n[2])
        rgb=tuple(max(0,min(255,round(255*(1.055*v**(1/2.4)-.055)*light))) for v in color[i])
        draw.polygon([(240+(x-cx)*scale,120+(y-cy)*scale) for x,y in points[i:i+3]],rgb+(255,))
    im.resize((160,80),Image.Resampling.LANCZOS).save(dest/(name+'.png'))
