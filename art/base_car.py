"""Load the base car's frames onto one canvas: 64 px per tile, car centre at (OX,OY), direction k of 64 clockwise from north."""
from PIL import Image; import numpy as np, os
D=os.environ['CAR_DIR']+'/'; CW,CH,OX,OY=384,352,192,180
_c={}
def im(n):
    if n not in _c: _c[n]=np.asarray(Image.open(D+n).convert('RGBA')).astype(np.float32)/255
    return _c[n]
def place(a,sx,sy,scale=1):
    if scale!=1: a=np.asarray(Image.fromarray((a*255).astype('uint8')).resize((a.shape[1]*scale,a.shape[0]*scale),Image.BICUBIC)).astype(np.float32)/255
    h,w=a.shape[:2]; o=np.zeros((CH,CW,4),np.float32); x=round(OX+sx-w/2); y=round(OY+sy-h/2); o[y:y+h,x:x+w]=a; return o
def cell(files,rows,k,w,h,col=0):
    i=0
    while k>=rows[i]: k-=rows[i]; i+=1
    return im(files%(i+1))[k*h:(k+1)*h,col*w:(col+1)*w]
def body(k,f=0): return place(cell('car-%d.png',[11]*5+[9],k,201,172,f),4,-6)
def mask(k): return place(cell('car-mask-%d.png',[13]*4+[12],k,199,147),4,-5)
def shadow(k): return place(cell('car-shadow-%d.png',[22,22,20],k,114,76),18,16,2)
def turret(k): return place(cell('car-turret-%d.png',[32,32],k,71,57),4,-50)
def tshadow(k): a=im('car-turret-shadow.png'); r,c=divmod(k,8); return place(a[r*31:r*31+31,c*46:c*46+46],56,23,2)
def light(k): a=im('car-light.png'); r,c=divmod(k,8); return place(a[r*162:r*162+162,c*206:c*206+206],2,-6)
def over(b,t):
    a=t[...,3:]; return b*(1-a)+t[...,:3]*a
TINT=np.array((1.,.55,.1),np.float32)
def tinted(m,c=TINT):  # the game multiplies the mask by the player colour
    m=m.copy(); m[...,:3]*=c; return m
def save(a,p): Image.fromarray((np.clip(a,0,1)*255+.5).astype('uint8')).save(p)
