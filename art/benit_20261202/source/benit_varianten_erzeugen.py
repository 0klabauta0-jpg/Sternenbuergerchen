import bpy,bmesh,sys,json,math,hashlib
from pathlib import Path
D=Path(r'C:\Users\bjoer\.codex\visualizations\2026\12\01\01a2338b-8dec-7223-a829-42b8a2d3b0af'); G=D/'godot_kristall';sys.path.insert(0,r'C:\Users\bjoer\.codex\skills\blender-asset-qa\scripts');import qa_check
# variations keep the same reference identity, deform rock mesh and texture coherently.
configs=[('01_klein',0.0305,(0.68,0.68,0.60),-0.18),('02_mittel',0.0385,(0.94,0.90,0.88),0.05),('03_mittel',0.0435,(0.82,1.05,0.78),0.35),('04_gross',0.0490,(1.28,1.20,1.14),-0.10)]
results=[]
for name,ratio,scales,shear in configs:
 bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False);bpy.ops.import_scene.gltf(filepath=str(G/'kristall_kompatibel.glb'))
 objs=[o for o in bpy.context.scene.objects if o.type=='MESH']
 for o in objs:
  bm=bmesh.new();bm.from_mesh(o.data);bmesh.ops.remove_doubles(bm,verts=bm.verts[:],dist=.00001);bmesh.ops.delete(bm,geom=[e for e in bm.edges if not e.link_faces],context='EDGES');bm.to_mesh(o.data);bm.free()
  bpy.context.view_layer.objects.active=o;mod=o.modifiers.new('Reduction','DECIMATE');mod.ratio=ratio;bpy.ops.object.modifier_apply(modifier=mod.name)
  for v in o.data.vertices:
   x,y,z=v.co;v.co.x=x*scales[0]+max(z+0.15,0)*shear;v.co.y=y*scales[1];v.co.z=z*scales[2]
  o.data.update();o.data.calc_loop_triangles()
 tri=sum(len(o.data.loop_triangles) for o in objs);assert 500<=tri<=1000,(name,tri)
 for im in bpy.data.images:
  if im.source=='FILE' and not im.packed_file:
   try: im.pack()
   except: pass
 bpy.ops.wm.save_as_mainfile(filepath=str(D/('benit_'+name+'.blend')))
 glb=G/('benit_'+name+'.glb');bpy.ops.export_scene.gltf(filepath=str(glb),export_format='GLB',export_apply=True)
 qa=qa_check.run(objects=[o.name for o in objs]);results.append({'name':name,'triangles':tri,'materials':sum(len(o.data.materials) for o in objs),'sha256':hashlib.sha256(glb.read_bytes()).hexdigest(),'qa_pass':qa['pass'],'errors':qa['errors'],'warnings':qa['warnings']});print('RESULT',json.dumps(results[-1]))
(D/'benit_varianten_manifest.json').write_text(json.dumps(results,indent=2),encoding='utf8')
