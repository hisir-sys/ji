
import bpy, bmesh, json, os, math, numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.geometry import delaunay_2d_cdt
d=os.path.dirname(bpy.data.filepath); tex=d+'/textures'; os.makedirs(tex,exist_ok=True)
j=json.load(open(d+'/data.json')); osm=json.load(open(d+'/osm.json'))
P=np.array(j['P']); W=np.array(j['W']); N=len(P)
T=np.roll(P,-1,0)-np.roll(P,1,0); T/=np.linalg.norm(T,axis=1)[:,None]; L=np.c_[-T[:,1],T[:,0]]
def xy(g): 
    a=np.array([[(p['lon']-j['lon0'])*j['kx'],(p['lat']-j['lat0'])*j['ky']] for p in g])
    return a[:-1] if len(a)>2 and np.allclose(a[0],a[-1]) else a

# ---------- 1. tileable textures (noise filtered with FFT wraps seamlessly) ----------
S=1024; rng=np.random.default_rng(7)
def noise(scale):
    f=np.fft.fftfreq(S); k=np.hypot(*np.meshgrid(f,f))
    n=np.real(np.fft.ifft2(np.fft.fft2(rng.standard_normal((S,S)))*np.exp(-(k*scale)**2)))
    return (n-n.mean())/n.std()
def save(name,rgb,data=False):
    im=bpy.data.images.new(name,S,S,alpha=True)
    if data: im.colorspace_settings.name='Non-Color'
    im.pixels.foreach_set(np.dstack([np.clip(rgb,0,1),np.ones((S,S))]).astype(np.float32).ravel())
    im.filepath_raw=f'{tex}/{name}.jpg'; im.file_format='JPEG'; im.save(); im.pack(); return im
grain,mid,big=noise(1.5),noise(12),noise(90)
g=np.array([.20,.31,.09])*(1+.16*grain+.10*mid+.07*big)[...,None]
g[...,0]+=.025*np.clip(big,0,3)
stone=noise(2.5); a=(.23+.045*grain+.035*stone+.008*big)[...,None]*np.array([1,1,1.02])
h=grain*.6+stone
nx=-(np.roll(h,-1,1)-np.roll(h,1,1))*.35; ny=-(np.roll(h,-1,0)-np.roll(h,1,0))*.35
nv=np.dstack([nx,ny,np.ones((S,S))]); nv/=np.linalg.norm(nv,axis=2)[...,None]
new={'leafy_grass_diff':save('grass_green',g),
     'asphalt_02_diff':save('asphalt_albedo',a),
     'asphalt_02_nor':save('asphalt_normal',nv*.5+.5,True),
     'asphalt_02_rough':save('asphalt_rough',np.repeat((.82-.06*stone+.03*big)[...,None],3,2),True)}
for m in bpy.data.materials:
    if not m.use_nodes: continue
    for n in m.node_tree.nodes:
        if n.type=='TEX_IMAGE' and n.image:
            for k,im in new.items():
                if n.image.name.startswith(k): n.image=im

# ---------- terrain height lookup ----------
def bvh(o): return BVHTree.FromPolygons([o.matrix_world@v.co for v in o.data.vertices],[list(p.vertices) for p in o.data.polygons])
grass=bpy.data.objects['GRASS_Grass']; TB=bvh(grass)
def H(x,y):
    hit=TB.ray_cast(Vector((float(x),float(y),2000)),Vector((0,0,-1)))[0]
    if hit is None: hit=TB.find_nearest(Vector((float(x),float(y),0)))[0]
    return hit.z

# large-scale colour variation stored per vertex (survives glTF export)
me=grass.data
if 'Col' not in me.color_attributes: me.color_attributes.new('Col','FLOAT_COLOR','POINT')
for v,c in zip(me.vertices,me.color_attributes['Col'].data):
    x,y=v.co.x,v.co.y
    k=1+.14*math.sin(x/47+math.sin(y/31))*math.sin(y/59)+.07*math.sin((x+y)/13)
    c.color=(k,k,k*.95,1)
nt=grass.data.materials[0].node_tree; b=nt.nodes['Principled BSDF'] if 'Principled BSDF' in nt.nodes else next(n for n in nt.nodes if n.type=='BSDF_PRINCIPLED')
src=b.inputs['Base Color'].links[0].from_socket
if src.node.type!='MIX':
    mx=nt.nodes.new('ShaderNodeMix'); mx.data_type='RGBA'; mx.blend_type='MULTIPLY'; mx.inputs[0].default_value=1
    ca=nt.nodes.new('ShaderNodeVertexColor'); ca.layer_name='Col'
    nt.links.new(src,mx.inputs[6]); nt.links.new(ca.outputs['Color'],mx.inputs[7]); nt.links.new(mx.outputs[2],b.inputs['Base Color'])

# ---------- mesh helpers ----------
def mat(name,rgb,rough=.7,metal=0):
    m=bpy.data.materials.get('v2_'+name) or bpy.data.materials.new('v2_'+name); m.use_nodes=True
    b=next(n for n in m.node_tree.nodes if n.type=='BSDF_PRINCIPLED')
    b.inputs['Base Color'].default_value=(*rgb,1); b.inputs['Roughness'].default_value=rough; b.inputs['Metallic'].default_value=metal
    return m
M=dict(concrete=mat('concrete',(.38,.37,.35),.85), wall=mat('wall',(.72,.70,.65)), roof=mat('roof',(.20,.07,.05),.6),
       steel=mat('steel',(.35,.37,.4),.35,.9), glass=mat('glass',(.02,.05,.08),.08,.3), white=mat('white',(.8,.8,.8),.5),
       red=mat('red',(.55,.02,.02),.5), blue=mat('blue',(.01,.04,.25),.5), black=mat('black',(.015,.015,.015),.9),
       canopy=mat('canopy',(.55,.57,.6),.4,.4), gravel=bpy.data.materials['Gravel'])
buf={}
def face(coll,m,pts): buf.setdefault((coll,m),[]).append([tuple(map(float,p)) for p in pts])
def box(coll,m,c,u,v,su,sv,z0,z1):
    u=np.array(u,float); v=np.array(v,float); c=np.array(c[:2],float)
    q=[c+u*a*su/2+v*b_*sv/2 for a,b_ in ((-1,-1),(1,-1),(1,1),(-1,1))]
    lo=[(*p,z0) for p in q]; hi=[(*p,z1) for p in q]
    face(coll,m,hi); face(coll,m,lo[::-1])
    for i in range(4): face(coll,m,[lo[i],lo[(i+1)%4],hi[(i+1)%4],hi[i]])
def flush():
    for (coll,m),faces in buf.items():
        c=bpy.data.collections.get(coll)
        if not c: c=bpy.data.collections.new(coll); bpy.context.scene.collection.children.link(c)
        vs=[];fs=[]
        for f in faces: fs.append(list(range(len(vs),len(vs)+len(f)))); vs+=f
        me=bpy.data.meshes.new(coll+'_'+m); me.from_pydata(vs,[],fs); me.materials.append(M[m])
        uv=me.uv_layers.new(name='UVMap')
        for p in me.polygons:
            for li in p.loop_indices:
                co=me.vertices[me.loops[li].vertex_index].co; uv.data[li].uv=(co.x/6,co.y/6)
        c.objects.link(bpy.data.objects.new(coll+'_'+m,me))
def clear(name):
    c=bpy.data.collections.get(name)
    if c:
        for o in list(c.objects): bpy.data.objects.remove(o,do_unlink=True)
for n in ('GRANDSTAND','PIT_BUILDING','GRAVEL_TRAP','BUILDINGS','TRACKSIDE'): clear(n)

ways=[(e['tags'],xy(e['geometry']),e['id']) for e in osm['elements']]
def near(p): return int(np.argmin(((P-p)**2).sum(1)))

# ---------- 2. grandstands on real footprints, following their curve ----------
stands=[]
for t,g,i in ways:
    if t.get('building')!='grandstand': continue
    c=g.mean(0); ax=np.linalg.svd(g-c)[2][0]; side=np.array([-ax[1],ax[0]])
    if np.dot(P[near(c)]-c,side)>0: side=-side          # side now points AWAY from the track
    # walk every polygon edge to get front/back depth in slices along the long axis
    dense=np.vstack([g[k]+(g[(k+1)%len(g)]-g[k])*np.linspace(0,1,60)[:,None] for k in range(len(g))])
    u=(dense-c)@ax; v=(dense-c)@side
    n=max(2,int((u.max()-u.min())/6)); edges=np.linspace(u.min(),u.max(),n+1); sl=[]
    for a_,b_ in zip(edges[:-1],edges[1:]):
        s=(u>=a_)&(u<=b_)
        if s.any(): sl.append((a_,b_,v[s].min(),min(v[s].max(),v[s].min()+28)))
    rows=10; roofed=t.get('name') in ('Start/Ziel Tribüne','Red Bull Tribüne','Steiermark Tribüne')
    front=[]
    for k,(a_,b_,f,bk) in enumerate(sl):
        mid_=c+ax*(a_+b_)/2; dep=(bk-f)/rows
        z=max(H(*(mid_+side*f)),H(*(mid_+side*(f+bk)/2))); zlow=min(H(*(mid_+side*f)),H(*(mid_+side*bk)))-1
        for r in range(rows):
            cc=mid_+side*(f+dep*(r+.5)); top=z+1.2+r*.55
            box('GRANDSTAND','concrete',cc,ax,side,b_-a_,dep,zlow,top)
            seat=('red','white','blue')[(k//2)%3]
            for sx in np.arange(a_+.8,b_-.6,.62):
                if abs(sx-(a_+b_)/2)<.4: continue                      # stair aisle
                sp=c+ax*sx+side*(f+dep*(r+.55))
                box('GRANDSTAND',seat,sp,ax,side,.46,.4,top,top+.42)
        topz=z+1.2+rows*.55
        box('GRANDSTAND','concrete',mid_+side*(bk+.2),ax,side,b_-a_,.4,zlow,topz+1)
        if roofed:
            for uu in (a_+.15,):
                box('GRANDSTAND','steel',c+ax*uu+side*(bk+.6),ax,side,.35,.35,zlow,topz+4.2)
            q=[c+ax*a_+side*(f+1),c+ax*b_+side*(f+1),c+ax*b_+side*(bk+1),c+ax*a_+side*(bk+1)]
            zz=[topz+3.4,topz+3.4,topz+4.6,topz+4.6]
            up=[(*p,h_) for p,h_ in zip(q,zz)]; dn=[(*p,h_-.25) for p,h_ in zip(q,zz)]
            face('GRANDSTAND','canopy',up); face('GRANDSTAND','canopy',dn[::-1])
            for e in range(4): face('GRANDSTAND','canopy',[dn[e],dn[(e+1)%4],up[(e+1)%4],up[e]])
        front.append((c+ax*(a_+b_)/2+side*(f-2.5), b_-a_, z))
    for p,ln,z in front:                                              # catch fence in front
        gz=H(*p)
        box('TRACKSIDE','steel',p-ax*ln/2,ax,side,.12,.12,gz-.3,gz+3.5)
        for hh in (.9,1.5,2.1,2.7,3.3): box('TRACKSIDE','steel',p,ax,side,ln,.03,gz+hh,gz+hh+.03)
    stands.append({'name':t.get('name'),'osm_way':i})

# ---------- 3. buildings from real footprints ----------
nb=0
for t,g,i in ways:
    if 'building' not in t or t['building']=='grandstand' or len(g)<3: continue
    c=g.mean(0)
    if np.sqrt(((P-c)**2).sum(1).min())<10: continue                   # never on the road
    zs=[H(*p) for p in g]; z0=min(zs)-.5; pit=t.get('name')=='Box'
    coll='PIT_BUILDING' if pit else 'BUILDINGS'; z1=max(zs)+(8.5 if pit else 3.6+(i%3)*.8); nb+=1
    for k in range(len(g)):
        a_,b_=g[k],g[(k+1)%len(g)]
        face(coll,'white' if pit else 'wall',[(*a_,z0),(*b_,z0),(*b_,z1),(*a_,z1)])
        e=b_-a_; ln=np.linalg.norm(e)
        if ln<3: continue
        e=e/ln; out=np.array([e[1],-e[0]])
        if np.dot((a_+b_)/2-c,out)<0: out=-out
        for s in np.arange(1.8,ln-1.2,5 if pit else 3.5):              # doors and windows with depth
            p=a_+e*s+out*.06; gz=H(*p)
            if pit:
                box(coll,'black',p,e,out,3.8,.12,gz,gz+3.2); box(coll,'glass',p,e,out,4.6,.12,gz+4.6,gz+7.2)
            else: box(coll,'glass',p,e,out,1.1,.12,max(zs)+1,max(zs)+2.3)
    face(coll,'canopy' if pit else 'roof',[(*p,z1) for p in g])
    if pit:
        ax=np.linalg.svd(g-c)[2][0]; end=c+ax*((g-c)@ax).max()*.92; sd=np.array([-ax[1],ax[0]])
        box(coll,'concrete',end,ax,sd,7,7,z1,z1+10); box(coll,'glass',end,ax,sd,9,9,z1+10,z1+13); box(coll,'white',end,ax,sd,10,10,z1+13,z1+13.6)

# ---------- 4. gravel traps from real footprints, draped on terrain ----------
ng=0
for t,g,i in ways:
    if t.get('natural')!='shingle' or len(g)<3: continue
    g=np.vstack([g[k]+(g[(k+1)%len(g)]-g[k])*np.linspace(0,1,max(2,int(np.linalg.norm(g[(k+1)%len(g)]-g[k])/2.5)+1),endpoint=False)[:,None] for k in range(len(g))])
    mn,mx_=g.min(0),g.max(0); n=len(g)
    pts=[Vector(p) for p in g]+[Vector((x,y)) for x in np.arange(mn[0],mx_[0],3) for y in np.arange(mn[1],mx_[1],3)]
    V,_,F,*_=delaunay_2d_cdt(pts,[(k,(k+1)%n) for k in range(n)],[list(range(n))],1,1e-4)
    for f in F:
        q=[np.array(V[k]) for k in f]; c=sum(q)/len(q); k=near(c)
        if np.linalg.norm(P[k]-c)<W[k].max()+2: continue               # keep off the asphalt
        face('GRAVEL_TRAP','gravel',[(*p,H(*p)+.16) for p in q])
    ng+=1

# ---------- 5. trackside: drains, start gantry, grid boxes, braking boards ----------
RB=bvh(bpy.data.objects['ASPHALT_MAIN_AsphaltRubbered'])
def RZ(p):
    h=RB.ray_cast(Vector((float(p[0]),float(p[1]),2000)),Vector((0,0,-1)))[0]
    return h.z if h else H(*p)
curbs=[bvh(o) for o in bpy.data.collections['CURB_RUMBLE'].objects]
for i in range(0,N,2):
    for s,w in ((1,W[i][0]),(-1,W[i][1])):
        c=P[i]+L[i]*s*(w+.18); inner=P[i]+L[i]*s*(w-.15)
        q=Vector((float(c[0]),float(c[1]),RZ(inner)))
        if any(cb.find_nearest(q,1.8)[0] for cb in curbs): continue
        box('TRACKSIDE','black',c,T[i],L[i],1.6,.16,RZ(inner)-.08,RZ(inner)+.012)
pit=next((g for t,g,i in ways if t.get('name')=='Box'),None)
start=near(pit.mean(0))
def paint(i,off,lu,lv):
    c=P[i]+L[i]*off; z=RZ(c)
    box('TRACKSIDE','white',c,T[i],L[i],lu,lv,z,z+.015)
paint(start,0,.5,float(W[start].sum()))
for k in range(20):
    i=(start-4-k*3)%N; off=2.8 if k%2 else -2.8
    paint(i,off,.2,2.4)
    for s in (-1.2,1.2): paint((i-1)%N,off+s,1.6,.15)
i=start; w=float(W[i].max())+1.5
for s in (1,-1): p=P[i]+L[i]*s*w; box('TRACKSIDE','steel',p,T[i],L[i],.6,.6,H(*p)-.5,RZ(P[i])+7)
box('TRACKSIDE','black',P[i],T[i],L[i],.9,2*w,RZ(P[i])+6,RZ(P[i])+7)
for k in range(5): box('TRACKSIDE','red',P[i]+L[i]*(k-2)*1.2-T[i]*.5,T[i],L[i],.15,.55,RZ(P[i])+6.2,RZ(P[i])+6.75)
corners=json.load(open(d+'/corners.json'))['corners']
for a_,ap,ex,ang,turn in corners:
    if ang<40: continue
    for stripes,dist in ((3,150),(2,100),(1,50)):
        i=(a_-int(dist/2.5))%N; s=-1 if turn=='R' else 1
        p=P[i]+L[i]*s*(float(W[i].max())+2.5); z=H(*p)
        box('TRACKSIDE','white',p,T[i],L[i],.12,1.3,z+.25,z+1.45)
        for k in range(stripes): box('TRACKSIDE','black',p-T[i]*.08,T[i],L[i],.05,1.1,z+.4+k*.33,z+.55+k*.33)
flush()

# ---------- 6. remove trees that now stand inside something ----------
solid=[g for t,g,i in ways if t.get('building') or t.get('natural')=='shingle']
def inside(p,g):
    x,y=p; r=False
    for (x1,y1),(x2,y2) in zip(g,np.roll(g,-1,0)):
        if (y1>y)!=(y2>y) and x<(x2-x1)*(y-y1)/(y2-y1)+x1: r=not r
    return r
boxes=[(g.min(0)-4,g.max(0)+4) for g in solid]; cut=0
for o in list(bpy.data.collections['FOLIAGE'].objects):
    p=np.array(o.matrix_world.translation[:2])
    if any((p>=a_).all() and (p<=b_).all() for a_,b_ in boxes) or ((P-p)**2).sum(1).min()<18**2:
        bpy.data.objects.remove(o,do_unlink=True); cut+=1

# ---------- 7. sun for Spielberg, 1 July 15:00 local: elevation 57, azimuth 233 ----------
el,az=math.radians(57),math.radians(233)
sun=bpy.data.collections['LIGHT'].objects[0]
sun.rotation_euler=Vector((math.sin(az)*math.cos(el),math.cos(az)*math.cos(el),math.sin(el))).to_track_quat('Z','Y').to_euler()
json.dump({'stands':stands,'buildings':nb,'gravel_traps':ng,'start_index':start},open(d+'/build_report.json','w'))
print('stands',len(stands),'buildings',nb,'gravel',ng,'trees removed',cut,'start',start, 'trees left',len(bpy.data.collections['FOLIAGE'].objects),
      'tree meshes',len({o.data.name for o in bpy.data.collections['FOLIAGE'].objects}))

# ---------- 8. cut barriers that run through the middle of a gravel trap ----------
import bmesh
gr=[g for t,g,i in ways if t.get('natural')=='shingle' and len(g)>2]
def deep(p):
    for g in gr:
        if (p>=g.min(0)).all() and (p<=g.max(0)).all() and inside(p,g):
            a_=g; e=np.roll(g,-1,0)-g
            u=np.clip(((p-a_)*e).sum(1)/((e*e).sum(1)+1e-9),0,1)
            if np.linalg.norm(a_+e*u[:,None]-p,axis=1).min()>3: return True
    return False
rem=0
for o in bpy.data.collections['WALL_ARMCO'].objects:
    bm=bmesh.new(); bm.from_mesh(o.data)
    kill=[f for f in bm.faces if deep(np.array(f.calc_center_median()[:2]))]
    rem+=len(kill); bmesh.ops.delete(bm,geom=kill,context='FACES'); bm.to_mesh(o.data); bm.free()
print('barrier faces removed',rem)
