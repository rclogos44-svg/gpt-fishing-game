"""Low-poly yard grill close-up and serving tools. Run with python tools/grill_table.py."""
import random
from math import sin, cos, tau
import model_bay
from model_bay import Model

r = model_bay.rng = random.Random(493)
m = Model()
# Long cedar boards and a folded striped tea towel.
m.box((0,-.55,0),(28,.1,14),'52332b')
for j in range(-10,11):
    z = j*.62
    m.box((0,-.45,z),(28,.12,.604),r.choice(['ac6941','c88650','b87549','bc7947']))
    for i in range(11):
        x, y = r.uniform(-5,5), z+r.uniform(-.27,.27)
        m.polygon([(x,-.388,y),(x+.3,-.388,y+.018),(x+r.uniform(.5,1.8),-.388,y)],r.choice(['a36441','d49260']),(0,1,0))
m.box((1.77,-.364,-.16),(2.37,.05,3.6),'4c8786')
for x in [.67,.74,2.8,2.87]:
    m.box((x,-.336,-.16),(.032,.008,3.6),'ebddba')
for z in [1.35,1.43,-1.71,-1.79]:
    m.box((1.77,-.331,z),(2.37,.006,.033),'c3cfb6')
# Brick rim, dark cast iron, hot coals.
cx = -1.19
m.box((cx,-.23,0),(3.41,.32,2.72),'583a32')
for sign in [-1,1]:
    for j in range(6):
        m.box((cx+(j-2.5)*.57,-.15,sign*1.26),(.554,.37,.2),r.choice(['9c4936','ad593a','b36543']))
    for j in range(5):
        m.box((cx+sign*1.61,-.15,(j-2)*.46),(.19,.37,.444),r.choice(['ad593a','bb6748','a5533a']))
m.box((cx,-.09,0),(3.05,.06,2.32),'321e21')
for i in range(13):
    for j in range(9):
        x,z = cx+(i-6)*.22+r.uniform(-.04,.04),(j-4)*.233+r.uniform(-.04,.04)
        m.egg((x,-.07,z),(.135,.057,.14),r.choice(['f89536','d95824','ffb44a','802f26','ab3422']),5)
        if r.random()<.74: m.egg((x,-.027,z),(.11,.028,.094),'402e30',5)
for j in range(21):
    x = cx+(j-10)*.143
    m.limb((x,.049,-1.13),(x,.049,1.13),.038,.038,'45454a',7)
for sign in [-1,1]:
    m.box((cx,.044,sign*1.105),(3.06,.092,.1),'333a3e')
    m.box((cx+sign*1.49,.04,0),(.08,.09,2.26),'383b3b')
    for z in [-1.1,1.1]:
        m.egg((cx+sign*1.49,.092,z),(.04,.025,.04),'a69d86',6)
# Rimmed enamel plate, citrus slices and herbs.
m.stack(1.68,-.32,0,[(0,.99,.99),(.14,1.19,1.19),(.19,1.2,1.2),(.217,1.18,1.18),(.217,1.125,1.125),(.207,1.11,1.11),(.072,.93,.93)],['b6ab94','387475','498783','397473','e8daba','fff1ce'],36)
# The loft's cap uses the last colour.
for x,z,h in [(1.99,.61,-.234),(2.24,.47,-.178)]:
    m.stack(x,h,z,[(0,.217,.217),(.065,.217,.217),(.068,.19,.19)],['f5b635','fff1ab'],16)
    for j in range(8):
        a = tau*j/8
        m.polygon([(x+.18*cos(b),h+.071,z+.18*sin(b)) for b in [a+.06,a+.39,a+.73]]+[(x,h+.071,z)],'ffd758',(0,1,0))
for i in range(8):
    x,z=1.19+i*.072,.57+sin(i*.6)*.07
    m.egg((x,-.212,z),(.057,.023,.115),r.choice(['578044','769749','3c6537']),6)
for i in range(2):
    x,z = .82+i*.43,-1.48
    m.stack(x,-.326,z,[(0,.14,.14),(.27,.14,.14),(.34,.102,.102),(.39,.106,.106),(.405,.081,.081)],['eee3c9' if i==0 else '754635','bcc3b6','626569','9ba6a3'],10)
    for k in range(4):
        m.egg((x+.04*cos(k*tau/4),.08,z+.04*sin(k*tau/4)),(.011,.004,.011),'3a3932',5)
m.save('grill_table')
m=Model()
# Slotted steel turner with a riveted, lacquered handle.
for j in range(6):
    m.box(((j-2.5)*.115,0,0),(.075,.024,.48),'c4d4d4')
for z in [-.268,.268]:
    m.box((0,0,z),(.65,.024,.06),'d7e0dc')
m.limb((0,0,.28),(0,.115,.74),.052,.048,'afc1c0')
m.limb((0,.1,.68),(0,.12,.78),.083,.083,'edb359')
m.limb((0,.12,.78),(0,.22,1.52),.084,.107,'87452d')
m.limb((0,.22,1.52),(0,.227,1.57),.108,.105,'dda34d')
for z in [.89,1.37]:
    m.egg((0,.21+(z-.89)*.16,z),(.032,.022,.032),'ffd787',8)
m.save('grill_turner')
