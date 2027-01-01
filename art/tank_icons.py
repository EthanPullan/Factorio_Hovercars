"""Make the Jet Tank's item icon and research picture: tank_icons.py <out> <direction>. Run tank_sheets.py first."""
import sys,math,json
from base_tank import *
from sheets import al
from pack import q
from icons import fit
import exhaust
G=exhaust.GRAPHICS; INFO=json.load(open(G/'jet-tank-sheets.json')); TANK=(1.,.55,.1); _s={}
def nozzles(k):
    a=2*math.pi*k/64; return [(.008+.37*s*math.cos(a)-1.80*math.sin(a),-.241+.262*s*math.sin(a)+1.273*math.cos(a)) for s in(-1,1)]
def cellof(n,i,pad=0):                     # one frame of a finished sheet, on the shared canvas
    f=INFO[n]; per=f['frames']//len(f['files']); fn=f['files'][i//per][0]
    if fn not in _s: _s[fn]=np.asarray(Image.open(G/fn).convert('RGBA')).astype(np.float32)/255
    r,c=divmod(i%per,8); w,h=f['width'],f['height']; o=np.zeros((CH+2*pad,CW+2*pad,4),np.float32)
    x=round(OX+pad+f['shift_px'][0]*2-w/2); y=round(OY+pad+f['shift_px'][1]*2-h/2); o[y:y+h,x:x+w]=_s[fn][r*h:r*h+h,c*w:c*w+w]; return o
def padded(a,pad): return np.pad(a,((pad,pad),(pad,pad),(0,0)))
def comp(k,s,tint=TANK,aim=None,pad=0,turrets=True):   # body with turret, no glow
    t=np.array(tint,np.float32); aim=k if aim is None else aim
    a=al(cellof('body',k*8+s,pad),tinted(cellof('body-mask',k*8+s,pad),t))
    return al(al(a,padded(turret(aim),pad)),tinted(padded(tmask(aim),pad),t)) if turrets else a
def glow(k,look='solid',n=3,pad=0,aim=None,rgb=None):  # additive light: rings under the turret, flames
    r=cellof('rings',k,pad)[...,:3]*(1-padded(turret(k if aim is None else aim),pad)[...,3:]); base=r if rgb is None else rgb+r
    for z in nozzles(k): base=exhaust.draw(base.astype(np.float32),look,n,k,(OX+pad,OY+pad),nozzle=z)
    return np.clip(base,0,1)
if __name__=='__main__':
    out=sys.argv[1]+'/'; k=int(sys.argv[2])
    lit=lambda g:np.concatenate([g/np.maximum(g.max(-1,keepdims=True),1e-6),g.max(-1,keepdims=True)],-1)
    r=cellof('rings',9)[...,:3]*(1-turret(9)[...,3:]); fit(al(comp(9,0),lit(r)),64,1).save(out+'jet-tank-icon.png')
    fit(al(comp(k,0,pad=PAD),lit(glow(k,'default',pad=PAD))),256,8).save(out+'jet-tank-technology.png')
