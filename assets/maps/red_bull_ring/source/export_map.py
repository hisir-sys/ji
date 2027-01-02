
import bpy, os, json, numpy as np
d=os.path.dirname(bpy.data.filepath); out=d+'/export'; os.makedirs(out,exist_ok=True)
j=json.load(open(d+'/data.json')); osm=json.load(open(d+'/osm.json')); rep=json.load(open(d+'/build_report.json'))
groups={'track':['ASPHALT_MAIN','ASPHALT_RUNOFF','CURB_RUMBLE','PIT_LANE','GRAVEL_TRAP','GRASS'],
        'scenery':['WALL_ARMCO','WALL_SAFER','PIT_BUILDING','GRANDSTAND','BUILDINGS','TRACKSIDE','PROPS'],
        'foliage':['FOLIAGE']}
for name,colls in groups.items():
    bpy.ops.object.select_all(action='DESELECT')
    for c in colls:
        for o in bpy.data.collections[c].objects: o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=f'{out}/{name}.glb',export_format='GLB',use_selection=True,export_yup=True,
        export_gpu_instances=(name=='foliage'),export_draco_mesh_compression_enable=True,
        export_draco_position_quantization=16,export_image_format='WEBP',export_cameras=False,export_lights=False)
os.makedirs(out+'/godot',exist_ok=True)
for name,colls in groups.items():
    bpy.ops.object.select_all(action='DESELECT')
    for c in colls:
        for o in bpy.data.collections[c].objects: o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=f'{out}/godot/{name}.glb',export_format='GLB',use_selection=True,export_yup=True,export_cameras=False,export_lights=False)
hdr=next(i for i in bpy.data.images if i.name.endswith('.hdr'))
hdr.filepath_raw=out+'/sky.hdr'; hdr.file_format='HDR'; hdr.save()
P=np.array(j['P']); W=np.array(j['W']); Z=np.array(j['z']); R=np.array(j['race']); N=len(P)
T=np.roll(P,-1,0)-np.roll(P,1,0); T/=np.linalg.norm(T,axis=1)[:,None]; L=np.c_[-T[:,1],T[:,0]]
def three(p,z): return [round(float(p[0]),3),round(float(z),3),round(float(-p[1]),3)]
st=rep['start_index']; order=[(st+k)%N for k in range(N)]
pit=next(e for e in osm['elements'] if e['tags'].get('name')=='Boxenstraße')
g=np.array([[(p['lon']-j['lon0'])*j['kx'],(p['lat']-j['lat0'])*j['ky']] for p in pit['geometry']])
s=np.r_[0,np.cumsum(np.linalg.norm(np.diff(g,axis=0),axis=1))]
boxes=[]
for k,u in enumerate(np.linspace(s[-1]*.3,s[-1]*.7,20)):
    p=np.array([np.interp(u,s,g[:,0]),np.interp(u,s,g[:,1])]); i=int(np.argmin(((P-p)**2).sum(1)))
    boxes.append({'id':k+1,'position':three(p,Z[i])})
corners=json.load(open(d+'/corners.json'))['corners']
man={'circuit':'Red Bull Ring, Spielberg, Austria','origin':{'lat':j['lat0'],'lon':j['lon0']},
 'axes':'three.js: x east, y up, z south; metres','length_m':round(float(np.linalg.norm(np.diff(np.r_[P,P[:1]],axis=0),axis=1).sum()),1),
 'elevation_range_m':round(float(Z.max()-Z.min()),1),
 'start_index':0,'start_heading_xz':[round(float(T[st][0]),4),round(float(-T[st][1]),4)],
 'centerline':[three(P[i],Z[i]) for i in order],
 'half_widths_left_right':[[round(float(a),2),round(float(b),2)] for a,b in W[order]],
 'racing_line':[three(P[i]-L[i]*R[i],Z[i]) for i in order],
 'sector_gate_indices':[0,N//3,2*N//3],
 'pit_boxes':boxes,
 'corners':[{'entry':(a-st)%N,'apex':(b-st)%N,'exit':(c-st)%N,'angle_deg':g_,'direction':t} for a,b,c,g_,t in corners],
 'surface_tags':{n:'object name prefix' for n in groups['track']+['WALL_ARMCO','WALL_SAFER']},
 'draw_files':['track.glb','scenery.glb','foliage.glb','sky.hdr'],
 'confidence':{
   'centerline':'high - checked against OpenStreetMap named corner ways, about 1-4 m',
   'building_grandstand_gravel_footprints':'high - OpenStreetMap',
   'building_and_grandstand_heights':'low - estimated',
   'track_widths':'low - not surveyed',
   'elevation':'medium-low - DEM source from earlier session not recorded',
   'banking_camber':'low - approximated, no surveyed data',
   'kerbs_barriers_marshal_posts':'low - procedural placement',
   'start_line_pit_boxes_sectors_braking_boards':'low - estimated'},
 'attribution':'Map data (c) OpenStreetMap contributors, ODbL. Textures and HDRI: Poly Haven (CC0) and procedural.'}
json.dump(man,open(out+'/track_manifest.json','w'))
print('race offset at first right-hand apex',R[corners[0][1]],'start',st)
for f in os.listdir(out): print(f,os.path.getsize(out+'/'+f))
