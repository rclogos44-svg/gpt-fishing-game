"""Four sea cave species. Profiles share the game's +X nose and local swim axis."""
from math import sin
from sea_life import Body, Model, eyes, spots, fin
from freshwater import tail, dorsal, ventral, pectorals


def goby():
    m=Model()
    b=Body(m,[(-.46,.02,.028,.025),(-.32,.02,.07,.05),(-.14,.01,.108,.09),
              (.12,.01,.152,.125),(.29,0,.14,.14),(.42,-.02,.08,.085),(.47,-.04,.025,.05)],
           '605080','b48fca','f9dcca')
    b.build(lambda x,y,c: '6c598e' if y>-.25 and sin(x*35)>.4 else c)
    dorsal(m,b,-.26,-.04,.095,'917db1')
    dorsal(m,b,-.03,.14,.15,'efa361')
    tail(m,-.45,.104,.145,'efa361',.12)
    pectorals(m,b,.19,'ffc67e',1.4)
    eyes(m,b,.29,.49,.052,'fff4bd')
    spots(m,b,[(x,-.22) for x in (-.29,-.17,0,.13)],'9bf8dc',.019)
    m.save('opal_goby')


def hatchet():
    m=Model()
    b=Body(m,[(-.38,.09,.035,.028),(-.21,.09,.065,.055),(-.105,.035,.15,.086),
              (.04,-.05,.28,.115),(.24,-.03,.27,.12),(.38,.01,.18,.09),(.45,.12,.055,.051)],
           '193c57','4194a6','b6eff0')
    b.build(lambda x,y,c:'77c4c7' if -.6<y<.1 and x>0 else c)
    fin(m,[(-.36,.12),(-.56,.26),(-.49,.09),(-.54,-.04),(-.36,.06)],(-.34,.09),'4cbab6')
    dorsal(m,b,-.12,.1,.13,'285977')
    ventral(m,b,-.09,.1,.075,'72c6cd')
    pectorals(m,b,.2,'214c6c',1.4)
    eyes(m,b,.281,.48,.077,'b6fce7')
    spots(m,b,[(x,-.7) for x in (-.09,-.03,.04,.11,.18,.25,.32)],'fff6ad',.023)
    m.save('glow_hatchet')


def moray():
    m=Model()
    rows=[(-1,.16,.02,.02),(-.83,.085,.055,.035),(-.62,-.014,.085,.06),
          (-.34,-.07,.11,.08),(0,-.055,.122,.098),(.32,-.008,.13,.1),
          (.56,.065,.145,.125),(.72,.11,.126,.11),(.91,.135,.063,.069),(.96,.153,.026,.04)]
    b=Body(m,rows,'803347','cd5839','ffbe67',bend=lambda x:.095*sin(5*x))
    b.build(lambda x,y,c:'702e44' if y>-.55 and sin(24*x+y)>.6 else c)
    for a,d in zip(rows[:7],rows[1:8]):
        x,y,h,_=a
        u,v,k,_=d
        m.polygon([(x,y+h-.018,b.bend(x)),(x,y+h+.045,b.bend(x)),(u,v+k+.04,b.bend(u)),(u,v+k-.018,b.bend(u))],'ff9942',(0,0,1))
    eyes(m,b,.74,.35,.042,'ffde78')
    spots(m,b,[(x,.05) for x in (-.73,-.48,-.22,.04,.28,.54)],'ffce69',.029)
    m.save('ember_moray')


def crown():
    m=Model()
    b=Body(m,[(-.59,.02,.042,.045),(-.4,.04,.12,.096),(-.21,.04,.22,.15),
              (.06,.04,.315,.21),(.29,.045,.273,.19),(.48,.0,.18,.145),(.59,-.025,.08,.071)],
           '343066','584187','cf9adb')
    b.build(lambda x,y,c:'302f5e' if -.38<y<.61 and sin(x*22-y*2)>.6 else c)
    tail(m,-.56,.27,.34,'a86ab4',.75)
    for i in range(7):
        x=-.32+i*.098
        h=b.at(x,1,1)[1]
        tip=h+.095+.13*(i%2)
        fin(m,[(x-.08,h-.06),(x-.055,tip),(x+.055,h-.04)],(x,h-.085),'f2a64e')
        m.egg((x-.055,tip,0),(.023,.028,.022),'fff2ac',6)
    ventral(m,b,-.32,.03,.15,'b570bd')
    eyes(m,b,.35,.31,.059,'ffe997')
    pectorals(m,b,.23,'ec8d57',1.9)
    spots(m,b,[(x,.14*sin(14*x)) for x in (-.34,-.25,-.15,-.05,.05,.15,.24)],'fff39c',.027)
    m.save('crown_bass')


if __name__=='__main__':
    goby()
    hatchet()
    moray()
    crown()
