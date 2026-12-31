"""Paint the artillery shot: gun_fx.py <out>
flash (additive) and smoke point up from the muzzle and are turned by script; dust lies flat on the ground."""
import sys,os
import numpy as np
from PIL import Image
from flames import value_noise,grid,smooth,ramp
FX=dict(flash=dict(w=224,h=288,n=12,ticks=2,px=64,at=(112,232)),   # at: where the muzzle, or the tank's centre, sits
        smoke=dict(w=256,h=320,n=32,ticks=4,px=64,at=(128,276)),
        dust=dict(w=352,h=256,n=24,ticks=3,px=32,at=(176,128)))
def noise(seed,x,y,octaves=4):
    o=t=0;a=1
    for i in range(octaves): o=o+a*value_noise(grid(seed+i,64,64),x*2**i+9.7*i,y*2**i+4.1*i); t+=a; a*=.55
    return o/t
def axes(f,ss=2):
    y,x=np.mgrid[0:f['h']*ss,0:f['w']*ss].astype(np.float32); return (x+.5)/ss-f['at'][0],f['at'][1]-(y+.5)/ss
def shrink(a,ss=2): h,w=a.shape[:2]; return a.reshape(h//ss,ss,w//ss,ss,-1).mean((1,3))
def border(a,m=10):
    h,w=a.shape[:2]; y,x=np.mgrid[0:h,0:w]; return np.clip(np.minimum(np.minimum(x,w-1-x),np.minimum(y,h-1-y))/m,0,1)[...,None]
FIRE=[(0,(0,0,0)),(.2,(.40,.06,0)),(.45,(.95,.36,.04)),(.7,(1,.74,.24)),(1,(1,.97,.82))]
def flash(i,f):
    X,D=axes(f); u=i/f['n']; grow=1-(1-min(1,(i+1.2)/3))**2; fade=1-smooth(.18,1,u)
    n=noise(3+i//2,X/26+7,D/26-u*3)
    def lobe(ax,ay,length,width,seed):       # a tongue of fire along (ax,ay)
        L=length*grow; d=(X*ax+D*ay); s=X*ay-D*ax; q=np.clip(d/L,0,1.3); half=width*(.35+1.9*q)*np.sqrt(np.clip(1-q,0,1))+.01
        return np.clip(1.25-(np.abs(s)/half)**1.6-(1-n)*(.35+1.1*q+1.5*u),0,1)*smooth(-4,3,d)*(1-.35*q)
    heat=np.maximum.reduce([lobe(0,1,195,38,1)]+[lobe(q*.96,.28,92,24,2)*.92 for q in(-1,1)])*fade
    r=np.hypot(X,D-14); star=np.exp(-(r/(30*grow))**2)*max(0,1-u*3.2); halo=np.clip(1-np.hypot(X/104,(D-62)/118),0,1)**1.7*.75*fade**1.6
    rng=np.random.default_rng(8); sp=0
    for _ in range(26):                      # sparks thrown forward
        a=rng.normal(0,.42); v=rng.uniform(110,235); p=1-(1-(i+1)/(f['n']+1))**1.8; x,y=np.sin(a)*v*p,np.cos(a)*v*p
        sp=sp+np.exp(-(((X-x)/1.5)**2+((D-y)/1.9)**2))*(1-u)
    a=ramp(heat,FIRE)+np.array((1,.9,.65))*star[...,None]*1.3+np.array((.9,.34,.06))*halo[...,None]+np.array((1,.62,.2))*np.minimum(sp,1)[...,None]
    a=shrink(np.clip(a,0,1)); a*=border(a); a[a<.012]=0; return a
def puffs(X,D,parts,seed,t,dark,light,wob=.55):  # soft balls lit from the upper left
    a=np.zeros_like(X); lit=np.zeros_like(X); w=np.zeros_like(X)+1e-4
    n=noise(seed,X/30,D/30-t*.5); n2=noise(seed+40,X/13,D/13-t*.8)
    for x,y,r,o in parts:
        d=np.sqrt((X-x)**2+(D-y)**2)/r+(n-.5)*wob*2+(n2-.5)*wob*.7
        b=(1-smooth(.35,1.05,d))*o; a=1-(1-a)*(1-b); lit+=b*np.clip(.55+.5*((D-y)-(X-x))/r/1.4,0,1); w+=b
    l=np.clip(lit/w*.8+(n2-.5)*.7+.1,0,1)[...,None]; return np.concatenate([np.array(dark)*(1-l)+np.array(light)*l,a[...,None]],-1)
def finish(s):
    s[...,:3]*=s[...,3:]; s=shrink(s); al=s[...,3:].copy(); s[...,:3]/=np.maximum(al,1e-4); s[...,3:]=al*border(s); s[s[...,3]<.012]=0; return np.clip(s,0,1)
def smoke(i,f):
    X,D=axes(f); t=(i+1)/f['n']; e=1-(1-t)**2.6; rng=np.random.default_rng(21); P=[]
    for j in range(44):                      # a cloud rolling forward, and one from each side of the brake
        kind=j%5; o=(.85 if kind<3 else .75)*(1-t)**1.1*min(1,(i+1)/2)
        if kind<3: v=rng.uniform(25,185); P.append((rng.normal(0,15)*(1+1.9*e),v*e+6,(13+.15*v)*(.55+1.15*e),o))
        else: q=1 if kind==3 else -1; v=rng.uniform(25,72); P.append((q*v*e,v*.30*e+rng.normal(0,9),(14+.16*v)*(.55+1.1*e),o))
    hot=max(0,1-t*7); s=puffs(X,D,P,31,t*3,(.10,.095,.085),(.62,.59,.54)); s[...,:3]=s[...,:3]*(1-.6*hot)+np.array((1,.55,.2))*.6*hot; return finish(s)
def dust(i,f):
    X,D=axes(f); D=D/.707; t=(i+1)/f['n']; e=1-(1-t)**2.4; R=38+94*e; rng=np.random.default_rng(5); P=[]
    for j in range(90):
        a=2*np.pi*(j+rng.uniform(-.35,.35))/90; r=R*rng.uniform(.72,1.08); P.append((r*np.cos(a),r*np.sin(a),rng.uniform(10,20)*(.6+.9*e),.62*(1-t)**1.15*min(1,(i+1)/2)))
    s=puffs(X,D,P,61,t*2,(.27,.215,.15),(.74,.64,.49),.5); return finish(s)
def sheet(fr,cols):
    h,w,c=fr[0].shape; rows=-(-len(fr)//cols); S=np.zeros((rows*h,cols*w,c),np.float32)
    for i,a in enumerate(fr): r,q=divmod(i,cols); S[r*h:r*h+h,q*w:q*w+w]=a
    return Image.fromarray((np.clip(S,0,1)*255+.5).astype('uint8'))
def job(a): return globals()[a[0]](a[1],FX[a[0]])
if __name__=='__main__':
    from concurrent.futures import ProcessPoolExecutor
    with ProcessPoolExecutor(4) as p:
        for n,f in FX.items(): sheet(list(p.map(job,[(n,i) for i in range(f['n'])])),8 if n!='flash' else 4).save(f'{sys.argv[1]}/jet-tank-gun-{n}.png',optimize=True)
