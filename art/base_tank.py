"""Load the base tank's frames onto base_car.py's canvas: 64 px per tile, tank centre at (OX,OY), direction k of 64."""
import os; os.environ.setdefault('CAR_DIR',os.environ['TANK_DIR'])
import base_car as c; from base_car import *
c.D=os.environ['TANK_DIR']+'/'
SY=6                                       # the game draws the whole tank 6 px (at scale .5) low
def grid(n,k,w,h,cols=8): a=im(n); r,q=divmod(k,cols); return a[r*h:r*h+h,q*w:q*w+w]
PAD=70                                     # shadows need a bigger canvas, with this much extra on every side
def wide(a,sx,sy):
    h,w=a.shape[:2]; o=np.zeros((CH+2*PAD,CW+2*PAD,4),np.float32); x=round(OX+PAD+sx-w/2); y=round(OY+PAD+sy-h/2); o[y:y+h,x:x+w]=a; return o
def body(k,f=0): return place(cell('tank-base-%d.png',[16]*4,k,270,212,f),0,2*(-16+SY))
def mask(k): return place(cell('tank-base-mask-%d.png',[22,22,20],k,208,166),0,2*(-27.5+SY))
def shadow(k): return wide(cell('tank-base-shadow-%d.png',[16]*4,k,302,194),45,2*(1+SY))
def turret(k): return place(grid('tank-turret.png',k,179,132),.5,2*(-40.5+SY))
def tmask(k): return place(grid('tank-turret-mask.png',k,72,66),0,2*(-41.5+SY))
def tshadow(k): return wide(grid('tank-turret-shadow.png',k,193,134),112.5,2*(.5+SY))
