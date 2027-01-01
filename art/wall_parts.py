"""Render the Jet Tank's siege walls: wall_parts.py <w|m><step> <out dir> <dir,dir,...>
Low armor plates that drop to the ground round the parked tank. Steps 1-6: 6 is planted. m: which side each pixel is on."""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import tank_parts as t, gun_parts as g, parts as p, shapes as h, math
from shapes import *
p.ORG=(192.5,192)                          # gun_parts.py moves it
STEPS=6; TOP=.50
g.MATS['armor']=g.extra('armor',(.25,.255,.25),.55,.45); g.MATS['edge']=g.extra('edge',(.31,.15,.085),.35,.5); g.MATS['hazard']=g.extra('hazard',(.55,.36,.03),0,.55)
def plate(c,turn,width,step,delay=0.,top=TOP):
    """One plate. Local -Y faces away from the tank."""
    u=g.ease((step/STEPS*1.45-delay)/1.0); drop=g.ease(min(1,u/.75)); kick=g.ease((u-.6)/.4)
    if u<=.02: return
    H=top*lerp(.16,1,drop); a=piv((*c,top),(0,0,turn)); b=piv((0,0,0),(-lerp(0,17,kick),0,0),a); T=.055
    box((0,0,-H/2),(width,T,H),'armor',.014,par=b)
    box((0,-T*.75,-.025),(width+.02,.05,.06),'edge',.010,par=b); box((0,-T*.75,-H+.035),(width+.02,.06,.07),'edge',.012,par=b)
    for q in(-1,1): box((q*(width/2-.03),-T*.75,-H/2),(.05,.045,H),'edge',.010,par=b); cyl((q*(width/2-.03),-T*1.35,-.03),.017,.02,'steel',(90,0,0),0,n=8,par=b)
    if H>.3:
        box((0,-T*.8,-H*.50),(width*.55,.03,H*.34),'dark',.010,par=b)
        for i in(-1,0,1): box((i*width*.16,-T*1.15,-H*.50),(.045,.02,H*.36),'hazard',.004,(0,28,0),par=b)
    if kick>.2:                            # feet that dig in
        for q in(-1,1): tube((q*width*.33,-T,-H+.05),(q*width*.33,-T-.10*kick,-H-.01),.028,'steel',b)
def side(q):
    n=4; w=2.70/n
    for i in range(n): plate((q*.915,1.40-w*(i+.5)),q*90,w-.045,CUR,.10*i)
def rear(): 
    for q in(-1,1): plate((q*.62,-1.42),0,.50,CUR,.40,.36)
def front():
    for q in(-1,1): plate((q*.62,1.60),180,.50,CUR,0,.32)
CUR=0
PARTS=((lambda:side(-1),(0,1,0)),(lambda:side(1),(0,0,1)),(rear,(1,0,0)),(front,(1,1,0)))
def hold():
    for o in p.new(lambda:(t.hull(),t.land_pods(),t.twin())): o.is_holdout=True
def walls(idp):
    hold()
    for f,c in PARTS:
        n=p.new(f)
        if idp: p.flat(n,lambda m:c)
if __name__=='__main__':
    job,o,d=sys.argv[1:4]; os.makedirs(o,exist_ok=True); CUR=int(job[1:]); idp=job[0]=='m'
    p.go(lambda:walls(idp),'gear',1 if idp else 20,o+'/'+job,[int(x) for x in d.split(',')],idp)
