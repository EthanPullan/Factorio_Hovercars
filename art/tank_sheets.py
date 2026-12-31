"""Combine the base tank's pixels with the rendered parts, and pack the Jet Tank's sheets: tank_sheets.py <out>
Tracks and hull are baked into one picture for each step, so the turret can be drawn over both."""
import sys,json,math
from base_tank import *
from sheets import punch,al,cut
from pack import q
P=os.environ.get('RENDERS','renders')+'/'; LOOK='A'; REG=(32,40,320,288)
def rd(n,k):
    o=np.zeros((CH,CW,4),np.float32); x,y,w,h=REG; o[y:y+h,x:x+w]=np.asarray(Image.open(f'{P}{n}_{k:02d}.png').convert('RGBA')).astype(np.float32)/255; return o
def grow(m,n):
    for _ in range(n): m=m|np.roll(m,1,0)|np.roll(m,-1,0)|np.roll(m,1,1)|np.roll(m,-1,1)
    return m
def tracks(k):                             # the original track pixels
    i=rd('id',k); on=i[...,3]>.5; M=on&(i[...,0]>.5); return M|(grow(M,4)&~(on&(i[...,2]>.5)))
def behind(k,s):                           # 0..1: how much of each track pixel the hull hides (the far side's)
    i=rd(f'{LOOK}m{s}',k); n=math.sin(2*math.pi*k/64); f=lambda v:min(1,max(0,(v-.05)/.12)); return np.where(i[...,1]>i[...,2],f(n),f(-n))
def frame(k,s):
    """Picture and colour mask for direction k; step 0 is folded for flight, 7 is tracks down."""
    b,m=body(k),mask(k); j=punch(rd('twin',k)); far=None
    if s<7:
        M=tracks(k); pt=punch(rd('patch',k),.75); pt[...,3]=(pt[...,3]>.6)*((b[...,3]>.5)&M)
        b=al(pt,cut(b,~M)); m=cut(m,~M); far=behind(k,s)*b[...,3]
        t=cut(punch(rd(f'{LOOK}{s}',k)),1-far); b=al(b,t); m=cut(m,1-t[...,3])
    return al(b,j),cut(m,1-j[...,3]),far
def rings(k,far):
    a=rd(LOOK+'g',k); I=np.clip(a[...,:3].max(-1)*a[...,3]*1.15,0,1)*(1-far); return np.stack([I**2.6*.75,I**1.5*.8,I],-1)
def one(k):
    F=[frame(k,s) for s in range(8)]; return [q(f[0]) for f in F],[q(f[1]) for f in F],q(rings(k,F[0][2]))
def bbox(fr):
    M=np.zeros((CH,CW),bool)
    for f in fr: M|=(f[...,3] if f.shape[2]==4 else f.max(-1))>8
    y,x=np.where(M); return x.min()-1,y.min()-1,x.max()+2,y.max()+2
if __name__=='__main__':
    from concurrent.futures import ProcessPoolExecutor
    out=sys.argv[1]+'/'; os.makedirs(out,exist_ok=True)
    with ProcessPoolExecutor(4) as p: R=list(p.map(one,range(64)))
    L={'body':([f for r in R for f in r[0]],256),'body-mask':([f for r in R for f in r[1]],256),'hull':([r[0][7] for r in R],64),'hull-mask':([r[1][7] for r in R],64),'rings':([r[2] for r in R],64)}
    info={}
    for n,(fr,per) in L.items():
        x0,y0,x1,y1=bbox(fr); w,h=int(x1-x0),int(y1-y0); files=[]
        for b in range(0,len(fr),per):
            F=fr[b:b+per]; S=np.zeros((len(F)//8*h,8*w,F[0].shape[2]),'uint8')
            for i,f in enumerate(F): r,c=divmod(i,8); S[r*h:r*h+h,c*w:c*w+w]=f[y0:y1,x0:x1]
            fn=f'jet-tank-{n}'+(f'-{b//per+1}' if len(fr)>per else '')+'.png'; Image.fromarray(S).save(out+fn,optimize=True); files.append([fn,S.shape[1],S.shape[0]])
        info[n]=dict(width=w,height=h,columns=8,frames=len(fr),scale=.5,shift_px=[float((x0+x1)/2-OX)/2,float((y0+y1)/2-OY)/2],files=files)
    # a is the picture's direction, clockwise from north; s is -1 and 1 for the two jets; tiles from the tank's centre
    info['nozzles']=dict(x='0.008 + 0.37*s*cos(a) - 1.80*sin(a)',y='-0.241 + 0.262*s*sin(a) + 1.273*cos(a)')
    json.dump(info,open(out+'jet-tank-sheets.json','w'),indent=1); print(json.dumps(info,indent=1))
