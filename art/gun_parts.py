"""Render the Jet Tank's artillery gun, which rises out of the turret: gun_parts.py <gun|shadow><step> <out dir> <dir,dir,...>
Steps 0-7 raise it (7 is ready), 8-11 are the recoil, from fully back to nearly home."""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import tank_parts as t, parts as p, shapes as h, bpy, math
from shapes import *
from mathutils import Matrix
p.ORG=(262.5,262); p.REG['gun']=(66,0,392,392); p.REG['shadow']=(120,110,500,320)   # on the canvas with PAD around it
TOP=2.02; TILT=26; LENGTH=2.25; STEPS=12; FAT=1.32; KICK=(.62,.40,.20,.06); HEAT=(1.,.45,.18,.05)
def ease(v): v=min(1,max(0,v)); return v*v*(3-2*v)
def extra(n,c,metal=.45,rough=.42):
    def make():
        m=t.h_mat('steel'); del h.s.m['steel']; h.s.m[n]=m; m.name=n
        for x in m.node_tree.nodes:
            if x.type=='VALTORGB': e=x.color_ramp.elements; e[0].color=(*[v*.35 for v in c],1); e[1].color=(*c,1)
            if x.type=='BSDF_PRINCIPLED': x.inputs['Metallic'].default_value=metal; x.inputs['Roughness'].default_value=rough
        return m
    return make
MATS=dict(olive=extra('olive',(.21,.215,.165)),pale=extra('pale',(.36,.38,.32)),red=extra('red',(.45,.035,.02),0,.5))
old=h.mat
def heat(n,v):
    m=bpy.data.materials.new(n); m.use_nodes=True; nt=m.node_tree; nt.nodes.clear(); e=nt.nodes.new('ShaderNodeEmission'); o=nt.nodes.new('ShaderNodeOutputMaterial')
    e.inputs[0].default_value=(1,.16+.35*v,.01+.15*v,1); e.inputs[1].default_value=.3+4*v; nt.links.new(e.outputs[0],o.inputs[0]); h.s.m[n]=m; return m
def mat(n):
    if n in h.s.m: return h.s.m[n]
    return MATS[n]() if n in MATS else old(n)
h.mat=mat
def dome():                                # the turret the gun comes out of
    cyl((0,0,1.42),.56,.5,'dark',bev=0); cyl((0,0,1.75),.50,.18,'dark',bev=0,r2=.27)
def gun(step):
    up=ease(step/3.5); out=ease((step-2.5)/4.5); back=KICK[step-8] if step>7 else 0; hot=HEAT[step-8] if step>7 else 0
    if hot: heat('hot',hot)
    hm='hot' if hot else 'dark'
    z=TOP-.95*(1-up); base=piv((0,0,z))
    cyl((0,0,-.22),.30,.16,'olive',par=base,r2=.26); torus((0,0,-.24),.30,.03,'steel',par=base)
    for i in range(10): a=math.radians(i*36); cyl((.27*math.cos(a),.27*math.sin(a),-.13),.02,.03,'steel',par=base,n=8,bev=0)
    for q in(-1,1):                        # cheeks that hold the cradle
        prof([(-.26,-.20),(.22,-.20),(.10,.12),(-.12,.12)],.07,'olive',.015,x=q*.21,par=base); cyl((q*.26,0,.02),.075,.06,'steel',(0,90,0),par=base); cyl((q*.30,0,.02),.035,.03,'red',(0,90,0),par=base)
    a=piv((0,0,.02),(lerp(78,TILT,out),0,0),base)      # local Y points along the barrel
    box((0,.05,0),(.30,.62,.24),'olive',.03,par=a); box((0,.12,.13),(.20,.40,.06),'pale',.015,par=a)
    for q in(-1,1): tube((q*.11,-.2,.21),(q*.11,.75,.21),.052,'steel',a); tube((q*.11,.55,.21),(q*.11,.80,.21),.065,'olive',a)   # recoil cylinders
    b=piv((0,-back,0),(0,0,0),a); y=lambda v:v*lerp(.32,1,out)
    def seg(y0,y1,r0,r1,m): cyl((0,(y0+y1)/2,0),r0*FAT,y1-y0,m,(-90,0,0),.008,par=b,r2=r1*FAT)
    box((0,-.36,0),(.25,.26,.25),'dark',.03,par=b); cyl((0,-.51,0),.09,.05,'steel',(90,0,0),par=b); box((.15,-.36,.03),(.05,.12,.08),'red',.01,par=b)
    seg(-.25,y(.95),.135,.125,'olive'); seg(y(.95)-.03,y(1.02),.145,.145,'steel'); seg(y(1.0),y(1.62),.100,.095,'pale'); seg(y(1.60),y(1.66),.115,.115,'steel'); seg(y(1.62),y(1.95),.082,.080,'pale')
    seg(y(1.92),LENGTH*lerp(.32,1,out)-.02,.125,.135,'olive'); e=LENGTH*lerp(.32,1,out)
    torus((0,e-.02,0),.105*FAT,.035,hm,(90,0,0),par=b,k=8); cyl((0,e-.02,0),.095*FAT,.03,hm,(90,0,0),0,par=b)
    for v in(.10,.20):                     # muzzle brake slots
        for q in(-1,1): box((q*.115*FAT,e-v-.03,0),(.05,.055,.15),hm,.004,par=b)
def hold():
    for o in p.new(dome): o.is_holdout=True
def shadow(step,out,dirs):                 # the game's light throws a shadow 1.06 tiles east for each tile of height
    for k in dirs:
        h.reset(); gun(step); bpy.context.view_layer.update(); R_=Matrix.Rotation(-2*math.pi*k/64,4,'Z'); S=Matrix(((1,0,1.06,0),(0,1,0,0),(0,0,.001,0),(0,0,0,1)))
        O=[o for o in bpy.data.objects if o.type=='MESH']; p.flat(O,lambda m:(1,1,1))
        for o in O: M=S@R_@o.matrix_world.copy(); o.modifiers.clear(); o.parent=None; o.data.transform(M); o.matrix_world=Matrix()
        p.cam('shadow',8,False); bpy.context.scene.cycles.use_denoising=False; h.shot(f'{out}_{k:02d}.png')
if __name__=='__main__':
    job,o,d=sys.argv[1:4]; os.makedirs(o,exist_ok=True); D=[int(x) for x in d.split(',')]
    if job.startswith('shadow'): shadow(int(job[6:]),o+'/'+job,D)
    else: s=int(job[3:]); p.go(lambda:(hold(),gun(s)),'gun',20,o+'/'+job,D)
