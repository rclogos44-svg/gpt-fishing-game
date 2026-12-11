"""Orthographic inventory portraits rendered from the in-game glTF triangles."""
import json
import math
import struct
from pathlib import Path
from PIL import Image, ImageDraw

assets=Path(__file__).resolve().parents[1]/'assets'
dest=assets/'portraits'
dest.mkdir(exist_ok=True)

def triangles(name, offset=(0,0,0)):
    raw=(assets/(name+'.glb')).read_bytes()
    size=struct.unpack_from('<I',raw,12)[0]
    doc=json.loads(raw[20:20+size]); start=28+size
    arrays=[]
    for view in doc['bufferViews'][:3]:
        a=start+view['byteOffset']
        arrays.append(list(struct.iter_unpack('<fff',raw[a:a+view['byteLength']])))
    pos,norm,color=arrays
    return [(x+offset[0],y+offset[1],z+offset[2]) for x,y,z in pos],norm,color

def portrait(name, parts):
    pos,norm,color=[],[],[]
    for part,offset in parts:
        p,n,c=triangles(part,offset)
        pos+=p; norm+=n; color+=c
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

def rod(name='rod', blank=(105,67,44), grip=(203,160,107), shine=(222,184,131), wraps=None, reel=(70,78,84), fittings=(200,200,190)):
    # The rod has no model in the game (it is drawn as a bending strip), so its portrait is drawn:
    # a tapered blank in the rod's brown, a cork grip, a reel under the grip and the line to the tip.
    im=Image.new('RGBA',(480,240)); draw=ImageDraw.Draw(im)
    butt,tip=(46,206),(440,30)
    along=(tip[0]-butt[0],tip[1]-butt[1]); length=math.hypot(*along)
    ux,uy=along[0]/length,along[1]/length; nx,ny=-uy,ux
    def at(t,side=0.0):
        return (butt[0]+along[0]*t+nx*side,butt[1]+along[1]*t+ny*side)
    def segment(t0,t1,w0,w1,rgb):
        draw.polygon([at(t0,-w0),at(t1,-w1),at(t1,w1),at(t0,w0)],rgb)
    draw.line([at(.27,13),at(.62,26),tip],fill=(244,227,183,255),width=2)
    segment(0,.04,9,9,(70,46,32,255))
    segment(.04,.25,8,7,grip+(255,))
    segment(.04,.25,2,2,shine+(255,))
    segment(.25,1,5,1.6,blank+(255,))
    if wraps:
        for t in (.3,.42,.58,.72,.85,.95):
            segment(t-.012,t+.012,5.5-4*t,5.5-4*t,wraps+(255,))
    for t in (.42,.58,.72,.85,.95):
        draw.ellipse([at(t,4.5)[0]-3,at(t,4.5)[1]-3,at(t,4.5)[0]+3,at(t,4.5)[1]+3],outline=fittings+(255,),width=2)
    foot=at(.3,9); body=at(.3,25)
    draw.line([at(.3,4),foot],fill=(80,86,90,255),width=6)
    draw.ellipse([body[0]-17,body[1]-14,body[0]+17,body[1]+14],fill=reel+(255,))
    draw.ellipse([body[0]-11,body[1]-9,body[0]+11,body[1]+9],fill=(148,156,158,255))
    draw.line([(body[0]+4,body[1]+2),(body[0]+19,body[1]+10)],fill=(200,160,90,255),width=4)
    im.resize((160,80),Image.Resampling.LANCZOS).save(dest/(name+'.png'))

for name in ['sprat','wrasse','bass','mackerel','bream','grouper','moonfin','sunscale','ray','conger','catshark','gurnard','dory','cod','monkfish','sea_snake','octopus','blue_shark','hammerhead','sunfish','tuna','giant_squid','bread','water_flask']:
    portrait(name,[(name,(0,0,0))])
# The coolers are rendered in Godot instead (tools/cooler_portraits.gd): their insides would show through here.
rod()
rod('rod_greenheart',blank=(61,90,60))
rod('rod_splitcane',blank=(201,154,82),grip=(216,178,122),shine=(232,200,150),wraps=(122,42,42),reel=(107,84,64))
rod('rod_brass',blank=(31,51,64),wraps=(217,178,90),reel=(201,154,58),fittings=(217,178,90))
