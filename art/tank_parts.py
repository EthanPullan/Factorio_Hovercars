"""Render the Jet Tank's added parts so they line up with the base tank's sprites.
usage: tank_parts.py <job> <out dir> <dir,dir,...>"""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import parts as p, shapes as h, bpy, math
from shapes import *
p.ORG=(192.5,192); p.REG['gear']=(32,40,320,288)
TX,TW=.60,.47                              # track centre and width
RC,FC,R_=(-1.03,.31),(1.20,.38),.30        # rear and front wheel centres (y,z), track radius
def outline(y0,y1,z0,z1,r,n=14):           # belt round two wheels, as (y,z)
    a=[(y1+r*math.cos(t),z1+r*math.sin(t)) for t in[math.pi*(i/n-.5) for i in range(n+1)]]
    return a+[(y0-r*math.cos(t),z0-r*math.sin(t)) for t in[math.pi*(i/n-.5) for i in range(n+1)]]
def along(pts,step):                       # even steps round a closed outline: point and angle
    P=pts+[pts[0]]; L=[math.dist(a,b) for a,b in zip(P,P[1:])]; T=sum(L); n=round(T/step); o=[]
    for i in range(n):
        d=i*T/n
        for (a,b,l) in zip(P,P[1:],L):
            if d<=l: break
            d-=l
        o.append((a[0]+(b[0]-a[0])*d/l,a[1]+(b[1]-a[1])*d/l,math.degrees(math.atan2(b[1]-a[1],b[0]-a[0]))))
    return o
def pod(par,q,y0,y1,z0,z1,wheels,lit,guard=False):
    """One track unit round the point (0,0,0). Its outer face looks along q*X."""
    pts=outline(y0,y1,z0,z1,R_-.03); inn=outline(y0,y1,z0,z1,R_-.10)
    v=[(x,*c) for x in(-TW/2,TW/2) for P in(pts,inn) for c in P]; n=len(pts); f=[]
    for i in range(n):
        j=(i+1)%n; f+=[(i,j,2*n+j,2*n+i),(n+i,3*n+i,3*n+j,n+j),(i,n+i,n+j,j),(2*n+i,2*n+j,3*n+j,3*n+i)]
    import bmesh; me=mesh(v,f); b=bmesh.new(); b.from_mesh(me); bmesh.ops.recalc_face_normals(b,faces=b.faces); b.to_mesh(me); b.free()
    add(me,'rubber',0,Matrix(),par)
    for y,z,a in along(outline(y0,y1,z0,z1,R_-.015),.105): box((0,y,z),(TW+.02,.07,.045),'tread',.008,(a,0,0),par)
    box((0,(y0+y1)/2,(z0+z1)/2),(TW*.5,y1-y0+.1,.2),'dark',.02,par=par)
    for y,z,r in wheels:
        for s_ in(-1,1):
            x=s_*(TW/2-.03); ry=(0,90,0)
            cyl((x,y,z),r,.07,'dark',ry,par=par); torus((x+s_*.03,y,z),r-.02,.022,'rust',ry,par=par,k=8)
            cyl((x+s_*.04,y,z),r*.34,.06,'rust',ry,par=par)
            for i in range(5):
                a=i*72; b=piv((x+s_*.035,y,z),(a,0,0),par); box((0,r*.55,0),(.02,r*.7,.04),'rust',.004,par=b)
            if lit and s_==q: torus((x+s_*.05,y,z),r*.62,.026,'glow',ry,par=par,k=8)
    for s_ in(-1,1):
        x=s_*(TW/2+.01); tube((x,y0,(z0+z1)/2+.02),(x,y1,(z0+z1)/2+.02),.022,'rust',par)
    if guard:                              # painted edge plate, on top when landed and outermost in flight
        box((0,(y0+y1)/2,max(z0,z1)+R_+.03),(TW*.9,(y1-y0)*.86,.04),'paint',.015,par=par)
RW=lambda y0,y1,z0,z1,n:[(lerp(y0,y1,i/(n-1)),lerp(z0,z1,i/(n-1)),.215) for i in range(n)]
def hull(plates=True):
    prof([(-1.2,.25),(1.25,.25),(1.3,.75),(-1.25,.75)],.70,'dark',0)
    prof([(-.62,.62),(.62,.62),(.5,1.45),(-.5,1.45)],1.24,'dark',0,w2=1.0)
    prof([(.4,.62),(1.50,.62),(1.50,1.12),(.4,1.24)],.98,'dark',0,w2=.7)
    cyl((0,-.98,.96),.29,1.12,'dark',(0,90,0),0); box((0,-1.0,.66),(1.0,.75,.1),'dark',0)
    if plates:
        box((.74,.0,.70),(.34,.94,.05),'dark',0); box((.90,.0,.56),(.05,.94,.30),'dark',0)
        box((-.75,-.58,.68),(.38,1.50,.09),'dark',0)
        for q in(-1,1): prof([(1.52,.30),(1.62,.30),(1.72,1.0),(1.60,1.0)],.52,'dark',0,x=q*.58)
        box((0,1.55,.6),(.9,.12,.2),'dark',0)
def land_pods(lit=False):
    for q in(-1,1): pod(piv((q*TX,0,0)),q,RC[0],FC[0],RC[1],FC[1],RW(RC[0],FC[0],RC[1],FC[1],5),lit)
def ids():
    p.flat(p.new(hull),lambda m:(0,0,1)); p.flat(p.new(land_pods),lambda m:(1,0,0))
def hold():
    for o in p.new(hull): o.is_holdout=True
def pods_flat(t,sides=(-1,1)):                          # A: whole tracks swing out and lie flat
    for q in sides:
        x=q*lerp(TX,1.17,t); z=lerp(0,.52,t); a=piv((x,.1,z+.32*(1-t)),(0,-q*82*t,0))
        pod(a,q,RC[0]-.1,FC[0]-.1,0,.04,RW(RC[0]-.1,FC[0]-.1,0,.04,5),t>.3,True)
        for y in(-.75,.1,.95): tube((q*.34,y,.42),(q*lerp(.5,.95,t),y,z),.045,'steel'); tube((q*.34,y+.09,.62),(q*lerp(.5,1.02,t),y+.05,z+.04),.03,'dark')
def pods_split(t,sides=(-1,1)):                         # B: each track parts in the middle into two pads
    for q in sides:
        for e in(-1,1):
            a=piv((q*lerp(TX,1.24,t),lerp(e*.62+.1,e*1.0+.08,t),lerp(.32,.52,t)),(0,0,-q*e*24*t)); b=piv((0,0,0),(0,-q*82*t,0),a)
            pod(b,q,-.36,.36,0,0,[(-.34,0,.215),(.34,0,.215)],t>.3)
            tube((q*.34,e*.62+.1,.42),(q*1.0,e*.92+.08,.50),.055,'steel'); tube((q*.34,e*.42+.1,.55),(q*1.0,e*.80+.08,.54),.035,'dark')
def strips():                              # C: tracks stay down, lift jets under them
    for q in(-1,1):
        for y in(-.85,-.32,.21,.74,1.2): cyl((q*(TX+.27),y,.09),.13,.10,'steel',(0,q*18,0)); cyl((q*(TX+.285),y,.02),.10,.05,'glow',(0,q*18,0),0)
def patch():
    prof([(-1.2,.28),(1.25,.28),(1.28,.72),(-1.22,.72)],.72,'dark')
    box((0,0,.70),(1.3,2.3,.08),'dark')
    for q in(-1,1):
        for y in(-.9,-.45,0,.45,.9): cyl((q*.40,y,.45),.10,.14,'steel',(0,90,0)); box((q*.40,y+.2,.5),(.08,.05,.34),'rust')
JET=(0,-1.44,.62)
def jet(c=JET,k=1.25,tilt=94):
    a=piv(c,(tilt,0,0)); a.scale=(k,k,k)
    cyl((0,0,-.18),.13,.16,'dark',r2=.20,par=a); cyl((0,0,.03),.205,.32,'steel',par=a)
    for z in(-.10,.02,.14): torus((0,0,z),.205,.022,'dark',par=a)
    for i in range(8): b=piv((0,0,.03),(0,0,i*45),a); box((.215,0,0),(.03,.05,.26),'rust',.008,par=b)
    cyl((0,0,.27),.16,.18,'dark',r2=.225,par=a); torus((0,0,.36),.21,.024,'steel',par=a)
    cyl((0,0,.352),.19,.02,'dark',bev=0,par=a); cyl((0,0,.36),.10,.03,'copper',par=a,r2=.03)
def one():
    jet()
    for q in(-1,1): tube((q*.34,-1.0,.62),(q*.22,-1.45,.66),.05,'rust'); tube((q*.30,-1.05,.85),(q*.12,-1.5,.88),.035,'steel')
TWIN=(.37,-1.42,.64)
def twin():
    for q in(-1,1): jet((q*TWIN[0],*TWIN[1:]),1.0); tube((q*.36,-1.0,.62),(q*.36,-1.4,.66),.06,'rust')
    tube((-.36,-1.42,.64),(.36,-1.42,.64),.05,'steel')
def tune():
    p.tune(); 
h_mat=h.mat
def mat(n):                                # two extra materials, picked to match the tank's rust and treads
    if n in h.s.m or n not in('rust','tread'): return h_mat(n)
    m=h_mat('steel'); del h.s.m['steel']; h.s.m[n]=m; m.name=n
    c=dict(rust=(.27,.135,.085),tread=(.085,.085,.085))[n]
    for x in m.node_tree.nodes:
        if x.type=='VALTORGB': e=x.color_ramp.elements; e[0].color=(*[v*.2 for v in c],1); e[1].color=(*c,1)
        if x.type=='BSDF_PRINCIPLED': x.inputs['Metallic'].default_value=.3; x.inputs['Roughness'].default_value=.5
    return m
h.mat=mat
def lit_only(fn):
    hold()
    for o in p.new(fn):
        if o.type=='MESH' and not o.data.materials[0].name.startswith('glow'): o.is_holdout=True
def which(fn):                             # red: painted, green: left side, blue: right side
    hold()
    for q in(-1,1): p.flat(p.new(lambda:fn(1,(q,))),lambda m:(int(m.startswith('paint')),int(q<0),int(q>0)))
JOBS=dict(id=(ids,1,True),patch=(patch,20),one=(lambda:(hold(),one()),24),twin=(lambda:(hold(),twin()),24),
  A=(lambda:(hold(),pods_flat(1)),24),B=(lambda:(hold(),pods_split(1)),24),C=(lambda:(hold(),strips()),24),
  A5=(lambda:(hold(),pods_flat(.5)),24),
  Ag=(lambda:lit_only(lambda:pods_flat(1)),16),Bg=(lambda:lit_only(lambda:pods_split(1)),16),Cg=(lambda:lit_only(strips),16),
  Am=(lambda:which(pods_flat),8,True),Bm=(lambda:which(pods_split),8,True))
if __name__=='__main__':
    job,o,d=sys.argv[1:4]; os.makedirs(o,exist_ok=True); j=JOBS[job]; p.go(j[0],'gear',j[1],o+'/'+job,[int(x) for x in d.split(',')],len(j)>2)
