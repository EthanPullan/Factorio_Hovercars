"""Pack the layers into sprite sheets under <out> and save the numbers data.lua needs."""
from sheets import *; from concurrent.futures import ProcessPoolExecutor as X; import json
def one(k):
    H,m=hull(k); return H,m,[gear(k,s) for s in range(8)],[glow(k,i) for i in range(4)]
def q(a):
    a=(np.clip(a,0,1)*255+.5).astype('uint8')
    if a.shape[2]==4: a[a[...,3]==0]=0   # smaller files
    return a
def bbox(fr):
    M=np.zeros((CH,CW),bool)
    for f in fr: M|=(f[...,3] if f.shape[2]==4 else f.max(-1))>8
    y,x=np.where(M); return x.min()-1,y.min()-1,x.max()+2,y.max()+2
if __name__=='__main__':
    out=sys.argv[1]+'/'; os.makedirs(out,exist_ok=True)
    with X(4) as p: R=list(p.map(one,range(64)))
    L=dict(hull=([q(r[0]) for r in R],8,64),**{'hull-mask':([q(r[1]) for r in R],8,64)},
      gear=([q(g[0]) for r in R for g in r[2]],8,256),**{'gear-mask':([q(g[1]) for r in R for g in r[2]],8,256)},
      glow=([q(g) for r in R for g in r[3]],8,128))
    info={}
    for n,(fr,cols,per) in L.items():
        x0,y0,x1,y1=bbox(fr); w,h=int(x1-x0),int(y1-y0); files=[]
        for b in range(0,len(fr),per):
            F_=fr[b:b+per]; rows=-(-len(F_)//cols); S=np.zeros((rows*h,cols*w,F_[0].shape[2]),'uint8')
            for i,f in enumerate(F_): r,c=divmod(i,cols); S[r*h:r*h+h,c*w:c*w+w]=f[y0:y1,x0:x1]
            fn=f"jet-car-{n}"+(f"-{b//per+1}" if len(fr)>per else '')+'.png'; Image.fromarray(S).save(out+fn,optimize=True); files.append([fn,S.shape[1],S.shape[0],rows])
        info[n]=dict(width=w,height=h,columns=cols,frames=len(fr),scale=.5,shift_px=[float((x0+x1)/2-OX)/2,float((y0+y1)/2-OY)/2],files=files)
    json.dump(info,open(out+'jet-car-sheets.json','w'),indent=1); print(json.dumps(info,indent=1))
