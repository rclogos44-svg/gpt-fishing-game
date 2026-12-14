"""Lantern Isle. Local origin matches Map.LIGHT, with the pier facing south."""
from math import sin, cos, pi
from townsfolk import Model, legs, body, head, flat_cap

m=Model()
red,cream,iron,oak='bf513c','f6e4bc','273f46','8d5b40'
def roundhouse(y,levels,colors,n=16):
    m.stack(-1,y,-1.6,[(a,r,r) for a,r in levels],colors,n)

# A grassy crown above the granite tide line.
m.stack(0,0,0,[(-2,9,9),(.2,8.35,8.35),(.95,7.7,7.7),(1.25,7.5,7.5)],
        ['777576','998675','91a755','9cb461'],24,.075)
for i in range(31):
    a=i*2*pi/31
    if sin(a)>.95: continue
    r=8.15+.38*sin(i*17)
    m.egg((r*cos(a),.12,r*sin(a)),(.7+.34*cos(i),.64+.46*sin(i*3.4),.84),['776c64','958476','b3a28b'][i%3],6)
for x,z,h in [(-5,1,3.3),(-4,-3.7,4.4),(4.9,-2.7,3.5),(5.6,-.9,2.5),(2,-5.3,4.8)]:
    m.stack(x,1.25,z,[(0,.16,.16),(1.4,.1,.1)],[oak],7)
    for k in range(3):
        w=(.29-.05*k)*h
        m.stack(x,1.25+h*(.18+.22*k),z,[(0,w,w),(.5*h,.02,.02)],['29584b','38705a','528462'][k:k+1],8)
for i in range(35):
    a=i*2.4
    r=5.25+1.6*cos(5*i)
    x,z=r*cos(a),r*sin(a)
    if abs(x)<1.6 or (x>0 and z>0 and x<3): continue
    m.egg((x,1.37,z),(.49,.31,.42),['638749','789545','c68a45'][i%3],6)
    for j in range(3):
        m.egg((x+.25*cos(j*2),1.61,z+.21*sin(j*2)),(.08,.09,.08),cream if i%2 else 'ffbf44',5)
for j in range(9):
    m.stack(-.8+j*.1,1.252+j*.001,1.1+j*.6,[(0,.85,.38),(.012,.84,.36)],['c9aa77'],8)
roundhouse(1.25,[(0,2.4),(.5,2.32),(.55,2.15),(2.9,1.99),(5.1,1.76),(7.3,1.56),(9.5,1.36),(9.65,1.7),(9.9,1.78)],['71635a',iron,cream,red,cream,red,cream,iron])
m.box((-1,2.8,.49),(1.28,2.2,.25),iron)
m.box((-1,2.77,.64),(1.03,2.01,.08),'42665f')
m.egg((-.67,2.8,.72),(.085,.085,.06),'ffbf57',7)
for k in range(3):
    m.box((-1,1.34+k*.14,1.17-k*.22),(1.68,.18,1.12),'908275')
for y,r in [(5.1,1.93),(7.45,1.71),(9.65,1.51)]:
    for dx,dz in [(0,1),(1,0),(-1,0)]:
        m.box((-1+r*dx,y,-1.6+r*dz),(.42 if dz else .15,.72,.42 if dx else .15),iron)
roundhouse(11.15,[(0,1.3),(.38,1.28),(.42,1.16),(1.94,1.16),(2,1.47),(2.15,1.47),(3,.14),(3.55,.035)],[iron,cream,'ffc055',iron,red,red,iron],12)
for i in range(12):
    a=i*pi/6
    x,z=cos(a),sin(a)
    m.limb((-1+1.18*x,11.51,-1.6+1.18*z),(-1+1.18*x,13.15,-1.6+1.18*z),.052,.052,iron,5)
    p=(-1+1.7*x,12,-1.6+1.7*z)
    m.limb((p[0],11.13,p[2]),p,.04,.04,iron,5)
    m.limb(p,(-1+1.7*cos(a+pi/6),12,-1.6+1.7*sin(a+pi/6)),.043,.043,iron,5)
for j in range(22):
    m.box((0,1.19,6.15+j*.32),(2.5,.16,.308),['b17a50','c98c58','b68052'][j%3])
for x in (-1.14,1.14):
    for z in (7.5,9.95,12.7):
        m.stack(x,-.45,z,[(0,.13,.13),(2,.13,.13),(2.06,.14,.14)],[oak,cream],8)
        m.stack(x,1.34,z,[(0,.15,.15),(.09,.15,.15)],['d6af71'],8)
m.save('lantern_isle')
m=Model()
legs(m,'36465a','2c3946','382f29')
body(m,'bd5035','db6a39','ad7050','down')
head(m,'ad7050',beard='eee4cb')
flat_cap(m,'253e4c','e0ae49')
for y in (.86,1.,1.14):
    for x in (-.09,.09): m.egg((x,y,.21),(.029,.03,.024),'ffd37a',6)
m.save('keeper')
