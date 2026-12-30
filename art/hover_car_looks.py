"""Hover car looks. Original geometry; nothing is traced from game files.
Units are Factorio tiles. Car faces +Y, Z is up. t: 0 landed, 1 flying.
Run: pip install bpy pillow numpy, then python hover_car_looks.py big|anim|game [A|B|C].
Images go to ./out/."""
import bpy, math, os, sys
from mathutils import Vector, Matrix
R=math.radians
class S: pass
s=S()
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s.root=bpy.data.objects.new('root',None); bpy.context.scene.collection.objects.link(s.root); s.m={}
def lerp(a,b,t): return a+(b-a)*t
def mat(n):
    if n in s.m: return s.m[n]
    P=dict(paint=((.62,.20,.035),.35,.5),dark=((.045,.047,.05),.7,.5),steel=((.30,.29,.27),.85,.42),
      rubber=((.018,.018,.018),0,.85),glass=((.02,.045,.06),.3,.08),copper=((.55,.22,.09),.95,.35),
      holmium=((.50,.20,.30),.9,.3),seat=((.10,.055,.03),0,.8),hazard=((.65,.42,.03),.2,.5))
    G=dict(glow=((.12,.62,1),7),core=((.6,.9,1),14),lamp=((1,.75,.35),9),tail=((1,.05,.02),5),lampoff=((1,.7,.35),1.5),glowlow=((.12,.62,1),1.0))
    m=bpy.data.materials.new(n); 
    try: m.use_nodes=True
    except Exception: pass
    nt=m.node_tree; nt.nodes.clear(); N=nt.nodes; L=nt.links
    out=N.new('ShaderNodeOutputMaterial')
    if n in G:
        e=N.new('ShaderNodeEmission'); e.inputs[0].default_value=(*G[n][0],1); e.inputs[1].default_value=G[n][1]; L.new(e.outputs[0],out.inputs[0]); s.m[n]=m; return m
    if n=='flame':
        e=N.new('ShaderNodeEmission'); e.inputs[0].default_value=(.10,.5,1,1); e.inputs[1].default_value=5
        tr=N.new('ShaderNodeBsdfTransparent'); lw=N.new('ShaderNodeLayerWeight'); lw.inputs[0].default_value=.5
        q=N.new('ShaderNodeMath'); q.operation='SUBTRACT'; q.inputs[0].default_value=1; L.new(lw.outputs['Facing'],q.inputs[1])
        q2=N.new('ShaderNodeMath'); q2.operation='POWER'; q2.inputs[1].default_value=2.5; L.new(q.outputs[0],q2.inputs[0])
        q3=N.new('ShaderNodeMath'); q3.operation='MULTIPLY'; q3.inputs[1].default_value=.6; L.new(q2.outputs[0],q3.inputs[0])
        x=N.new('ShaderNodeMixShader'); L.new(q3.outputs[0],x.inputs[0]); L.new(tr.outputs[0],x.inputs[1]); L.new(e.outputs[0],x.inputs[2]); L.new(x.outputs[0],out.inputs[0]); s.m[n]=m; return m
    c,me,ro=P[n]; b=N.new('ShaderNodeBsdfPrincipled'); L.new(b.outputs[0],out.inputs[0])
    b.inputs['Metallic'].default_value=me; b.inputs['Roughness'].default_value=ro
    tc=N.new('ShaderNodeTexCoord'); no=N.new('ShaderNodeTexNoise'); no.inputs['Scale'].default_value=5; no.inputs['Detail'].default_value=9; no.inputs['Roughness'].default_value=.7
    L.new(tc.outputs['Object'],no.inputs['Vector'])
    r=N.new('ShaderNodeValToRGB'); L.new(no.outputs[0],r.inputs[0])
    w=tuple(x*.35+.02 for x in c); el=r.color_ramp.elements
    if n=='glass': w=c
    el[0].position=.36; el[0].color=(*w,1); el[1].position=.52; el[1].color=(*c,1)
    if n=='paint':
        g=N.new('ShaderNodeNewGeometry'); bv=N.new('ShaderNodeBevel'); bv.inputs[0].default_value=.03; bv.samples=6
        d=N.new('ShaderNodeVectorMath'); d.operation='DOT_PRODUCT'; L.new(g.outputs['Normal'],d.inputs[0]); L.new(bv.outputs[0],d.inputs[1])
        ad=N.new('ShaderNodeMath'); ad.operation='MULTIPLY_ADD'; L.new(no.outputs[0],ad.inputs[0]); ad.inputs[1].default_value=-.12; L.new(d.outputs['Value'],ad.inputs[2])
        r2=N.new('ShaderNodeValToRGB'); L.new(ad.outputs[0],r2.inputs[0]); e2=r2.color_ramp.elements
        e2[0].position=.83; e2[0].color=(.75,.75,.75,1); e2[1].position=.9; e2[1].color=(0,0,0,1)
        mx=N.new('ShaderNodeMixRGB'); L.new(r2.outputs[0],mx.inputs[0]); L.new(r.outputs[0],mx.inputs[1]); mx.inputs[2].default_value=(.32,.28,.24,1); L.new(mx.outputs[0],b.inputs['Base Color'])
    else: L.new(r.outputs[0],b.inputs['Base Color'])
    s.m[n]=m; return m
def add(me,m,bev,M,par,smooth=False):
    o=bpy.data.objects.new('p',me); bpy.context.scene.collection.objects.link(o); me.materials.append(mat(m))
    o.parent=par or s.root; o.matrix_local=M
    if smooth:
        for p in me.polygons: p.use_smooth=len(p.vertices)<=4
    if bev:
        b=o.modifiers.new('b','BEVEL'); b.width=bev; b.segments=2; b.limit_method='ANGLE'
    return o
def TR(c,rot=(0,0,0)):
    from mathutils import Euler
    return Matrix.Translation(c)@Euler([R(a) for a in rot]).to_matrix().to_4x4()
def mesh(v,f):
    me=bpy.data.meshes.new('m'); me.from_pydata(v,[],f); me.update(); return me
def box(c,d,m,bev=.02,rot=(0,0,0),par=None):
    x,y,z=[a/2 for a in d]
    v=[(i*x,j*y,k*z) for i in(-1,1) for j in(-1,1) for k in(-1,1)]
    return add(mesh(v,[(0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3)]),m,bev,TR(c,rot),par)
def prof(pts,w,m,bev=.03,x=0,w2=None,par=None,c=(0,0,0),rot=(0,0,0)):
    """extrude a (y,z) outline across x; w2 narrows points above the outline's middle"""
    n=len(pts); zs=[p[1] for p in pts]; zm=(min(zs)+max(zs))/2; w2=w if w2 is None else w2
    W=[(w2 if z>zm else w)/2 for _,z in pts]
    v=[(x-W[i],y,z) for i,(y,z) in enumerate(pts)]+[(x+W[i],y,z) for i,(y,z) in enumerate(pts)]
    f=[tuple(range(n)),tuple(range(2*n-1,n-1,-1))]+[(i,i+n,(i+1)%n+n,(i+1)%n) for i in range(n)]
    me=mesh(v,f); import bmesh; b=bmesh.new(); b.from_mesh(me); bmesh.ops.recalc_face_normals(b,faces=b.faces); b.to_mesh(me); b.free()
    return add(me,m,bev,TR(c,rot),par)
def cyl(c,r,h,m,rot=(0,0,0),bev=.012,n=32,r2=None,par=None):
    r2=r if r2 is None else r2
    v=[];f=[]
    for k,(rr,z) in enumerate(((r,-h/2),(r2,h/2))): v+=[(rr*math.cos(2*math.pi*i/n),rr*math.sin(2*math.pi*i/n),z) for i in range(n)]
    f=[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]+[tuple(range(n-1,-1,-1)),tuple(range(n,2*n))]
    return add(mesh(v,f),m,bev,TR(c,rot),par,True)
def torus(c,r,q,m,rot=(0,0,0),par=None,n=48,k=14,flat=1):
    v=[((r+q*math.cos(b))*math.cos(a),(r+q*math.cos(b))*math.sin(a),q*flat*math.sin(b)) for a in[2*math.pi*i/n for i in range(n)] for b in[2*math.pi*j/k for j in range(k)]]
    f=[(i*k+j,((i+1)%n)*k+j,((i+1)%n)*k+(j+1)%k,i*k+(j+1)%k) for i in range(n) for j in range(k)]
    return add(mesh(v,f),m,0,TR(c,rot),par,True)
def tube(a,b,r,m,par=None):
    a,b=Vector(a),Vector(b); d=b-a
    M=Matrix.Translation((a+b)/2)@d.to_track_quat('Z','Y').to_matrix().to_4x4()
    o=cyl((0,0,0),r,d.length,m,bev=0,n=14,par=par); o.matrix_local=M; return o
def piv(c,rot=(0,0,0),par=None):
    o=bpy.data.objects.new('e',None); bpy.context.scene.collection.objects.link(o); o.parent=par or s.root; o.matrix_local=TR(c,rot); return o
def mir(f):
    for q in(-1,1): f(q)

def turret(c,k=1,rail=False):
    p=piv(c); 
    cyl((0,0,0),.27*k,.09,'dark',par=p); cyl((0,0,.08),.2*k,.1,'steel',par=p)
    box((0,.0,.2),(.24,.34,.18),'paint',.03,par=p); box((.17,-.02,.2),(.12,.2,.16),'dark',par=p)
    if rail:
        for x in(-.055,.055): box((x,.6,.22),(.045,1.0,.09),'steel',.01,par=p)
        for y in(.35,.6,.85): box((0,y,.22),(.19,.06,.15),'copper',.01,par=p)
        box((0,.6,.22),(.05,.9,.04),'glow',0,par=p)
    else:
        for x in(-.05,.05): cyl((x,.42,.22),.032,.6,'dark',(90,0,0),par=p); cyl((x,.68,.22),.045,.12,'steel',(90,0,0),par=p)
def lamps(y,z,x=.42,r=.115):
    mir(lambda q:(cyl((q*x,y,z),r,.12,'dark',(90,0,0)),cyl((q*x,y+.055,z),r*.75,.03,'lamp',(90,0,0),bev=0)))
def engine(y=-.95,z=.72,w=.7):
    box((0,y,z),(w,.6,.3),'dark'); 
    for i in range(4): box((0,y-.21+i*.14,z+.19),(w*.55,.07,.12),'steel',.01)
    mir(lambda q:[cyl((q*w*.42,y-.2+i*.2,z+.14),.075,.22,'dark',(0,q*35,0)) for i in range(3)])
    mir(lambda q:tube((q*w*.5,y+.2,z+.05),(q*w*.5,y-.42,z+.02),.05,'copper'))
def cage(w=.52):
    f=(.42,.98);a=(.05,1.34);b=(-.55,1.34);e=(-1.15,.88)
    def g(q):
        x=q*w
        for i,j in((f,a),(a,b),(b,e)): tube((x*(1.08 if i in(f,e) else 1),*i),(x*(1.08 if j in(f,e) else 1),*j),.04,'dark')
    mir(g); tube((-w,*a),(w,*a),.04,'dark'); tube((-w,*b),(w,*b),.04,'dark')
def buggy_body():
    prof([(-1.3,.42),(1.2,.42),(1.36,.55),(1.36,.66),(-1.35,.7)],1.06,'dark')
    prof([(.32,.62),(1.34,.6),(1.38,.76),(1.15,.86),(.4,.98)],.92,'paint',.045,w2=.8)
    box((0,1.4,.64),(.6,.05,.2),'dark'); [box((x,1.43,.64),(.03,.03,.18),'steel',.005) for x in(-.2,-.1,0,.1,.2)]
    for y in(.65,.8,.95): box((0,y,.935-.12*(y-.6)),(.36,.05,.05),'dark',.01)
    prof([(-.62,.6),(.45,.6),(.42,.95),(-.62,1.0)],1.12,'paint',.04)
    prof([(.42,.96),(.06,1.29),(-.5,1.29),(-.6,.98)],1.0,'glass',.02,w2=.86)
    box((0,-.24,1.31),(.86,.58,.06),'paint',.025)
    engine(); cage()
    mir(lambda q:tube((q*.5,1.4,.5),(q*.5,1.5,.62),.035,'steel')); tube((-.6,1.5,.62),(.6,1.5,.62),.045,'steel')
    lamps(1.38,.74,.5); mir(lambda q:box((q*.42,-1.37,.62),(.14,.04,.07),'tail',.005))

def ring(c,rot,t,r=.36,spin=0):
    p=piv(c,rot)
    torus((0,0,0),r,.10,'rubber',par=p,flat=1.25); torus((0,0,0),r-.09,.035,'steel',par=p,flat=2.4)
    cyl((0,0,0),.10,.2,'steel',par=p)
    for i in range(6): 
        b=piv((0,0,0),(0,0,i*60+spin),p); box((.17,0,0),(.2,.085,.02),'dark',.004,(28,0,0),b)
    torus((0,0,-.10),r-.08,.022,'glow' if t>.15 else 'dark',par=p); torus((0,0,.11),r-.10,.014,'glow' if t>.15 else 'dark',par=p)
    return p
def thrust(c,r,l,t,par=None,rot=(180,0,0)):
    if t<.1: return
    cyl(c,r*.7,l*t*1.25,'flame',rot,0,r2=.02,par=par); cyl(c,r*.35,l*t*.8,'flame',rot,0,r2=.01,par=par)
def look_A(t):   # ring wheels that fold flat
    buggy_body(); turret((0,-.24,1.38))
    a=t
    for q in(-1,1):
        for y in(-.92,.88):
            x=q*lerp(.72,.98,a); z=lerp(.46,.50,a)
            tube((q*.45,y,.55),(x,y,z),.06,'steel'); ring((x,y,z),(0,q*lerp(90,8,a),0),t,spin=40*t)
            box((q*.64,y,.98 if y>0 else .96),(.26,.6,.05),'paint',.02,(0,q*8,0))
def look_B(t):   # mech-armour inspired: legs + jets
    prof([(-1.15,.45),(1.0,.45),(1.42,.62),(1.38,.76),(-1.2,.74)],1.12,'dark')
    prof([(.35,.66),(1.4,.66),(1.42,.78),(1.1,.92),(.35,1.04)],1.0,'paint',.05,w2=.78)
    prof([(-.75,.66),(.45,.66),(.42,1.02),(-.75,1.06)],1.24,'paint',.05,w2=1.1)
    prof([(.42,1.0),(.02,1.32),(-.55,1.32),(-.68,1.02)],.98,'glass',.02,w2=.78)
    box((0,-.3,1.34),(.8,.56,.07),'paint',.03); box((0,.95,.94),(.2,.5,.05),'holmium',.015,(-13,0,0))
    engine(-1.0,.76,.5); lamps(1.40,.72,.36,.1); turret((0,-.3,1.41))
    def g(q):
        # shoulder jets
        p=piv((q*.62,-.98,.98),(lerp(0,-38,t),0,0))
        cyl((0,0,0),.25,.62,'steel',par=p); cyl((0,0,.33),.25,.12,'paint',r2=.15,par=p); torus((0,0,.14),.25,.035,'holmium',par=p)
        cyl((0,0,-.40),.19,.2,'dark',(180,0,0),r2=.26,par=p); cyl((0,0,-.49),.2,.03,'glow' if t>.1 else 'dark',bev=0,par=p); thrust((0,0,-.5-.35*t),.3,.7,t,p)
        # four legs with foot pads and small lift jets
        for y,k in((.92,1),(-.45,-1)):
            box((q*.66,y,.66),(.3,.5,.26),'paint',.05)
            h=piv((q*.74,y,.6),(0,-q*lerp(0,-62,t),0)); L=lerp(.5,.34,t)
            tube((0,0,0),(q*.12,0,-L),.065,'steel',h); tube((0,.1,0),(q*.12,.06,-L),.03,'copper',h)
            box((q*.14,0,-L-.03),(.34,.4,.08),'dark',.025,par=h)
            cyl((q*.60,y,.50),.14,.05,'glow' if t>.1 else 'dark',bev=0); thrust((q*.60,y,.42-.16*t),.2,.36,t)
        box((q*.24,-1.36,.7),(.14,.04,.08),'tail',.005)
    mir(g)
def look_C(t):   # low skiff on two magnetic rails
    prof([(-1.25,.42),(.95,.42),(1.5,.55),(1.42,.66),(-1.3,.72)],.92,'dark',.03)
    prof([(-.7,.62),(1.46,.58),(1.2,.76),(.3,.93),(-.7,.97)],.94,'paint',.05,w2=.72)
    prof([(.5,.88),(.0,1.2),(-.5,1.2),(-.72,.92)],.8,'glass',.03,w2=.6)
    box((0,-.33,1.21),(.62,.44,.06),'paint',.03); engine(-1.0,.72,.56); turret((0,-.33,1.27),.92)
    lamps(1.36,.64,.27,.085)
    def g(q):
        x=q*lerp(.72,.88,t); z=lerp(.24,.42,t)
        for y in(.72,-.72): tube((q*.38,y,.56),(x,y,z+.1),.07,'steel'); 
        prof([(-1.3,-.14),(1.15,-.14),(1.5,.02),(1.2,.16),(-1.35,.16)],.32,'dark',.05,c=(x,0,z))
        prof([(-1.15,.1),(1.12,.1),(1.0,.23),(-1.1,.23)],.26,'paint',.04,c=(x,0,z))
        for y in(-.8,-.45,-.1,.25,.6): box((x,y,z+.03),(.37,.13,.33),'holmium' ,.02)
        box((x,0,z-.15),(.2,2.3,.03),'glow' if t>.1 else 'dark',0); box((x+q*.165,0,z-.02),(.02,2.2,.045),'glow' if t>.1 else 'dark',0)
        cyl((x,-1.4,z+.01),.13,.14,'steel',(90,0,0)); cyl((x,-1.48,z+.01),.1,.03,'glow' if t>.1 else 'dark',(90,0,0),0); thrust((x,-1.5-.25*t,z+.01),.17,.5,t,rot=(90,0,0))
        prof([(-1.4,.75),(-.95,.75),(-1.25,1.12),(-1.45,1.12)],.05,'paint',.015,x=q*.42)
        box((q*.26,-1.32,.64),(.16,.04,.05),'tail',.005)
    mir(g)
LOOKS=dict(A=look_A,B=look_B,C=look_C)
def build(l,t,heading,z=.62):
    """heading degrees clockwise from north"""
    reset(); LOOKS[l](t); s.root.location=(0,0,z*t); s.root.rotation_euler=(0,0,R(-heading))
def stage(w,h,ppt,samples=48,ground=True,cy=0.35):
    sc=bpy.context.scene; sc.render.engine='CYCLES'; sc.cycles.samples=samples; sc.cycles.use_denoising=True; sc.cycles.device='CPU'
    sc.render.resolution_x=w; sc.render.resolution_y=h; sc.view_settings.view_transform='Standard'
    cam=bpy.data.objects.new('c',bpy.data.cameras.new('c')); sc.collection.objects.link(cam); sc.camera=cam
    cam.data.type='ORTHO'; cam.data.ortho_scale=max(w,h)/ppt; cam.location=(0,-20,20+cy); cam.rotation_euler=(R(45),0,0)
    su=bpy.data.lights.new('s','SUN'); su.energy=3.6; su.angle=.03; su.color=(1,.95,.86); o=bpy.data.objects.new('s',su); sc.collection.objects.link(o)
    o.rotation_euler=Vector((.75,-.12,-1)).to_track_quat('-Z','Y').to_euler()
    wd=bpy.data.worlds.new('w'); sc.world=wd
    try: wd.use_nodes=True
    except Exception: pass
    bg=[n for n in wd.node_tree.nodes if n.type=='BACKGROUND']; bg=bg[0] if bg else wd.node_tree.nodes.new('ShaderNodeBackground')
    bg.inputs[0].default_value=(.55,.62,.72,1); bg.inputs[1].default_value=.75
    if not any(n.type=='OUTPUT_WORLD' for n in wd.node_tree.nodes):
        ou=wd.node_tree.nodes.new('ShaderNodeOutputWorld'); wd.node_tree.links.new(bg.outputs[0],ou.inputs[0])
    if ground:
        g=add(mesh([(-30,-30,0),(30,-30,0),(30,30,0),(-30,30,0)],[(0,1,2,3)]),'seat',0,Matrix(),None); g.parent=None
        m=bpy.data.materials.new('g'); 
        try: m.use_nodes=True
        except Exception: pass
        nt=m.node_tree; b=[n for n in nt.nodes if n.type=='BSDF_PRINCIPLED'][0]; b.inputs['Roughness'].default_value=1
        no=nt.nodes.new('ShaderNodeTexNoise'); no.inputs['Scale'].default_value=1.6; no.inputs['Detail'].default_value=12; no.inputs['Roughness'].default_value=.75
        tc=nt.nodes.new('ShaderNodeTexCoord'); nt.links.new(tc.outputs['Object'],no.inputs['Vector'])
        r=nt.nodes.new('ShaderNodeValToRGB'); e=r.color_ramp.elements; e[0].position=.3; e[0].color=(.075,.05,.03,1); e[1].position=.72; e[1].color=(.23,.165,.10,1)
        nt.links.new(no.outputs[0],r.inputs[0]); nt.links.new(r.outputs[0],b.inputs['Base Color']); g.data.materials[0]=m
def shot(path):
    bpy.context.scene.render.filepath=path; bpy.ops.render.render(write_still=True)
def bloom(path):
    from PIL import Image,ImageFilter; import numpy as np
    im=Image.open(path).convert('RGB'); a=np.asarray(im).astype(float)
    k=np.clip((a[...,2]-a[...,0]-70)/60,0,1)*(a[...,2]>200); h=Image.fromarray((a*k[...,None]).astype('uint8')); w=im.width
    g=sum(np.asarray(h.filter(ImageFilter.GaussianBlur(w*f))).astype(float)*c for f,c in((.008,.7),(.025,.7)))
    Image.fromarray((255-(255-a)*(255-np.clip(g,0,255))/255).astype('uint8')).save(path)
if __name__=='__main__':
    mode=sys.argv[1]
    for l in (sys.argv[2] if len(sys.argv)>2 else 'ABC'):
        if mode=='big':
            for t in(0,1): build(l,t,140); stage(900,760,205,48,cy=.75); f=f'out/{l}{t}.png'; shot(os.path.abspath(f)); bloom(f)
        if mode=='anim':
            for i in range(9):
                u=i/8; u=u*u*(3-2*u); build(l,u,140); stage(400,360,92,12,cy=.8); f=f'out/an_{l}{i}.png'; shot(os.path.abspath(f)); bloom(f)
        if mode=='game':
            for i in range(8): build(l,1 if i%2 else 0,i*45); stage(240,220,64,20,cy=.7); f=f'out/g_{l}{i}.png'; shot(os.path.abspath(f)); bloom(f)
