"""Make the item icon and technology picture: icons.py <out> <direction>"""
from sheets import *
from pack import q
import exhaust
def comp(k,s,flame=True):
    H,m=hull(k); g,gm=gear(k,s); a=al(al(al(al(H,tinted(m)),turret(k)),g),tinted(gm))
    if not(s==0 and flame): return a
    gl=np.maximum(rings(k),exhaust.draw(np.zeros((CH,CW,3),np.float32),'default',0,k,(OX,OY))); I=gl.max(-1,keepdims=True); t=np.concatenate([gl/np.maximum(I,1e-6),I],-1); return al(a,t)
def fit(a,n,pad,trim=None):
    im=Image.fromarray(q(a)); im=im.crop(trim) if trim else im; A=np.asarray(im)[...,3]>20; y,x=np.where(A); im=im.crop((x.min(),y.min(),x.max()+1,y.max()+1))
    z=(n-2*pad)/max(im.size); pm=np.asarray(im).astype(np.float32)/255; pm[...,:3]*=pm[...,3:]
    ch=[np.asarray(Image.fromarray(pm[...,c]).resize((round(im.width*z),round(im.height*z)),Image.LANCZOS)) for c in range(4)]; r=np.stack(ch,-1); r[...,:3]/=np.maximum(r[...,3:],1e-4); r=Image.fromarray(q(r))
    o=Image.new('RGBA',(n,n)); o.paste(r,((n-r.width)//2,(n-r.height)//2)); return o
if __name__=='__main__':
    out=sys.argv[1]+'/'; k=int(sys.argv[2]); os.makedirs(out,exist_ok=True)
    fit(comp(9,0,False),64,1).save(out+'jet-car-icon.png'); fit(comp(k,0),256,8).save(out+'jet-car-technology.png')
