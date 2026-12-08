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
    m.box((-.91,.37,-.45),(.45,.28,.34),'409490')
    m.box((-.91,.52,-.45),(.48,.055,.36),'f2daa6')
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
    m.stack(0,1.66,0,[(0,.42,.36),(.045,.43,.37),(.065,.29,.26),(.21,.24,.23),(.25,.18,.17)],['c08249','edc98a','e9bc77','f7d9a0'],16)
    m.stack(0,1.73,0,[(0,.29,.26),(.056,.27,.252)],['99603b'],16)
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
    m.stack(0,1.75,0,[(0,.29,.27),(.16,.23,.22)],['436c67'],12)
    m.save('fishmonger')

def fish(index):
    m=Model()
    back,side,belly,fin=[('527b88','9dc9c0','e6dcb5','cf985d'),('8a4a50','d98655','f8ce8b','ad5550'),('355951','799c67','d0bd78','c99048'),('355e76','73adab','e3e1c0','608caa'),('754c47','db916d','e8cc9d','bb6a54'),('2b5465','63a8ac','dccb99','ac975e'),('4d4777','aaa2d0','c4dce7','8b7db4'),('936227','f1bd53','f8df9d','d58239')][index]
    height=[.23,.36,.33,.20,.31,.32,.22,.39][index]
    rings=[]
    for x,r in [(-.72,.12),(-.47,.56),(-.1,1),(.25,.90),(.49,.55),(.62,.13)]:
        rings.append([(x,height*r*cos(i*pi/5),.19*r*sin(i*pi/5)) for i in range(10)])
    for a,b in zip(rings,rings[1:]):
        for i in range(10):
            j=(i+1)%10; y=(a[i][1]+a[j][1])/2
            m.polygon([a[i],a[j],b[j],b[i]],back if y>.07 else belly if y<-.08 else side,(0,y,a[i][2]),.025)
    def finshape(coords): m.polygon(coords,fin,(0,.1,1))
    finshape([(-.67,0,0),(-1.02,.28,0),(-.94,0,.03),(-1.02,-.24,0)])
    finshape([(-.37,.10,0),(-.2,height*1.6,0),(.12,height*.93,0)])
    for s in [-1,1]:
        finshape([(.11,0,s*.19),(-.19,-.12,s*.35),(-.09,-.12,s*.14)])
        m.egg((.37,.073,.136*s),(.069,.068,.037),'f1d49a',8)
        m.egg((.38,.079,.164*s),(.041,.042,.02),'182f35',8)
        for j in range(4):
            x=-.32+j*.15
            m.egg((x,.075,s*(.153+.023*sin(j))),(.027,.052,.021),fin,6)
    length=[1,1,1,1.26,1.07,1.34,1.56,1.11][index]
    if index==3:
        for j in range(5):
            m.limb((-.32+j*.15,.16,.08),(-.38+j*.15,.03,.18),.022,.01,back,5)
    if index in [5,6,7]:
        finshape([(-.38,.12,0),(-.39,height*1.80,0),(-.01,height*1.12,0)])
    m.pos=[(x*length,y,z) for x,y,z in m.pos]
    m.save(['sprat','wrasse','bass','mackerel','bream','grouper','moonfin','sunscale'][index])

if __name__=='__main__':
    skiff()
    for i in range(8): fish(i)

def shoreline():
    m=Model()
    def pine(x,y,z,h):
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
        m.loft(rings,['c0a67d','e5c996','8b7771','ac9586','91a35e'],.075)
        for i in range(18):
            a=rng.random()*2*pi
            m.egg((x+rx*cos(a),.15,z+rz*sin(a)),(rng.uniform(.18,.73),rng.uniform(.16,.45),rng.uniform(.20,.61)),rng.choice(['9f9287','c8b69e','9b8d83']),7)
        for i in range(55):
            a=rng.random()*2*pi; r=.68*rng.random()**.5; xx=x+r*rx*cos(a); zz=z+r*rz*sin(a)
            for j in range(3):
                v=j*2.1; m.polygon([(xx-.04,high+.09,zz),(xx+.07,high+.09,zz+.05),(xx+.11*cos(v),high+rng.uniform(.27,.44),zz+.1*sin(v))],rng.choice(['83974e','d0b870','bdc47b']),(0,1,0))
        for i in range(9):
            a=rng.random()*2*pi; r=.7
            m.egg((x+r*rx*cos(a),high+.12,z+r*rz*sin(a)),(.45,.32,.38),rng.choice(['92a962','aab260','768f62']),7)
    def cottage(x,y,z,w,wall,roof):
        h=w*.71; d=w*.84
        m.box((x,y+h/2,z),(w,h,d),wall)
        for k in [-1,1]:
            zz=z+k*d*.51
            m.polygon([(x-w*.5,y+h,zz),(x+w*.5,y+h,zz),(x,y+h*1.72,zz)],wall,(0,0,k))
        for side in [-1,1]:
            a=x+side*w*.60
            m.polygon([(a,y+h*.94,z-d*.62),(a,y+h*.94,z+d*.62),(x,y+h*1.76,z+d*.62),(x,y+h*1.76,z-d*.62)],roof,(side,1,0))
            m.limb((x,y+h*1.76,z+d*.62),(a,y+h*.94,z+d*.62),.047,.047,'f4ddac',5)
        m.box((x+w*.25,y+h*1.58,z-d*.16),(w*.12,h*.6,w*.13),'ae7460')
        m.box((x,y+h*.27,z+d*.51),(w*.21,h*.55,.07),'557e78')
        for s in [-1,1]:
            xx=x+s*w*.31; zz=z+d*.518
            m.box((xx,y+h*.57,zz),(w*.23,h*.39,.06),'f6e2af')
            m.box((xx,y+h*.57,zz+.038),(w*.18,h*.30,.02),'547f83')
            m.box((xx,y+h*.57,zz+.052),(.035,h*.31,.018),'f6e2af')
        m.egg((x,y+h*1.16,z+d*.52),(.11,.12,.03),'547f83')
    isle(-12,-9,7.8,4.9,1.45)
    isle(10,-13,5.45,4.8,2.75)
    for x,z,w,wall,roof in [(-14,-8.8,2.3,'f2d7ac','ad5544'),(-10.9,-8.4,2,'c1d2bc','566e7b'),(-8.3,-9.0,1.65,'ecd4ab','b46349')]:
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
    cottage(8.45,y,-12.9,1.4,'f2d9ad','9c5748')
    for j in range(4):
        for side in [-1,1]:
            zz=-6.45+j*2.08
            m.limb((-12+side*.64,-.38,zz),(-12+side*.64,.91,zz),.12,.10,'775f4d')
            if j<3 and side<0:
                m.limb((-12.65,.86,zz),(-12.65,.66,zz+1.05),.027,.027,'ddc7a2')
                m.limb((-12.65,.66,zz+1.05),(-12.65,.86,zz+2.08),.027,.027,'ddc7a2')
    # Weathered cliff outcrops, low ridgeline groves and a harbor clothesline.
    for x,z,rx,rz,y in [(-12,-9,7.8,4.9,1.45),(10,-13,5.45,4.8,2.75)]:
        for j in range(17):
            a=.08+j*.18
            r=rng.uniform(.88,.97)
            rx1=rng.uniform(.46,1.12)
            m.egg((x+cos(a)*rx*r,.42+rng.uniform(-.08,.20),z+sin(a)*rz*r),(rx1,rng.uniform(.29,.73),rx1*.72),rng.choice(['b89982','97887f','d4b596','bca58a']),7)
        for j in range(18):
            a=rng.uniform(pi+.15,2*pi-.15); r=rng.uniform(.35,.69)
            pine(x+r*rx*cos(a),y+.04,z+r*rz*sin(a),rng.uniform(1.35,3.45))
        for j in range(24):
            a=rng.uniform(0,pi); r=rng.uniform(.55,.71)
            xx=x+r*rx*cos(a); zz=z+r*rz*sin(a)
            m.egg((xx,y+.25,zz),(.19,.18,.15),rng.choice(['b6b477','e3ae79','cc925f','c2bf85']),6)
    for x in [-12.68,-11.32]:
        m.limb((x,.63,-2.4),(x,2.02,-2.4),.061,.045,'826749')
    for j in range(6):
        x=-12.67+j*.23; y=1.99-.15*sin(pi*j/6)
        m.limb((x,y,-2.4),(x+.23,1.99-.15*sin(pi*(j+1)/6),-2.4),.014,.014,'836948',5)
        m.polygon([(x,y,-2.4),(x+.18,y-.012,-2.40),(x+.095,y-.24,-2.39)],['c97453','e9c278','629d95'][j%3],(0,0,1))
    # Round deciduous crowns break up the conifer skyline. Sparse warm leaves
    # lead the eye from the cottages across to the ochre lighthouse windows.
    for x,y,z,h,canopy in [(-16,1.53,-8,2.8,'be945a'),(-10.6,1.53,-10.5,3.0,'c19250'),(-7.8,1.50,-9.7,2.15,'8ca966'),(8.1,2.82,-14.3,3.6,'a3a55e'),(11.8,2.82,-13.1,2.3,'d39b52')]:
        m.limb((x,y,z),(x+.1,y+h*.80,z),.12,.07,'805c45')
        for j in range(6):
            a=j*2.4
            xx=x+.48*cos(a); zz=z+.37*sin(a)
            m.limb((x,y+h*.48,z),(xx,y+h*.83,zz),.065,.035,'805c45')
            m.egg((xx,y+h*(.8+.08*sin(j)),zz),(.70,.8,.62),canopy,8)
        m.egg((x,y+h+.25,z),(.8,.85,.72),canopy,9)
    for j in range(6):
        cottage(-18+j*3.4,.35,-32.8+.72*sin(j),1.4+.3*sin(j),['e9cfaa','ced5ba'][j%2],['a65f4c','657d84'][j%2])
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
            if j%7==0:
                for side in [-1,1]:
                    m.limb((xx+side*.6,-.15,z0),(xx+side*.6,y+.21,z0),.063,.052,'7b604b')
    for dest in [(-14.1,-6.68),(-10.90,-7.05)]:
        for j in range(1,7):
            f=j/6
            xx=-12+(dest[0]+12)*f; zz=-6.48+(dest[1]+6.48)*f
            m.egg((xx,1.55,zz),(.21,.056,.13),'d6c59b',7)
    # Merchant's striped awning, counter, fish crates and bottles.
    for j in range(7):
        xx=-14.95+j*.28
        m.box((xx,2.64,-7.55),(.29,.09,.88),['5c9489','f0d9ae'][j%2])
        m.box((xx,2.54,-7.1),(.29,.17,.045),['5c9489','f0d9ae'][j%2])
    for xx in [-15,-13.2]:
        m.limb((xx,1.52,-7.13),(xx,2.65,-7.13),.035,.035,'89674c')
    m.box((-14.05,1.79,-7.15),(1.80,.43,.38),'956848')
    m.box((-14.05,2.02,-7.15),(1.92,.07,.47),'dbb282')
    for j in range(7):
        xx=-14.76+j*.22
        m.egg((xx,2.11,-7.11),(.085,.067,.14),'e3b467' if j<4 else '70a598')
    m.box((-10.83,1.68,-7.38),(.7,.25,.23),'996643')
    for j in range(5):
        m.egg((-11.11+j*.135,1.9,-7.38),(.09,.12,.09),'cf7967')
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

if __name__=='__main__': shoreline()
