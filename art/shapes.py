"""Blender helpers for the Jet Car parts. Units are tiles, the car faces +Y, Z is up."""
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
    P=dict(paint=((.60,.21,.04),.3,.6),dark=((.045,.047,.05),.7,.5),steel=((.21,.20,.185),.85,.45),
      rubber=((.018,.018,.018),0,.85),glass=((.02,.045,.06),.3,.08),copper=((.55,.22,.09),.95,.35),
      holmium=((.50,.20,.30),.9,.3),seat=((.10,.055,.03),0,.8),spring=((.50,.33,.05),.4,.5))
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
    tc=N.new('ShaderNodeTexCoord'); no=N.new('ShaderNodeTexNoise'); no.inputs['Scale'].default_value=7; no.inputs['Detail'].default_value=9; no.inputs['Roughness'].default_value=.7
    L.new(tc.outputs['Object'],no.inputs['Vector'])
    r=N.new('ShaderNodeValToRGB'); L.new(no.outputs[0],r.inputs[0])
    w=tuple(x*.22+.022 for x in c); el=r.color_ramp.elements
    if n=='glass': w=c
    el[0].position=.42; el[0].color=(*w,1); el[1].position=.6; el[1].color=(*c,1)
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

def coil(a,b,r=.075,par=None,n=6):
    a,b=Vector(a),Vector(b); tube(a,b,.03,'steel',par); q=(b-a).to_track_quat('Z','Y').to_matrix().to_4x4()
    for i in range(n):
        o=torus((0,0,0),r,.02,'spring',par=par,n=18,k=6); o.matrix_local=Matrix.Translation(a.lerp(b,(i+.7)/(n+.4)))@q
def wheel(c,rot,t,q,r=.34,spin=0):
    """Wide tyre with a curved guard. Local Z is the axle; -Z faces out when landed and down in flight."""
    p=piv(c,rot); hw=.15
    torus((0,0,0),r-.07,.095,'rubber',par=p,flat=1.7)
    for i in range(20):
        b=piv((0,0,0),(0,0,i*18),p); box((r+.015,0,0),(.03,.045,.27),'rubber',.006,par=b)
    torus((0,0,0),r-.13,.03,'steel',par=p,flat=4.5); cyl((0,0,0),.085,.27,'steel',par=p)
    for i in range(6):
        b=piv((0,0,0),(0,0,i*60+spin),p); box((.15,0,-.02),(.16,.07,.02),'steel' if t<.15 else 'dark',.004,(26,0,0),b)
    g='glow' if t>.15 else 'dark'
    for z in(-.135,.135): torus((0,0,z),r-.135,.02,g,par=p)
    # curved guard hugging the tyre: up when landed, outward in flight
    n=9; R0,R1=r+.05,r+.09; A=[R(-68+136*k/n) for k in range(n+1)]
    v=[(q*rr*math.cos(a),rr*math.sin(a),z) for a in A for rr in(R0,R1) for z in(-hw-.03,hw+.03)]
    f=[(0,1,3,2),(4*n,4*n+2,4*n+3,4*n+1)]
    for k in range(n):
        a=4*k;b=a+4; f+=[(a,b,b+1,a+1),(a+2,a+3,b+3,b+2),(a,a+2,b+2,b),(a+1,b+1,b+3,a+3)]
    me=mesh(v,f); import bmesh; bm=bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm,faces=bm.faces); bm.to_mesh(me); bm.free()
    add(me,'paint',.015,Matrix(),p)
    for z,m in((-hw-.035,'steel'),(hw+.035,'steel'),(-.05,'dark')):   # metal trim and a seam, like the base fenders
        for k in range(n):
            c=[(q*(R1+.004)*math.cos(a),(R1+.004)*math.sin(a),z) for a in(A[k],A[k+1])]; tube(*c,.014 if m=='steel' else .007,m,p)
    for k in range(1,n,2): cyl((q*(R1+.004)*math.cos(A[k]),(R1+.004)*math.sin(A[k]),.06),.016,.02,'steel',(0,90,math.degrees(math.atan2(math.sin(A[k]),q*math.cos(A[k])))),0,n=8,par=p)
    return p
def thrust(c,r,l,t,par=None,rot=(180,0,0)):
    if t<.1: return
    cyl(c,r*.7,l*t*1.25,'flame',rot,0,r2=.02,par=par); cyl(c,r*.35,l*t*.8,'flame',rot,0,r2=.01,par=par)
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
