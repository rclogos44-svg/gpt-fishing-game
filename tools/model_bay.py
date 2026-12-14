"""Build Bellwater's original flat-shaded models. Uses only the Python standard library."""
import json
import math
import random
import struct
from pathlib import Path
from math import cos, sin, pi

OUT = Path(__file__).resolve().parents[1] / 'assets'
rng = random.Random(73)

def tint(rgb, factor=1):
    return tuple(min(1, (int(rgb[i:i+2], 16) / 255 * factor)) for i in (0,2,4))

def sub(a,b): return tuple(x-y for x,y in zip(a,b))
def cross(a,b): return (a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])
def unit(a):
    d=sum(x*x for x in a)**.5 or 1
    return tuple(x/d for x in a)
def dot(a,b): return sum(x*y for x,y in zip(a,b))

class Model:
    def __init__(self):
        self.pos=[]; self.norm=[]; self.col=[]
    def polygon(self,pts,color,out,variation=0):
        col=tint(color,1+rng.uniform(-variation,variation))
        for i in range(1,len(pts)-1):
            tri=[pts[0],pts[i],pts[i+1]]
            n=unit(cross(sub(tri[1],tri[0]),sub(tri[2],tri[0])))
            if dot(n,out)<0:
                tri.reverse(); n=tuple(-x for x in n)
            self.pos.extend(tri); self.norm.extend([n]*3)
            # glTF vertex colors are linear.
            self.col.extend([tuple((v/12.92 if v<.04045 else ((v+.055)/1.055)**2.4) for v in col)]*3)
    def loft(self,rings,colors,variation=.025):
        for a,b,color in zip(rings,rings[1:],colors):
            mid=tuple(sum(p[k] for p in a+b)/(len(a)*2) for k in range(3))
            for i in range(len(a)):
                j=(i+1)%len(a); face=[a[i],a[j],b[j],b[i]]
                self.polygon(face,color,sub(a[i],mid),variation)
        self.polygon(rings[0],colors[0],(0,-1,0))
        self.polygon(rings[-1],colors[-1],(0,1,0))
    def stack(self,x,y,z,levels,colors,n=10,variation=.025,angle=0):
        rings=[[(x+rx*cos(2*pi*i/n+angle),y+h,z+rz*sin(2*pi*i/n+angle)) for i in range(n)] for h,rx,rz in levels]
        self.loft(rings,colors,variation)
    def egg(self,p,s,color,n=10):
        self.stack(*p,[(h*s[1],r*s[0],r*s[2]) for h,r in [(-1,.15),(-.68,.75),(-.1,1),(.53,.9),(.88,.48),(1,.1)]],[color]*5,n)
    def box(self,p,s,color):
        x,y,z=p; a,b,c=[v/2 for v in s]
        self.loft([[(x+i*a,y+j*b,z+k*c) for i,k in [(-1,-1),(1,-1),(1,1),(-1,1)]] for j in (-1,1)],[color])
    def limb(self,a,b,r,q,color,n=8):
        v=unit(sub(b,a)); u=unit(cross(v,(0,0,1) if abs(v[2])<.9 else (1,0,0))); w=cross(v,u)
        rings=[[tuple(p[k]+s*(cos(2*pi*i/n)*u[k]+sin(2*pi*i/n)*w[k]) for k in range(3)) for i in range(n)] for p,s in [(a,r),(b,q)]]
        self.loft(rings,[color])
    def save(self,name):
        binary=b''; views=[]; access=[]
        for data in [self.pos,self.norm,self.col]:
            raw=b''.join(struct.pack('<3f',*v) for v in data)
            views.append(dict(buffer=0,byteOffset=len(binary),byteLength=len(raw),target=34962))
            access.append(dict(bufferView=len(views)-1,componentType=5126,count=len(data),type='VEC3'))
            binary+=raw
        access[0].update(min=list(map(min,zip(*self.pos))),max=list(map(max,zip(*self.pos))))
        doc=dict(asset=dict(version='2.0',generator='Bellwater model workshop'),scene=0,scenes=[dict(nodes=[0])],nodes=[dict(mesh=0,name=name)],meshes=[dict(primitives=[dict(attributes=dict(POSITION=0,NORMAL=1,COLOR_0=2),material=0)])],materials=[dict(doubleSided=True,pbrMetallicRoughness=dict(metallicFactor=0,roughnessFactor=.88))],buffers=[dict(byteLength=len(binary))],bufferViews=views,accessors=access)
        js=json.dumps(doc,separators=(',',':')).encode(); js+=b' '*(-len(js)%4)
        with (OUT/(name+'.glb')).open('wb') as f:
            f.write(struct.pack('<4sII',b'glTF',2,28+len(js)+len(binary)))
            for tag,chunk in [(b'JSON',js),(b'BIN\0',binary)]: f.write(struct.pack('<I4s',len(chunk),tag)+chunk)

def skiff():
    m=Model()
    outline=[(-2.05,-.48),(-1.83,-.78),(-.95,-.9),(.36,-.9),(1.25,-.66),(1.95,-.29),(2.34,0),(1.95,.29),(1.25,.66),(.36,.9),(-.95,.9),(-1.83,.78),(-2.05,.48)]
    def rim(scale,y):
        return [(x*scale,y+.13*(abs(x)/2.34)**2+.09*max(0,x/2.34)**4,z*scale) for x,z in outline]
    rings=[rim(s,y) for s,y in [(.72,-.28),(.91,.08),(.98,.34),(1,.44),(1.01,.63),(1.025,.68)]]
    # Build open hull panels and inner walls so deck seams and benches stay visible.
    for j,color in enumerate(['284959','bd553c','f4dca1','257572','f8cf8a','e9ab66','c88d53']):
        a=(rings+[rim(.93,.65)])[j]; b=(rings[1:]+[rim(.93,.65),rim(.82,.16)])[j]
        for i in range(len(a)):
            k=(i+1)%len(a); m.polygon([a[i],a[k],b[k],b[i]],color,(a[i][0],1 if j>=5 else .05,a[i][2]),.015)
    m.polygon(rim(.82,.16),'ad7146',(0,1,0))
    for j in range(-3,4):
        z=j*.17; m.box((-.19,.21,z),(3.10-.11*abs(j),.055,.158),['d79859','e1ac70','dca267'][j%3])
    for x in (-1.34,.12,1.20):
        w=1.48 if x<1 else 1.02
        m.box((x,.56,0),(.38,.12,w),'b97a4e'); m.box((x,.632,0),(.34,.035,w+.025),'f4c58b')
    # Outboard, brass fittings, rope coil, tackle box and hanging fenders.
    m.box((-2.1,.24,0),(.24,.64,.24),'263d44')
    m.egg((-2.14,.63,0),(.27,.23,.29),'334d52')
    m.box((-2.22,.67,.23),(.22,.06,.05),'f0aa58')
    for j in range(3):
        for i in range(18):
            a,b=2*pi*i/18,2*pi*(i+1)/18
            r=.19-j*.037
            m.limb((1.21+r*cos(a),.68, r*sin(a)),(1.21+r*cos(b),.68,r*sin(b)),.018,.018,'a66a3c',5)
    for x in [-1.48,-.78,.72]:
        for z in [-1,1]:
            m.limb((x,.72,.78*z),(x-.04,.43,.89*z),.025,.022,'ead19c')
            m.egg((x-.04,.33,.91*z),(.095,.21,.095),'293f4a')
    # Bent ribs, oarlocks, hardware and a canvas life ring hung on the near rail.
    for xx in [-1.56,-.87,-.33,.62,1.03]:
        for ss in [-1,1]:
            ww=.76 if abs(xx)<1 else .67
            m.limb((xx,.23,ss*(ww-.16)),(xx,.62,ss*ww),.042,.038,'f0c996',6)
            m.egg((xx,.685,ss*(ww+.085)),(.025,.018,.025),'8d7552',6)
    for j in range(20):
        a,b=j*pi/10,(j+1)*pi/10
        m.limb((-.41+.22*cos(a),.49+.22*sin(a),.945),(-.41+.22*cos(b),.49+.22*sin(b),.945),.058,.058,'f4deb3' if j%5<2 else 'c65a3e',8)
    m.stack(.76,.22,-.13,[(0,.145,.145),(.28,.185,.185),(.30,.19,.19)],['829b98','d2c69c'],12)
    m.stack(.76,.52,-.13,[(0,.148,.148),(.003,.148,.148)],['405d62'],12)
    for j in range(9):
        a,b=pi*j/9,pi*(j+1)/9
        m.limb((.76+.17*cos(a),.52+.18*sin(a),-.13),(.76+.17*cos(b),.52+.18*sin(b),-.13),.013,.013,'6c746c',5)
    m.save('marigold_skiff')
    # A seated angler in ochre oilskins, cuffed boots and a broad brimmed hat.
    m=Model()
    for x in [-.20,.20]:
        m.limb((x,.73,0),(x,.70,.39),.16,.14,'334d5b')
        m.limb((x,.68,.41),(x,.35,.46),.135,.1,'38576a')
        m.egg((x,.31,.51),(.13,.105,.22),'503b35')
    legs_end=len(m.pos)
    m.stack(0,.73,0,[(0,.3,.22),(.15,.34,.24),(.45,.31,.21),(.52,.21,.17)],['d78336','efaa43','f4bc55'])
    m.limb((-.18,1.22,.12),(-.13,.83,.22),.04,.035,'394e54')
    m.limb((.18,1.22,.12),(.14,.83,.22),.04,.035,'394e54')
    m.box((0,.90,.21),(.36,.22,.05),'4a646b')
    for side in [-1,1]:
        elbow=(side*.36,.98,.16); hand=(.05+side*.105,1.08,.40)
        m.limb((side*.26,1.19,.01),elbow,.13,.115,'efa840')
        m.limb(elbow,hand,.115,.08,'ffbe55'); m.egg(hand,(.088,.09,.085),'bc7550')
    m.egg((0,1.51,.02),(.253,.30,.24),'c78b63')
    m.egg((0,1.46,.245),(.076,.065,.07),'d69a6e')
    for x in [-.095,.095]:
        m.egg((x,1.53,.23),(.026,.03,.018),'352e30')
    m.egg((0,1.36,.14),(.225,.13,.14),'633e31')
    hat_start=len(m.pos)
    m.stack(0,1.66,0,[(0,.42,.36),(.045,.43,.37),(.065,.29,.26),(.21,.24,.23),(.25,.18,.17)],['c08249','edc98a','e9bc77','f7d9a0'],16)
    m.stack(0,1.73,0,[(0,.29,.26),(.056,.27,.252)],['99603b'],16)
    hat_end=len(m.pos)
    m.box((0,1.10,.218),(.17,.085,.037),'efbd69')
    m.egg((-.21,1.46,.05),(.068,.09,.06),'b37857')
    m.egg((.21,1.46,.05),(.068,.09,.06),'b37857')
    m.save('angler')
    m.pos=m.pos[legs_end:]; m.col=m.col[legs_end:]; m.norm=m.norm[legs_end:]
    for x in [-.16,.16]:
        m.limb((x,.77,0),(x,.38,.025),.142,.11,'334d5b')
        m.limb((x,.40,.025),(x,.105,0),.125,.09,'416475')
        m.egg((x,.095,.065),(.109,.09,.17),'513e34')
    m.save('walker')
    m.box((0,.74,.23),(.48,.60,.03),'52877f')
    m.box((0,.77,.255),(.29,.135,.025),'c8c09a')
    for channel in (m.pos,m.norm,m.col):
        del channel[hat_start-legs_end:hat_end-legs_end]
    # One continuous knit cap, including its rolled cuff.
    m.stack(0,1.60,.015,[(0,.255,.239),(.042,.28,.251),(.106,.273,.249),(.119,.257,.233),(.192,.238,.21),(.253,.17,.145),(.28,.07,.068)],['344f50','48756c','759283','426b65','4c786d','5b8174'],14)
    m.save('fishmonger')

def fish(index):
    # Profiles are (longitudinal position, vertical offset, height, width).
    # A sprat's narrow keel, a grouper's heavy jaw and a moonfin's ribbons
    # should read even when all the fish are reduced to inventory size.
    profiles = [
        [(-.55,0,.04,.04),(-.39,0,.11,.077),(0,.01,.17,.105),(.30,.025,.125,.08),(.48,.018,.03,.035)],
        [(-.60,0,.09,.07),(-.39,.01,.25,.15),(-.02,.055,.34,.21),(.31,.04,.28,.17),(.46,-.015,.17,.12),(.60,-.06,.07,.065)],
        [(-.68,.03,.07,.065),(-.41,.04,.22,.14),(-.12,.075,.32,.20),(.28,.07,.34,.23),(.53,.045,.23,.20),(.67,-.02,.13,.14)],
        [(-.72,0,.045,.045),(-.47,.0,.135,.09),(-.08,.022,.215,.14),(.31,.024,.18,.12),(.58,.01,.10,.08),(.79,-.01,.018,.025)],
        [(-.49,0,.05,.045),(-.35,.01,.27,.085),(-.10,.01,.42,.135),(.14,.06,.39,.14),(.36,.04,.23,.11),(.48,-.025,.064,.05)],
        [(-.68,.015,.15,.11),(-.40,.06,.29,.19),(-.04,.07,.36,.26),(.30,.06,.38,.29),(.56,.04,.29,.25),(.67,-.02,.19,.22)],
        [(-.73,-.005,.025,.045),(-.48,-.03,.09,.07),(-.16,0,.19,.115),(.07,.045,.27,.145),(.30,.065,.24,.14),(.47,.03,.09,.085)],
        [(-.41,0,.075,.055),(-.29,.035,.245,.085),(-.09,.045,.385,.13),(.13,.035,.36,.142),(.34,.015,.225,.107),(.43,.025,.075,.062)]
    ]
    palette = [
        ('475e69','a6c3b9','eedfc0','849d97','d8c283'),
        ('744055','c96e4a','f1bd83','a14641','70b8a2'),
        ('344e47','688055','d4bc7c','485d43','e9bb76'),
        ('294c63','669eaa','d8dccb','4a7080','294d61'),
        ('975552','df9280','f7d3ae','c57869','efca90'),
        ('425e57','7b9180','c6bb91','516a5b','334c46'),
        ('494263','938cbd','d6c9dd','7978a5','b7e5da'),
        ('995f31','edac45','f4d995','bd6d3e','fff0a4')
    ]
    back, flank, belly, fin, accent = palette[index]
    profile=profiles[index]
    m=Model()
    for i in range(len(profile)-1):
        a,b=profile[i:i+2]
        def vertex(row, j):
            x,offset,height,width=row
            return x,offset+height*cos(j*pi/6),width*sin(j*pi/6)
        for j in range(12):
            pts=[vertex(a,j),vertex(a,j+1),vertex(b,j+1),vertex(b,j)]
            t=(j+.5)*pi/6
            pigment=back if cos(t)>.63 else belly if cos(t)<-.59 else flank
            m.polygon(pts,pigment,(0,cos(t),sin(t)),.028)
    for row, facing in [(profile[0],-1),(profile[-1],1)]:
        m.polygon([vertex(row,j) for j in range(12)],flank,(facing,0,0))

    def sail(outline, root, hue=fin):
        # Fan the fin around its attachment so forked outlines keep their notch.
        shape=[(x,y,0.) for x,y in outline]
        for a,b in zip(shape,shape[1:]):
            m.polygon([(root[0],root[1],.013),a,b],hue,(0,.03,1),.09)

    tails=[
        [(-.53,.045),(-.83,.19),(-.71,.005),(-.82,-.16),(-.53,-.045)],
        [(-.56,.09),(-.71,.17),(-.88,.15),(-.91,-.10),(-.75,-.16),(-.56,-.07)],
        [(-.64,.09),(-.95,.24),(-.92,.05),(-.96,-.17),(-.85,-.21),(-.64,-.07)],
        [(-.69,.04),(-1.01,.31),(-.85,.04),(-.75,0),(-.86,-.055),(-1.01,-.30),(-.69,-.04)],
        [(-.46,.045),(-.75,.26),(-.68,.09),(-.62,.015),(-.76,-.24),(-.46,-.05)],
        [(-.64,.14),(-.90,.24),(-1.02,.17),(-1.045,-.10),(-.91,-.205),(-.64,-.11)],
        [(-.70,.02),(-1.08,.17),(-.95,-.015),(-1.20,-.255),(-.70,-.04)],
        [(-.37,.064),(-.65,.29),(-.81,.28),(-.69,.105),(-.83,.015),(-.68,-.065),(-.78,-.215),(-.64,-.22),(-.37,-.06)]
    ]
    sail(tails[index],(profile[0][0]+.025,.005))
    crests=[
        [(-.27,.08),(-.18,.23),(-.06,.235),(.015,.13)],
        [(-.44,.14),(-.46,.36),(-.33,.39),(-.20,.45),(.01,.475),(.23,.40),(.31,.27)],
        [(-.45,.17),(-.45,.34),(-.36,.31),(-.32,.47),(-.22,.37),(-.15,.55),(-.07,.405),(.03,.56),(.12,.42),(.18,.51),(.26,.36)],
        [(-.09,.19),(-.005,.325),(.15,.355),(.19,.17)],
        [(-.39,.15),(-.35,.36),(-.21,.52),(-.06,.55),(.16,.455),(.25,.29)],
        [(-.46,.22),(-.42,.37),(-.34,.345),(-.26,.46),(-.15,.395),(-.04,.49),(.09,.435),(.18,.48),(.32,.35)],
        [(-.47,.065),(-.61,.30),(-.84,.51),(-1.05,.57),(-.69,.54),(-.40,.47),(-.14,.38),(.10,.29),(.24,.21)],
        [(-.31,.17),(-.46,.47),(-.24,.38),(-.29,.60),(-.085,.435),(.004,.65),(.09,.43),(.22,.56),(.24,.32)]
    ]
    sail(crests[index],(-.08,.10))
    if index==3:
        for j in range(4):
            x=-.58+j*.105
            y=.078+j*.024
            sail([(x-.045,y),(x+.03,y+.068),(x+.065,y)],(x,y-.018))
    if index in (4,6,7):
        ventrals={4:[(-.37,-.20),(-.36,-.38),(-.11,-.48),(.12,-.36)],6:[(-.45,-.06),(-.66,-.27),(-.88,-.49),(-.55,-.35),(-.23,-.26),(.11,-.17)],7:[(-.33,-.14),(-.45,-.41),(-.19,-.30),(-.22,-.50),(-.01,-.34),(.11,-.41),(.17,-.24)]}
        sail(ventrals[index],(-.08,-.09))

    def surface(x,fraction,side):
        a,b=next((a,b) for a,b in zip(profile,profile[1:]) if a[0]<=x<=b[0])
        t=(x-a[0])/(b[0]-a[0])
        offset,h,w=[a[k]+(b[k]-a[k])*t for k in (1,2,3)]
        return x,offset+fraction*h,side*(w*(1-fraction**2)**.5+.003)
    for sign in (-1,1):
        ex=[.30,.36,.43,.46,.31,.43,.31,.29][index]
        eye=surface(ex,.37,sign)
        r=[.035,.049,.053,.042,.051,.054,.052,.048][index]
        m.egg(eye,(r*1.3,r*1.22,.024),'e9d1a0',8)
        m.egg((ex+.005,eye[1],eye[2]+sign*.018),(r*.78,r*.82,.016),'1d3139',8)
        root=surface(.10,-.12,sign)
        m.polygon([root,(-.11,root[1]-.13,root[2]+sign*.125),(-.19,root[1]-.052,root[2]+sign*.11),surface(.04,.07,sign)],fin,(0,0,sign))
        if index in (2,3,4):
            marks={2:4,3:7,4:3}
            for j in range(marks[index]):
                x=-.36+j*(.54/marks[index])
                end=-.38 if index==2 else .0 if index==3 else -.60
                pts=[surface(x-.03,.79,sign),surface(x+.017,.78,sign),surface(x+.058,.31,sign),surface(x+.032,end,sign),surface(x+.01,.29,sign)]
                m.polygon(pts,back if index!=4 else accent,(0,0,sign))
        elif index==5:
            for j in range(14):
                x=-.50+(j%7)*.133+.032*(j//7)
                f=.37 if j<7 else -.24
                spot=surface(x,f+.08*sin(j*2.),sign)
                m.egg(spot,(.041+(j%3)*.009,.032+(j%2)*.01,.012),accent,6)
        elif index in (0,1,6,7):
            pattern={0:[(-.39,.03),(-.10,.13),(.19,.13)],1:[(-.35,.42),(-.10,.20),(.12,.35),(.31,.09)],6:[(-.54,.0),(-.34,.30),(-.12,.01),(.12,.33)],7:[(-.25,.04),(-.13,.29),(.0,.03),(.13,.26)]}
            points=pattern[index]
            for a,b in zip(points,points[1:]):
                m.limb(surface(*a,sign),surface(*b,sign),.013,.014,accent,5)
        if index in (1,2,5):
            lip=profile[-1]
            m.egg((lip[0]-.012,lip[1]-.048,sign*lip[3]*.42),(.081,.047,.067),flank,8)
    m.save(['sprat','wrasse','bass','mackerel','bream','grouper','moonfin','sunscale'][index])

if __name__=='__main__':
    skiff()
    for i in range(8): fish(i)

def shoreline():
    m=Model()
    ground_faces=[]; blockers=[]
    def ground_from(start):
        for i in range(start,len(m.pos),3):
            if m.norm[i][1]>.055:
                ground_faces.append([[round(v,4) for v in p] for p in m.pos[i:i+3]])
    def solid(x,z,rx,rz,round_shape=False,top=100):
        blockers.append([x,z,rx,rz,int(round_shape),top])
    def pine(x,y,z,h):
        if z>-30: solid(x,z,h*.065,h*.065,True)
        m.limb((x,y,z),(x+.04,y+h*.85,z),.065*h,.022*h,'70583f',6)
        palette=rng.choice([('315d56','447b64','629878'),('365953','52816a','72a278'),('386d67','559078','78a981')])
        for j in range(3):
            r=h*(.29-.053*j); base=y+h*(.19+.231*j)
            pts=[(x+r*(1 if i%2==0 else .76)*cos(i*pi/5+j),base+(.12 if i%2 else 0)*h,z+r*(1 if i%2==0 else .76)*sin(i*pi/5+j)) for i in range(10)]
            for i,a in enumerate(pts):
                m.polygon([a,pts[(i+1)%10],(x+.04*h,base+h*(.46-.055*j),z)],palette[j],(a[0]-x,.2,a[2]-z),.07)
    def isle(x,z,rx,rz,high):
        n=20
        angles=[i*2*pi/n for i in range(n)]
        rad=[rng.uniform(.86,1.1) for i in angles]; relief=[rng.uniform(-.19,.19) for i in angles]
        rings=[]
        for y,s,f in [(-.6,1.12,0),(.12,1.06,.25),(.33,.98,.5),(high*.69,.90,1),(high,.79,1),(high+.08,.69,.25)]:
            rings.append([(x+rx*s*r*cos(a),y+d*f,z+rz*s*r*sin(a)) for a,r,d in zip(angles,rad,relief)])
        start=len(m.pos)
        m.loft(rings,['c0a67d','e5c996','8b7771','ac9586','91a35e'],.075)
        for i in range(18):
            a=rng.random()*2*pi
            m.egg((x+rx*cos(a),.15,z+rz*sin(a)),(rng.uniform(.18,.73),rng.uniform(.16,.45),rng.uniform(.20,.61)),rng.choice(['9f9287','c8b69e','9b8d83']),7)
        ground_from(start)
        for i in range(55):
            a=rng.random()*2*pi; r=.68*rng.random()**.5; xx=x+r*rx*cos(a); zz=z+r*rz*sin(a)
            for j in range(3):
                v=j*2.1; m.polygon([(xx-.04,high+.09,zz),(xx+.07,high+.09,zz+.05),(xx+.11*cos(v),high+rng.uniform(.27,.44),zz+.1*sin(v))],rng.choice(['83974e','d0b870','bdc47b']),(0,1,0))
        for i in range(9):
            a=rng.random()*2*pi; r=.7
            m.egg((x+r*rx*cos(a),high+.12,z+r*rz*sin(a)),(.45,.32,.38),rng.choice(['92a962','aab260','768f62']),7)
    def cottage(x,y,z,w,wall,roof):
        # Overlapping timber siding and individually laid, salt-faded roof sheets.
        h=w*.63
        d=w*.85
        front=z+d*.5
        solid(x,z,w*.512,d*.516)
        is_market=abs(x+14)<.01 and abs(z+8.8)<.01
        planks=['90664a','ab7e57','9b7150','af855f','856249','a57c58']
        sheets=['61877f','77978b','73948d','587f79','839b88'] if roof!='566e7b' else ['778b89','657f80','829592','738d8e']
        m.box((x,y+h*.5,z),(w,h,d),'634e40')
        for j in range(8):
            yy=y+(j+.51)*h/8
            for side in [-1,1]:
                m.box((x,yy,z+side*d*.506),(w,h*.116,.04),planks[(j*3+j//2)%6])
                m.box((x+side*w*.504,yy,z),(.035,h*.115,d),planks[(j+3)%6])
        for k in [-1,1]:
            for side in [-1,1]:
                m.box((x+side*w*.482,y+h*.51,z+k*d*.51),(.067,h*1.02,.074),'644830')
            if is_market:
                continue
            m.polygon([(x-w*.50,y+h,z+k*d*.5),(x+w*.50,y+h,z+k*d*.5),(x,y+h+w*.39,z+k*d*.5)],'86664b',(0,0,k))
            for j in range(5):
                span=w*(1-(j+.52)/5)
                m.box((x,y+h+(j+.48)*w*.071,z+k*d*.50),(span,w*.069,.047),planks[(j+2)%6])
        if is_market:
            # Face the long roof slope toward the wharf, as on a working dock shed.
            ridge=y+h+w*.36
            for g in [-1,1]:
                xx=x+g*w*.5
                m.polygon([(xx,y+h,z-d*.50),(xx,y+h,z+d*.50),(xx,ridge,z)],'926f4f',(g,0,0))
            for side in [-1,1]:
                for j in range(11):
                    a=x-w*.59+j*w*.107
                    b=a+w*.109
                    eave=z+side*d*(.63+.022*sin(j*2.5))
                    def sheet(t,xx,lift=0):
                        return (xx,ridge+(y+h-.03-ridge)*t+lift,z+(eave-z)*t)
                    for band,(lo,hi) in enumerate([(0,.64),(.62,1.)]):
                        lift=.018 if band==0 else 0
                        m.polygon([sheet(lo,a,lift),sheet(lo,b,lift),sheet(hi,b,lift),sheet(hi,a,lift)],sheets[(j*2+band)%5],(0,1,side))
                    m.limb(sheet(0,a,.018),sheet(1,a,.01),.012,.014,'546e63',5)
                    if j in [2,6,9]:
                        m.polygon([sheet(t,xx,.027) for t,xx in [(.52,a+.02),(.53,b-.02),(.73,b-.04),(.78,a+.03)]],'a69372',(0,1,side))
                m.limb((x-w*.60,y+h-.025,z+side*d*.63),(x+w*.60,y+h-.025,z+side*d*.63),.045,.041,'79563a',5)
            m.limb((x-w*.61,ridge+.036,z),(x+w*.61,ridge+.036,z),.060,.048,'aa9671',7)
        else:
            for side in [-1,1]:
                m.limb((x,y+h+w*.39,front+.12),(x+side*w*.61,y+h-.02,front+.12),.041,.038,'6a513e',6)
                for j in range(8):
                    za=z-d*.64+j*d*.16
                    zb=za+d*.165
                    tip_x=x+side*w*(.61+.017*sin(j*3+side))
                    end=y+h-.045+.023*sin(j*5)
                    ridge=y+h+w*.39
                    def on_roof(t,b,up=0):
                        return (x+(tip_x-x)*t,ridge+(end-ridge)*t+up,b)
                    for band in range(2):
                        t0,t1=(0,.56) if band==0 else (.55,1)
                        lift=.017 if band==0 else 0
                        m.polygon([on_roof(t0,za,lift),on_roof(t0,zb,lift),on_roof(t1,zb,lift),on_roof(t1,za,lift)],sheets[(3*j+band+int(side))%len(sheets)],(side,1,0))
                        m.limb(on_roof(t0,za,lift),on_roof(t1,za,lift),.012,.014,'516c62',5)
                    if j in (2,6):
                        m.polygon([on_roof(a,b,.029) for a,b in [(.62,za+.024),(.64,zb-.031),(.83,zb-.04),(.81,za+.012)]],'a68e70',(side,1,0))
            m.limb((x,y+h+w*.4,z-d*.67),(x,y+h+w*.4,z+d*.67),.052,.047,'88755d',7)
        door=x if not is_market else x+w*.31
        m.box((door,y+h*.355,front+.043),(w*.29,h*.72,.07),'594b3a')
        for i in range(4):
            m.box((door+(i-1.5)*w*.064,y+h*.346,front+.09),(w*.061,h*.66,.026),'719384' if i%2 else '608273')
        m.limb((door-w*.11,y+.09,front+.113),(door+w*.11,y+h*.61,front+.113),.022,.022,'586f60',5)
        m.egg((door+w*.093,y+h*.30,front+.13),(.018,.023,.018),'d4b676',6)
        if abs(x+10.9)<.01:
            for side in [-1,1]:
                for row in range(4):
                    for j in range(8):
                        a=z-d*.64+j*d*.16
                        b=a+d*.154
                        t0=row*.25; t1=min(1.04,t0+.29+.024*sin(j*4+row))
                        def shake(t,zz):
                            return (x+side*w*.62*t,y+h+w*.39-(w*.39+.035)*t+.047-row*.006,zz)
                        m.polygon([shake(t0,a),shake(t0,b),shake(t1,b-.012),shake(t1,a)],['8c7862','a18b6e','877460','a08d73','938574'][(j*3+row)%5],(side,1,0))
            m.limb((x-w*.51,y+.05,front+.10),(x-w*.34,y+h*.89,front+.10),.034,.041,'63503f',5)
        for side in ([-1] if is_market else [-1,1]):
            xx=x+w*.31*side
            m.box((xx,y+h*.58,front+.050),(w*.23,h*.36,.076),'624e3e')
            m.box((xx,y+h*.59,front+.096),(w*.18,h*.27,.025),'405c60')
            m.box((xx,y+h*.59,front+.114),(.018,h*.28,.018),'ba996f')
            m.box((xx,y+h*.57,front+.114),(w*.185,.019,.018),'bd9d76')
            m.box((xx,y+h*.398,front+.103),(w*.26,.036,.146),'b28a61')
        if not is_market:
            # A red cork float and a coiled line hang beside the unlettered door.
            xx=x-w*.18
            m.limb((xx,y+h*.80,front+.10),(xx+.025,y+h*.52,front+.12),.010,.009,'c8b694',5)
            m.stack(xx+.025,y+h*.49,front+.125,[(-.06,.034,.034),(0,.045,.045),(.055,.031,.031)],['bd6650','e7cd96'],8)
            for turn in range(2):
                for j in range(12):
                    a=2*pi*j/12; b=2*pi*(j+1)/12
                    cx=x+w*.195; cy=y+h*.43
                    m.limb((cx+(.06+.015*turn)*cos(a),cy+.106*sin(a),front+.09),(cx+(.06+.015*turn)*cos(b),cy+.106*sin(b),front+.09),.009,.009,'c3a276',5)
        # Rough porch deck, crates and a coopered barrel.
        for j in range(6):
            m.box((x,y+.034,front+.07+j*.10),(w*1.04,.067,.094),planks[(j+3)%6])
        bx=x+w*.43; bz=front+.35
        solid(bx,bz,.177,.177,True)
        m.stack(bx,y+.08,bz,[(0,.157,.157),(.09,.18,.18),(.26,.18,.18),(.34,.153,.153)],['986a48','af8054','936d4d'],10)
        for dy in [.08,.26]:
            m.stack(bx,y+.08+dy,bz,[(0,.183,.183),(.028,.182,.182)],['53615b'],10)
        for j in range(2):
            xx=x-w*.43+j*.16
            solid(xx,front+.31,.15,.134)
            m.box((xx,y+.15+j*.11,front+.31),(.29,.17,.25),'8a6448')
            for row in [-1,1]:
                m.box((xx,y+.15+j*.11+row*.055,front+.445),(.30,.047,.021),'bc956c')
    isle(-12,-9,7.8,4.9,1.45)
    isle(10,-13,5.45,4.8,2.75)
    for x,z,w,wall,roof in [(-14,-8.8,2.3,'f2d7ac','ad5544'),(-10.9,-8.4,2,'c1d2bc','566e7b')]:
        cottage(x,1.55,z,w,wall,roof)
    for x,z,h in [(-16,-10.2,4),(-14,-11,4.7),(-10.4,-11.6,3.8),(-8,-10.9,3.1),(8,-13.7,3.1),(11.8,-14.3,4.8),(12.4,-12.4,3),(7.7,-12,2.1)]:
        pine(x,1.50 if x<0 else 2.85,z,h)
    x,y,z=10,2.84,-12.7
    m.stack(x,y,z,[(0,1.03,1.03),(.27,1.13,1.13),(.43,.88,.88),(1.65,.77,.77),(2.55,.69,.69),(3.72,.6,.6),(4.28,.57,.57),(4.4,.85,.85)],['806f65','f0d9b0','f4dfb8','be624c','f1ddbc','b95d49','344d54'],12)
    m.stack(x,y+4.4,z,[(0,.77,.77),(.12,.77,.77),(.18,.52,.52),(.83,.52,.52),(.87,.73,.73),(1.31,.11,.11),(1.52,.03,.03)],['354b50','526264','ffd17a','344c52','ac5e46','a67346'],12)
    for i in range(8):
        a=i*pi/4
        m.limb((x+.52*cos(a),y+4.53,z+.52*sin(a)),(x+.52*cos(a),y+5.25,z+.52*sin(a)),.035,.035,'34494f')
        p=(x+.79*cos(a),y+4.84,z+.79*sin(a)); q=(x+.79*cos(a+pi/4),y+4.84,z+.79*sin(a+pi/4))
        m.limb(p,q,.027,.027,'374d50'); m.limb((p[0],y+4.4,p[2]),p,.024,.024,'374d50')
    m.box((x,y+.58,z+.85),(.48,1.15,.08),'537272')
    for j in [1.5,3.35]:
        m.box((x,y+j,z+.74-(j-1.5)*.08),(.26,.38,.07),'45636c')
    solid(x,z,1.05,1.05,True)
    for j in range(4):
        for side in [-1,1]:
            zz=-6.45+j*2.08
            solid(-12+side*.64,zz,.11,.11,True,.91)
            m.limb((-12+side*.64,-.38,zz),(-12+side*.64,.91,zz),.12,.10,'775f4d')
            if j<3 and side<0:
                m.limb((-12.65,.86,zz),(-12.65,.66,zz+1.05),.027,.027,'ddc7a2')
                m.limb((-12.65,.66,zz+1.05),(-12.65,.86,zz+2.08),.027,.027,'ddc7a2')
    # Weathered cliff outcrops, low ridgeline groves and a harbor clothesline.
    for x,z,rx,rz,y in [(-12,-9,7.8,4.9,1.45),(10,-13,5.45,4.8,2.75)]:
        start=len(m.pos)
        for j in range(17):
            a=.08+j*.18
            r=rng.uniform(.88,.97)
            rx1=rng.uniform(.46,1.12)
            m.egg((x+cos(a)*rx*r,.42+rng.uniform(-.08,.20),z+sin(a)*rz*r),(rx1,rng.uniform(.29,.73),rx1*.72),rng.choice(['b89982','97887f','d4b596','bca58a']),7)
        ground_from(start)
        for j in range(18):
            a=rng.uniform(pi+.15,2*pi-.15); r=rng.uniform(.35,.69)
            pine(x+r*rx*cos(a),y+.04,z+r*rz*sin(a),rng.uniform(1.35,3.45))
        for j in range(24):
            a=rng.uniform(0,pi); r=rng.uniform(.55,.71)
            xx=x+r*rx*cos(a); zz=z+r*rz*sin(a)
            m.egg((xx,y+.25,zz),(.19,.18,.15),rng.choice(['b6b477','e3ae79','cc925f','c2bf85']),6)
    for x in [-12.68,-11.32]:
        solid(x,-2.4,.061,.061,True)
        m.limb((x,.63,-2.4),(x,2.02,-2.4),.061,.045,'826749')
    for j in range(6):
        x=-12.67+j*.23; y=1.99-.15*sin(pi*j/6)
        m.limb((x,y,-2.4),(x+.23,1.99-.15*sin(pi*(j+1)/6),-2.4),.014,.014,'836948',5)
        m.polygon([(x,y,-2.4),(x+.18,y-.012,-2.40),(x+.095,y-.24,-2.39)],['c97453','e9c278','629d95'][j%3],(0,0,1))
    # Round deciduous crowns break up the conifer skyline. Sparse warm leaves
    # lead the eye from the cottages across to the ochre lighthouse windows.
    for x,y,z,h,canopy in [(-16,1.53,-8,2.8,'be945a'),(-10.6,1.53,-10.5,3.0,'c19250'),(-7.8,1.50,-9.7,2.15,'8ca966'),(8.1,2.82,-14.3,3.6,'a3a55e'),(11.8,2.82,-13.1,2.3,'d39b52')]:
        solid(x,z,.12,.12,True)
        m.limb((x,y,z),(x+.1,y+h*.80,z),.12,.07,'805c45')
        for j in range(6):
            a=j*2.4
            xx=x+.48*cos(a); zz=z+.37*sin(a)
            m.limb((x,y+h*.48,z),(xx,y+h*.83,zz),.065,.035,'805c45')
            m.egg((xx,y+h*(.8+.08*sin(j)),zz),(.70,.8,.62),canopy,8)
        m.egg((x,y+h+.25,z),(.8,.85,.72),canopy,9)
    isle(17,6,4.9,4.1,1.15)
    for xx,zz,hh in [(15.6,4.8,3.5),(17.3,4.6,4.2),(18.5,5,2.9),(19,6.6,2.2),(14.9,6,2.1)]:
        pine(xx,1.25,zz,hh)
    # Piers follow the same graded approaches used by the foot controller.
    for xx,zz,rz,deck in [(-12,-9,4.9,1.55),(10,-13,4.8,2.85),(17,6,4.1,1.25)]:
        end=0 if xx==-12 else zz+rz+2.1
        start=zz+rz*.47
        num=math.ceil((end-start)/.22)
        for j in range(num+1):
            z0=start+(end-start)*j/num
            f=max(0,min(1,(zz+rz*1.30-z0)/(rz*.43)))
            crown=max(0,min(1,(z0-zz-rz*.48)/(rz*.34)))
            y=.64+(deck+.12*crown-.64)*f
            m.box((xx,y-.038,z0),(1.28,.075,(end-start)/num+.008),['bc9168','caa179','b78e69'][j%3])
            if j>0 and j%7==0:
                for side in [-1,1]:
                    solid(xx+side*.6,z0,.06,.06,True,y+.21)
                    m.limb((xx+side*.6,-.15,z0),(xx+side*.6,y+.21,z0),.063,.052,'7b604b')
    for dest in [(-14.1,-6.68),(-10.90,-7.05)]:
        for j in range(1,7):
            f=j/6
            xx=-12+(dest[0]+12)*f; zz=-6.48+(dest[1]+6.48)*f
            m.egg((xx,1.55,zz),(.21,.056,.13),'d6c59b',7)
    # Sloped lean-to over the counter and a painted plank on two iron straps.
    for j in range(10):
        xa=-15.13+j*.222
        m.polygon([(xa,2.92,-7.95),(xa+.226,2.92,-7.95),(xa+.226,2.59,-7.03),(xa,2.59,-7.03)],['738e7b','88a18a','688778'][j%3],(0,1,1))
    for xx in [-14.70,-13.40]:
        m.limb((xx,3.40,-7.08),(xx,2.55,-7.14),.033,.033,'705741')
    m.box((-14.05,3.11,-7.09),(2.10,.42,.084),'724f39')
    for j in range(3):
        m.box((-14.05,2.98+j*.13,-7.03),(2.02,.124,.032),['42675e','486b5f','436459'][j])
    for yy in [2.938,3.281]:
        m.box((-14.05,yy,-6.995),(1.96,.018,.012),'cfb57e')
    for xx in [-14.98,-13.12]:
        m.egg((xx,3.11,-6.994),(.028,.03,.014),'e6cd93',7)
    for xx in [-15,-13.2]:
        solid(xx,-7.13,.045,.045,True)
        m.limb((xx,1.52,-7.13),(xx,2.65,-7.13),.035,.035,'89674c')
    solid(-14.05,-7.15,.97,.245)
    m.box((-14.05,1.79,-7.15),(1.80,.43,.38),'956848')
    m.box((-14.05,2.02,-7.15),(1.92,.07,.47),'dbb282')
    # A weathered crate replaces the loose faceted wares on the counter.
    m.box((-14.61,2.11,-7.14),(.44,.12,.29),'926f4c')
    for j in [-1,1]:
        m.box((-14.61,2.19,-7.14+j*.15),(.46,.08,.032),'bf9a69')
    # Layered headlands close the bay across the horizon.
    for row,(zz,hh,palette) in enumerate([(-86,11,['acc0c4','b5c7c8']),(-63,8,['9bb09c','adbd9e']),(-42,5,['83946d','79946e'])]):
        pts=[]
        for i in range(30):
            xx=-116+i*8.1; h=hh*(.35+.32*sin(i*1.26+row)+.27*cos(i*.59)+rng.uniform(.02,.35))
            pts.append((xx,h,zz+rng.uniform(-2,2)))
        for i in range(len(pts)-1):
            a,b=pts[i:i+2]; mid=((a[0]+b[0])/2,max(.4,(a[1]+b[1])*.26),zz+6+rng.uniform(0,3))
            for tri in [[a,b,mid],[a,mid,(a[0],-.5,zz+9)],[b,(b[0],-.5,zz+9),mid],[(a[0],-.5,zz+9),mid,(b[0],-.5,zz+9)]]:
                m.polygon(tri,rng.choice(palette),(0,1,1),.05)
    for i in range(64):
        pine(rng.uniform(-56,55),-.12,rng.uniform(-39,-33),rng.uniform(1.2,3.5))
    m.save('bellwater_headlands')
    # Rim shrubs and bushes can land on a pier ramp or a path; take those back out (see clear_walkways.py).
    import sys; sys.path.insert(0,str(Path(__file__).resolve().parent))
    import clear_walkways; clear_walkways.main()
    (OUT/'coast_walk.json').write_text(json.dumps({'faces':ground_faces,'obstacles':blockers},separators=(',',':')))

if __name__=='__main__': shoreline()

def cabin_room():
    """A cutaway of the fisher's room, with the front wall open to the camera."""
    m=Model()
    timbers=['a97850','b3885d','ad7b53','976b4d','bb9066']
    # Split both the floor slab and the planks at the hatch perimeter. Before
    # the basement is built the missing pieces are a separate, removable plug.
    plug=Model()
    def floor_piece(x,y,z,w,h,d,color):
        def split(center,size,lo,hi):
            a,b=center-size/2,center+size/2
            edges=[a]+[v for v in (lo,hi) if a<v<b]+[b]
            return [((u+v)/2,v-u) for u,v in zip(edges,edges[1:])]
        for cx,width in split(x,w,-1.84,-1.06):
            for cz,depth in split(z,d,.85,1.51):
                part=plug if -1.84<cx<-1.06 and .85<cz<1.51 else m
                part.box((cx,y,cz),(width,h,depth),color)
    floor_piece(0,-.14,0,5.0,.28,4.05,'6d503d')
    for j in range(16):
        z=-1.9+j*.245
        for i in range(3):
            floor_piece(-1.62+i*1.62,.014,z,1.61,.041,.239,timbers[(i*3+j)%5])
    plug.save('shack_floor_insert')
    # Timber lining in deepening shade, with the upper rungs visible from above.
    for k,color in enumerate(['493121','30221c','20191a','151416']):
        y=-.11-.22*k
        for side in (-1,1):
            m.box((-1.45+.365*side,y,1.18),(.05,.22,.66),color)
            m.box((-1.45,y,1.18+.31*side),(.68,.22,.04),color)
    m.box((-1.45,-.89,1.18),(.78,.04,.66),'0e1116')
    for side in (-1,1):
        m.box((-1.71,-.43,1.18+.24*side),(.06,.85,.055),'855637')
    for k in range(3):
        m.box((-1.68,-.085-k*.34,1.18),(.065,.044,.48),['bf8952','7b5236','483323'][k])
    for j in range(12):
        y=.13+j*.21
        m.box((0,y,-1.96),(4.95,.201,.12),timbers[(j+2)%5])
        m.box((-2.45,y,0),(.105,.201,3.94),timbers[(j+1)%5])
        if j<3: m.box((2.45,y,0),(.105,.201,3.94),timbers[j])
    for x in [-2.40,0,2.40]:
        m.box((x,1.29,-1.85),(.12,2.58,.16),'6c4e39')
    m.box((0,2.55,-1.88),(5.0,.16,.19),'74553c')
    m.box((-2.43,2.55,0),(.18,.16,4.08),'74553c')
    # Bedstead with turned posts, a pillow and a folded woven quilt.
    bx,bz=-1.39,-.49
    for dx in [-.56,.56]:
        for dz in [-1.01,1.01]:
            y=.40 if dz<0 else .28
            m.box((bx+dx,y,bz+dz),(.11,y*2,.11),'744c34')
            m.egg((bx+dx,2*y+.035,bz+dz),(.086,.095,.086),'b28755',8)
    m.box((bx,.45,bz-1.01),(1.14,.68,.11),'916542')
    m.box((bx,.29,bz),(1.26,.17,2.11),'84593c')
    m.box((bx,.45,bz),(1.20,.18,2.02),'e5d1a5')
    m.egg((bx,.576,bz-.67),(.46,.12,.23),'f5e3bf',12)
    m.box((bx,.565,bz+.28),(1.24,.11,1.40),'437975')
    for j in range(5):
        m.box((bx,.627,bz+.64+j*.057),(1.23,.01,.026),['d5b777','6c9d92'][j%2])
    m.box((bx,.64,bz-.40),(1.23,.075,.14),'8eb3a1')
    # Woven rug, shelf, window frame and small bedside oil lantern.
    # Rush mat and an upturned slatted bait crate under the lantern.
    for j in range(26):
        z=-.09+j*.052
        m.limb((-.60+.025*sin(j),.052,z),(.82+.025*cos(j),.052,z+.01),.028,.028,['a29063','ab976c','a69162'][j%3],5)
    for x in [.50,1.17]:
        for z in [-1.63,-1.12]: m.box((x,.34,z),(.09,.64,.09),'715941')
    for j in range(4):
        for z in [-1.65,-1.09]: m.box((.84,.11+j*.15,z),(.84,.12,.045),'927450')
        for x in [.44,1.24]: m.box((x,.11+j*.15,-1.37),(.04,.12,.56),'80674b')
    for j in range(5): m.box((.49+j*.176,.69,-1.38),(.168,.11,.66),'b5946c')
    lx,lz=.79,-1.38
    m.stack(lx,.75,lz,[(0,.16,.16),(.05,.18,.18),(.10,.12,.12),(.31,.14,.14),(.35,.18,.18),(.42,.064,.064)],['665946','b49356','ffcb78','8a7249','625742'],10)
    for dx in [-.12,.12]:
        m.limb((lx+dx,.84,lz+.045),(lx+dx,1.10,lz+.045),.017,.017,'695942',6)
    for j in range(10):
        a,b=pi*j/10,pi*(j+1)/10
        m.limb((lx+.12*cos(a),1.13+.16*sin(a),lz),(lx+.12*cos(b),1.13+.16*sin(b),lz),.014,.014,'645843',5)
    m.box((-.87,1.66,-1.865),(.91,.84,.075),'684d3c')
    m.box((-.87,1.66,-1.81),(.76,.69,.045),'819d9e')
    m.box((-.87,1.66,-1.77),(.04,.70,.025),'d0aa76')
    m.box((-.87,1.66,-1.76),(.78,.045,.025),'d0aa76')
    m.box((1.41,1.88,-1.72),(1.47,.075,.37),'7b583b')
    # A lidded tin, a cork float and a handwoven creel on the shelf.
    m.stack(1.72,1.93,-1.7,[(0,.085,.085),(.17,.085,.085),(.19,.091,.091)],['659387','99885e'],9)
    m.egg((1.42,2.015,-1.7),(.062,.085,.06),'bc684e',9)
    m.stack(1.0,1.92,-1.7,[(0,.12,.095),(.16,.16,.12),(.19,.14,.11)],['ae885d','d1ab77'],10)
    for j in range(3):
        m.stack(1.0,1.94+j*.046,-1.7,[(0,.144+j*.005,.111+j*.004),(.014,.146+j*.005,.111+j*.004)],['93724d'],10)
    # A mending net droops between two pegs on the port wall.
    def knot(i,j):
        t=i/10
        return (-2.35+.05*sin(pi*t),2.29-.30*sin(pi*t)-j*.14,-1.36+i*.25+j*.023)
    for i in range(10):
        a,b=knot(i,0),knot(i+1,0)
        m.limb(a,b,.022,.022,'b59665',6)
        for j in range(6):
            m.limb(knot(i,j),knot(i+1,j+1),.009,.009,'a78e63',4)
            m.limb(knot(i+1,j),knot(i,j+1),.009,.009,'b39e70',4)
        if i%2==0: m.egg(a,(.045,.061,.085),'b48955',7)
    # A rack of two long oars and a tarred rope coil.
    for i in range(2):
        x=.42+i*.32
        m.limb((x,.25,-1.82),(x+.21,2.27,-1.82),.034,.027,'ad8a5e',8)
        m.egg((x+.015,.42,-1.82),(.109,.32,.048),['82978b','b18961'][i],8)
    for i in range(3):
        for j in range(20):
            a,b=2*pi*j/20,2*pi*(j+1)/20
            r=.23-.032*i
            m.limb((1.82+r*cos(a),.10,1.32+r*sin(a)),(1.82+r*cos(b),.10,1.32+r*sin(b)),.02,.02,'ac946c',6)
    for i in range(3):
        x=1.69+i*.14; y=1.24-.09*i
        m.limb((x,1.87,-1.67),(x,y+.12,-1.67),.012,.012,'a88c60',5)
        m.stack(x,y,-1.67,[(-.11,.045,.045),(0,.075,.075),(.10,.060,.06),(.14,.03,.03)],['aa6548','e0c9a3','ab704c'],8)
    m.save('fishers_room')

if __name__=='__main__': cabin_room()

def provisions():
    m=Model()
    m.egg((0,.115,0),(.26,.13,.115),'cc9255',14)
    for i in range(4):
        x=-.135+i*.085
        m.limb((x-.028,.218,-.033),(x+.027,.222,.044),.013,.012,'f6d29a',6)
    m.save('bread')
    m=Model()
    m.stack(0,0,0,[(0,.081,.081),(.025,.102,.102),(.24,.102,.102),(.30,.064,.064),(.36,.05,.05)],['467c80','65aaa8','7db7ac','6ca49a'],12)
    m.stack(0,.36,0,[(0,.058,.058),(.061,.056,.056)],['bb9268'],12)
    m.stack(0,.085,0,[(0,.104,.104),(.092,.104,.104)],['eadbb6'],12)
    m.save('water_flask')
    m=Model()
    m.box((0,.032,0),(.70,.05,.45),'315956')
    for x in [-.33,.33]: m.box((x,.205,0),(.04,.30,.45),'43807b')
    for z in [-.205,.205]: m.box((0,.205,z),(.62,.30,.04),'48817a')
    for x in [-.22,.22]: m.box((x,.31,.241),(.058,.105,.035),'c4a775')
    m.save('cooler')
    lid=Model()
    lid.box((0,0,.24),(.74,.066,.48),'f0dec0')
    lid.save('cooler_lid')

def cat(asleep):
    m=Model()
    fur='c78048'; stripes='915b39'; cream='efcf9e'
    m.egg((0,.21,0),(.235,.185,.34),fur,12)
    for side in [-1,1]:
        for j in [-1,1]:
            m.egg((side*.13,.085,j*.18),(.078,.073,.113),cream)
    cx=.075 if asleep else 0; cy=.26 if asleep else .48; cz=.15 if asleep else .21
    m.egg((cx,cy,cz),(.183,.156,.169),fur,12)
    for side in [-1,1]:
        xx=cx+side*.109
        m.stack(xx,cy+.108,cz,[(0,.092,.067),(.16,.009,.006)],[stripes],3)
        m.polygon([(xx-.048,cy+.126,cz+.052),(xx+.048,cy+.126,cz+.052),(xx,cy+.232,cz+.015)],'d79e80',(0,0,1))
        m.egg((cx+side*.069,cy+.012,cz+.143),(.027,.006 if asleep else .026,.013),'354237')
        m.egg((cx+side*.042,cy-.046,cz+.152),(.054,.042,.027),cream)
        for j in [-1,1]:
            m.limb((cx+side*.064,cy-.043,cz+.172),(cx+side*.206,cy-.043+j*.022,cz+.191),.004,.002,cream,4)
    m.egg((cx,cy-.028,cz+.182),(.026,.016,.014),'8c5446')
    for j in range(4):
        zz=-.24+j*.095
        m.limb((-.145,.339,zz),(0,.40,zz+.022),.021,.022,stripes,6)
        m.limb((0,.40,zz+.022),(.15,.334,zz+.009),.022,.013,stripes,6)
    pts=[(0,.20,-.23),(.11,.21,-.36),(.25,.20,-.33),(.29,.17,-.13),(.28,.15,.08),(.21,.15,.19)] if asleep else [(0,.20,-.23),(-.05,.28,-.39),(-.12,.44,-.47),(-.13,.59,-.47),(-.08,.64,-.44)]
    for j,(a,b) in enumerate(zip(pts,pts[1:])):
        m.limb(a,b,.062-j*.005,.058-j*.005,fur if j%2==0 else stripes,9)
    m.save('cat_curled' if asleep else 'cat_tabby')

if __name__=='__main__':
    provisions()
    cat(False)
    cat(True)
