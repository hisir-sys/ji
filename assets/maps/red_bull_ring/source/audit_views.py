
import bpy, os, json, numpy as np
from mathutils import Vector
d=os.path.dirname(bpy.data.filepath); j=json.load(open(d+'/data.json')); P=np.array(j['P']); Z=j['z']; N=len(P)
s=bpy.context.scene; cam=s.camera; old=(s.render.resolution_x,s.render.resolution_y,s.render.filepath)
s.render.resolution_x,s.render.resolution_y=640,360; s.render.image_settings.file_format='PNG'; cam.data.clip_end=8000
def at(i,h,off=0):
    t=P[(i+1)%N]-P[i-1]; t/=np.linalg.norm(t); return Vector((*(P[i%N]+np.array([-t[1],t[0]])*off),Z[i%N]+h))
def shot(n,p,q,lens=24):
    cam.location=p; cam.rotation_euler=(q-p).to_track_quat('-Z','Y').to_euler(); cam.data.lens=lens
    s.render.filepath=f'{d}/v{n}.png'; bpy.ops.render.render(write_still=True)
st=json.load(open(d+'/build_report.json'))['start_index']
shot(0,Vector((-180,-300,1500)),Vector((-180,340,0)),35)
shot(1,at(st-40,18,8),at(st+30,2))
shot(2,at(st-22,1.3,-2),at(st+10,2))
shot(3,at(165,1.2),at(195,1))
shot(4,at(865,1.2),at(900,1))
shot(5,at(1505,2.5,3),at(1525,2,-12))
tiles=[]
for n in range(6):
    im=bpy.data.images.load(f'{d}/v{n}.png',check_existing=False); a=np.empty(640*360*4,np.float32); im.pixels.foreach_get(a); tiles.append(a.reshape(360,640,4)); bpy.data.images.remove(im)
g=np.vstack([np.hstack(tiles[k:k+2]) for k in (4,2,0)])
o=bpy.data.images.new('audit2',1280,1080,alpha=True); o.pixels.foreach_set(g.ravel()); o.filepath_raw=d+'/audit.png'; o.file_format='PNG'; o.save(); bpy.data.images.remove(o)
s.render.resolution_x,s.render.resolution_y,s.render.filepath=old
