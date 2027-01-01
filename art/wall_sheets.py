"""Pack the siege walls' sheets: wall_sheets.py <out>. Run wall_parts.py and tank_sheets.py first.
Each file holds 32 directions of 6 steps; step 5 is planted. Drawn over the body and under the turret."""
import sys,json,math
from tank_icons import *
from tank_sheets import rd,bbox
from sheets import punch,cut
STEPS=6
def wall(k,s):
    """The walls alone, minus what the tank hides: the far ones go behind the landed body."""
    a=punch(rd(f'w{s}',k)); i=rd(f'm{s}',k)[...,:3]>.5; t=2*math.pi*k/64; f=lambda v:min(1,max(0,(v-.05)/.12)); r,g,b=i[...,0],i[...,1],i[...,2]
    far=np.select([r&g,r,g,b],[f(math.cos(t)),f(-math.cos(t)),f(math.sin(t)),f(-math.sin(t))],0.)
    return cut(a,1-far*cellof('body',k*8+7)[...,3])
def one(k): return [q(wall(k,s)) for s in range(1,STEPS+1)]
if __name__=='__main__':
    from concurrent.futures import ProcessPoolExecutor
    out=sys.argv[1]+'/'
    with ProcessPoolExecutor(4) as p: fr=[f for r in p.map(one,range(64)) for f in r]
    x0,y0,x1,y1=bbox(fr); w,h=int(x1-x0),int(y1-y0); files=[]; per=32*STEPS; cols=12
    for b in range(2):
        S=np.zeros((per//cols*h,cols*w,4),'uint8')
        for i,f in enumerate(fr[b*per:b*per+per]): r,c=divmod(i,cols); S[r*h:r*h+h,c*w:c*w+w]=f[y0:y1,x0:x1]
        fn=f'jet-tank-walls-{b+1}.png'; Image.fromarray(S).save(out+fn,optimize=True); files.append([fn,S.shape[1],S.shape[0]])
    info=dict(width=w,height=h,columns=cols,frames=per,steps=STEPS,scale=.5,shift_px=[float((x0+x1)/2-OX)/2,float((y0+y1)/2-OY)/2],files=files)
    json.dump(info,open(out+'jet-tank-walls.json','w'),indent=1); print(json.dumps(info))
