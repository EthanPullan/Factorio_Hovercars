"""Render the added parts so they line up with the base car's sprites.
usage: parts.py <job> <out dir> <dirs a:b:c>"""
import sys,os,math; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__))); import shapes as h, bpy
from shapes import *
PX=64; ORG=(196.5,195)                     # where the car's ground centre lands on src.py's canvas
from regions import REG
F=dict(y=.91,r=.355,z=.36); B=dict(y=-.73,r=.39,z=.39); WX,WW=.79,.41
def cam(reg,samples,box=False):
    x0,y0,w,hh=REG[reg]; h.stage(w,hh,1,samples,ground=False); sc=bpy.context.scene; c=sc.camera
    c.data.ortho_scale=max(w,hh)/PX; u=(ORG[1]-y0-hh/2)/PX; rr=(w/2-(ORG[0]-x0))/PX; q=math.sqrt(.5); c.location=(rr,-20+u*q,20+u*q)
    sc.render.film_transparent=True; sc.render.image_settings.color_mode='RGBA'; sc.render.use_persistent_data=True
    sc.cycles.use_denoising=not box; sc.cycles.filter_width=1.1
    if box: sc.cycles.pixel_filter_type='BOX'; sc.cycles.filter_width=1 if samples>1 else .01; sc.cycles.max_bounces=0
def new(fn):
    b=set(bpy.data.objects); fn(); return [o for o in bpy.data.objects if o not in b]
def flat(objs,rgb):
    for o in objs:
        if o.type!='MESH' or o.is_holdout: continue
        c=rgb(o.data.materials[0].name); n='id%s'%(c,); m=bpy.data.materials.get(n)
        if not m:
            m=bpy.data.materials.new(n); m.use_nodes=True; nt=m.node_tree; nt.nodes.clear(); a=nt.nodes.new('ShaderNodeEmission'); a.inputs[0].default_value=(*c,1); b=nt.nodes.new('ShaderNodeOutputMaterial'); nt.links.new(a.outputs[0],b.inputs[0])
        o.data.materials[0]=m
def tune():
    P=dict(paint=(.40,.40,.40),steel=(.42,.40,.36),dark=(.05,.05,.052),spring=(.30,.23,.12),copper=(.34,.17,.09))
    for n,c in P.items():
        m=h.mat(n)
        for x in m.node_tree.nodes:
            if x.type=='VALTORGB' and x.inputs[0].links[0].from_node.type=='TEX_NOISE': e=x.color_ramp.elements; e[0].color=(*[v*.12 for v in c],1); e[1].color=(*c,1)
    h.mat('rubber')
def proxy(susp=True):
    prof([(-.42,.3),(.62,.3),(.5,.7),(.3,1.06),(-.42,1.08)],1.1,'dark',0,w2=.9)
    prof([(.25,1.02),(1.2,.78),(1.25,.3),(.25,.3)],.76,'dark',0)
    prof([(1.1,.2),(1.1,.80),(1.30,.74),(1.44,.62),(1.44,.2)],.84,'dark',0)
    prof([(-1.2,.3),(-.4,.3),(-.4,1.0),(-.8,1.05),(-1.15,.85)],.80,'dark',0)
    for q in(-1,1) if susp else():
        for y in(F['y'],B['y']): box((q*.47,y,.72),(.16,.24,.6),'dark',0)
def hold(): 
    for o in new(proxy): o.is_holdout=True
def ids(susp=True):
    n=new(lambda:proxy(susp)); flat(n,lambda m:(0,0,1))
    def w():
        for q in(-1,1):
            for a in(F,B): cyl((q*WX,a['y'],a['z']),a['r']+.015,WW+.03,'rubber',(0,90,0),0,n=48)
    flat(new(w),lambda m:(1,0,0))
def patch():
    prof([(-1.15,.32),(1.2,.32),(1.22,.6),(-1.15,.6)],.74,'dark')
    prof([(-.42,.3),(.6,.3),(.5,.72),(-.42,.72)],1.06,'dark',.03)
    for q in(-1,1):
        for a in(F,B):
            y=a['y']; box((q*.42,y,.62),(.14,.40,.44),'dark',.03)
            for d in(-.09,.09): coil((q*.44,y+d,1.0),(q*.56,y+d,.45),.055); tube((q*.36,y+d*1.6,.42),(q*.62,y+d*.6,.42),.032,'steel')
            tube((q*.42,y-.2,.9),(q*.42,y+.2,.9),.03,'steel')
JY,JZ=-1.22,.80; TILT=94
def jet(t):
    for q in(-1,1): tube((q*.30,-.95,.62),(q*.17,JY,JZ-.02),.045,'steel'); tube((q*.30,-.95,.9),(q*.16,JY+.06,JZ+.08),.035,'dark')
    p=piv((0,JY,JZ),(TILT,0,0))
    cyl((0,0,-.18),.13,.12,'dark',r2=.20,par=p); cyl((0,0,.03),.205,.32,'steel',par=p)
    for z in(-.10,.02,.14): torus((0,0,z),.205,.022,'dark',par=p)
    for i in range(8): b=piv((0,0,.03),(0,0,i*45),p); box((.215,0,0),(.03,.05,.26),'copper',.008,par=b)
    cyl((0,0,.27),.16,.18,'dark',r2=.225,par=p); torus((0,0,.36),.21,.024,'steel',par=p)
    cyl((0,0,.352),.19,.02,'dark',bev=0,par=p); cyl((0,0,.36),.10,.03,'copper',par=p,r2=.03)
def pose(a,q,t):
    x=q*lerp(WX,1.0,t); z=lerp(a['z'],.50,t); return (x,a['y'],z),(0,-q*lerp(90,9,t),0)
def wheels(t,q):
    for a in(F,B):
        c,rot=pose(a,q,t); y=a['y']
        for d in(-.09,.09): tube((q*.44,y+d,.46),(c[0]-q*lerp(.10,.0,t),y+d*.5,c[2]),.034,'steel')
        coil((q*.46,y,.98),(c[0]-q*lerp(.12,.10,t),y,c[2]+.04),.055)
        h.wheel(c,rot,t,q,r=a['r']-.075,spin=40*t)
def glow(i):
    fl=(1,.86,1.08,.93)[i]; hold()
    for o in new(lambda:(wheels(1,-1),wheels(1,1),jet(1))):
        if o.type=='MESH' and not o.data.materials[0].name.startswith('glow'): o.is_holdout=True
    p=piv((0,JY,JZ),(TILT,0,0)); cyl((0,0,.37),.185,.01,'core',bev=0,par=p)
    for r,l in((.20,.95),(.15,.72),(.09,.45)): cyl((0,0,.37+l*fl/2),r,l*fl,'flame',bev=0,r2=.012,par=p,n=48)
def go(fn,reg,samples,out,dirs,box=False):
    h.reset(); fn(); 
    if not box: tune()
    cam(reg,samples,box)
    for k in dirs:
        h.s.root.rotation_euler=(0,0,-2*math.pi*k/64); h.shot(f'{out}_{k:02d}.png')
def U(s): u=1-s/7; return u*u*(3-2*u)      # step 0 is folded for flight, 7 is wheels down
def gear(s,idp):
    hold(); L=new(lambda:wheels(U(s),-1)); R_=new(lambda:wheels(U(s),1))
    if idp:
        for g,c in((L,(0,1,0)),(R_,(0,0,1))): flat(g,lambda m:(1 if m.startswith('paint') else 0,c[1],c[2]))
if __name__=='__main__':
    job,o,d=sys.argv[1:4]; os.makedirs(o,exist_ok=True); dirs=range(*map(int,d.split(':')))
    if job=='id': go(ids,'gear',1,o+'/id',dirs,True); go(lambda:ids(False),'gear',1,o+'/idb',dirs,True)
    elif job=='patch': go(patch,'gear',20,o+'/patch',dirs)
    elif job=='jet': go(lambda:(hold(),jet(0)),'gear',24,o+'/jet',dirs)
    elif job[:4]=='glow': i=int(job[4]); go(lambda:glow(i),'glow',24,o+f'/glow{i}',dirs)
    elif job[0]=='g': i=int(job[1]); go(lambda:gear(i,False),'gear',20,o+f'/g{i}',dirs)
    elif job[0]=='m': i=int(job[1]); go(lambda:gear(i,True),'gear',12,o+f'/m{i}',dirs,True)
