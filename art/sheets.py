"""Combine the base car's pixels with the rendered parts into layers."""
import sys,math; from base_car import *; from regions import REG
P=os.environ.get('RENDERS','renders')+'/'
def rd(n,reg):
    a=np.asarray(Image.open(P+n).convert('RGBA')).astype(np.float32)/255; x,y,w,h=REG[reg]; o=np.zeros((CH,CW,4),np.float32); o[y:y+h,x:x+w]=a; return o
def punch(a,g=1.0):  # the base sprites are darker and crisper than a raw render
    a=a.copy(); c=a[...,:3]; a[...,:3]=np.clip((c-.03)*1.12,0,1)**1.12*g; return a
def al(b,t):  # t over b, both with straight alpha
    ta,ba=t[...,3:],b[...,3:]; o=ta+ba*(1-ta); return np.concatenate([np.where(o>0,(t[...,:3]*ta+b[...,:3]*ba*(1-ta))/np.maximum(o,1e-6),0),o],-1)
def cut(a,m): a=a.copy(); a[...,3]*=m; return a
_w={}
def wmask(k):
    if k in _w: return _w[k]
    f=lambda n:rd(f'{n}_{k:02d}.png','gear'); a,b=f('id'),f('idb'); M=(a[...,0]>.5)&(a[...,3]>.5); M|=(b[...,0]>.5)&(b[...,3]>.5)&(mask(k)[...,3]>.25)
    hl=(a[...,2]>.5)&(a[...,3]>.5); D=M.copy()   # take in tyre pixels just outside the fitted outline
    for dy in range(0,6):
        for dx in(-3,-2,-1,0,1,2,3): D|=np.roll(M,(dy,dx),(0,1))
    _w[k]=M|(D&~hl); return _w[k]
def hull(k):
    M=wmask(k); b=body(k); solid=(b[...,3]>.95)&M
    pch=punch(rd(f'patch_{k:02d}.png','gear'),.8); pch[...,3]=(pch[...,3]>.6)*solid
    h=al(pch,cut(b,~M)); j=punch(rd(f'jet_{k:02d}.png','gear')); m=cut(mask(k),~M); h=al(h,j); m=cut(m,1-j[...,3]); return h,m
def far(k):  # how far each side sits behind the body, 0..1 : (left,right)
    a=2*math.pi*k/64; n=math.sin(a); f=lambda v:min(1,max(0,(v-.12)/.12)); return f(n),f(-n)
def gear(k,s):
    M=wmask(k)
    if s==7: return cut(body(k),M),cut(mask(k),M)
    g=punch(rd(f'g{s}_{k:02d}.png','gear')); i=rd(f'm{s}_{k:02d}.png','gear'); L,R=far(k); H=body(k)[...,3]*~M
    side=np.where(i[...,1]>i[...,2],L,R); g=cut(g,1-side*H); pm=np.clip(i[...,0],0,1)*(i[...,3]>0)
    m=g.copy(); m[...,3]*=pm; lum=m[...,:3].mean(-1,keepdims=True); m[...,:3]=np.clip(lum*1.0,0,1); return g,m
def glow(k,i): a=rd(f'glow{i}_{k:02d}.png','glow'); I=np.clip((a[...,:3].max(-1)*a[...,3])*1.15,0,1); return np.stack([I**2.6*.75,I**1.5*.8,I],-1)
