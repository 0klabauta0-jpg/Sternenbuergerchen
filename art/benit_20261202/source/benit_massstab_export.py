import bpy,json,hashlib
from pathlib import Path
D=Path(r'C:\Users\bjoer\.codex\visualizations\2026\12\01\01a2338b-8dec-7223-a829-42b8a2d3b0af'); G=D/'godot_kristall'; rows=[]
for name,factor,height in [('01_klein',.52201628801201,.26),('02_mittel',.47912335169475,.35),('03_mittel',.66410356778549,.43),('04_gross',.54949080525955,.52)]:
 bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False);bpy.ops.import_scene.gltf(filepath=str(G/('benit_'+name+'.glb')))
 obs=[x for x in bpy.context.scene.objects if x.type=='MESH']; coords=[o.matrix_world @ v.co for o in obs for v in o.data.vertices];low=min(v.z for v in coords);cx=(min(v.x for v in coords)+max(v.x for v in coords))/2;cy=(min(v.y for v in coords)+max(v.y for v in coords))/2
 for o in obs:
  for v in o.data.vertices:
   v.co.x=(v.co.x-cx)*factor;v.co.y=(v.co.y-cy)*factor;v.co.z=(v.co.z-low)*factor
  o.data.update();o.data.calc_loop_triangles()
 out=G/('benit_massstab_'+name+'.glb');bpy.ops.export_scene.gltf(filepath=str(out),export_format='GLB',export_apply=True);rows.append({'name':name,'height_target':height,'triangles':sum(len(o.data.loop_triangles) for o in obs),'sha256':hashlib.sha256(out.read_bytes()).hexdigest()});print('DONE',name,rows[-1]['triangles'])
(D/'benit_massstab_manifest.json').write_text(json.dumps(rows,indent=2),encoding='utf8')
