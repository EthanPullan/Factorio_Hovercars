"""Pack the artillery gun's sheets: gun_sheets.py <out>. Run gun_parts.py and gun_fx.py first.
Each file holds 16 directions of 11 steps, so that it can be one animation (255 frames at most):
steps 0-6 raise the gun, 6 is ready, 7-10 are the recoil from fully back to nearly home."""
import sys,json
from base_tank import *
from sheets import punch
from pack import q
from gun_fx import FX
P=os.environ.get('RENDERS','renders')+'/'; STEPS=11; PER=16*STEPS; COLS=STEPS
REG=dict(gun=(66,0),shadow=(120,110)); CX,CY=OX+PAD,OY+PAD
def load(a):
    n,k,s=a; f=np.asarray(Image.open(f'{P}{n}{s+1}_{k:02d}.png').convert('RGBA')).astype(np.float32)/255
    if n=='gun': return q(punch(f))
    f[...,:3]=0; return q(f)
if __name__=='__main__':
    from concurrent.futures import ProcessPoolExecutor
    out=sys.argv[1]+'/'; info={}
    for n in('gun','shadow'):
        with ProcessPoolExecutor(4) as p: fr=list(p.map(load,[(n,k,s) for k in range(64) for s in range(STEPS)],chunksize=16))
        M=np.zeros(fr[0].shape[:2],bool)
        for f in fr: M|=f[...,3]>8
        y,x=np.where(M); x0,y0,x1,y1=max(0,x.min()-1),max(0,y.min()-1),x.max()+2,y.max()+2; fr=[f[y0:y1,x0:x1] for f in fr]; h,w=fr[0].shape[:2]; name='jet-tank-gun' if n=='gun' else 'jet-tank-gun-shadow'; files=[]
        for b in range(4):
            S=np.zeros((16*h,COLS*w,4),'uint8')
            for i,f in enumerate(fr[b*PER:b*PER+PER]): r,c=divmod(i,COLS); S[r*h:r*h+h,c*w:c*w+w]=f
            fn=f'{name}-{b+1}.png'; Image.fromarray(S).save(out+fn,optimize=True); files.append([fn,S.shape[1],S.shape[0]])
        X,Y=REG[n]; info[name]=dict(width=int(w),height=int(h),columns=COLS,frames=PER,scale=.5,shift_px=[float(X+(x0+x0+w)/2-CX)/2,float(Y+(y0+y0+h)/2-CY)/2],files=files)
    for n,f in FX.items():
        info['jet-tank-gun-'+n]=dict(width=f['w'],height=f['h'],columns=4 if n=='flash' else 8,frames=f['n'],ticks_per_frame=f['ticks'],scale=32/f['px'],anchor_px=list(f['at']))
    # a is the gun's direction clockwise from north; tiles from the tank's centre; `along` points out of the barrel
    info['muzzle']=dict(x='0.008 + 2.02*sin(a)',y='-1.926 - 1.429*cos(a)',along=['0.899*sin(a)','-0.310 - 0.635*cos(a)'],pull_back=dict(flash=.55,smoke=.2))
    json.dump(info,open(out+'jet-tank-gun-sheets.json','w'),indent=1); print(json.dumps(info))
