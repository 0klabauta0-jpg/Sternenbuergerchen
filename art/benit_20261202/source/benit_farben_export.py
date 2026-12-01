import bpy,numpy as np,sys,json,hashlib
from pathlib import Path
D=Path(r'C:\dev\SternenBuergerchen\.worktrees\benit-figuren-20261202\art\benit_20261202');S=Path(r'C:\Users\bjoer\.codex\visualizations\2026\12\01\01a2338b-8dec-7223-a829-42b8a2d3b0af\godot_kristall')
variants=['01_klein','02_mittel','03_mittel','04_gross']; entries=[]
for j,name in enumerate(variants,1):
 for color in ['gruen','rot','blau']:
  bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
  bpy.ops.import_scene.gltf(filepath=str(S/('benit_massstab_'+name+'.glb')))
  obs=[o for o in bpy.context.scene.objects if o.type=='MESH'];obj=obs[0];mat=obj.data.materials[0]
  node=next(n for n in mat.node_tree.nodes if n.type=='TEX_IMAGE' and n.image)
  old=node.image
  if color!='gruen':
   w,h=old.size[:];pixels=np.empty(w*h*4,dtype=np.float32);old.pixels.foreach_get(pixels);p=pixels.reshape(-1,4);r=p[:,0].copy();g=p[:,1].copy();b=p[:,2].copy();mask=(g>r*1.35)&(g>b*1.15)&(g>.12)&((g-np.maximum(r,b))>.08)
   if color=='rot':p[mask,0]=g[mask];p[mask,1]=r[mask]*0.22;p[mask,2]=r[mask]*0.10
   else:p[mask,0]=r[mask];p[mask,1]=b[mask];p[mask,2]=g[mask]
   img=bpy.data.images.new('benit_'+color+'_'+str(j),width=w,height=h,alpha=True);img.pixels.foreach_set(pixels);img.pack();node.image=img
  node.image.scale(512,512); node.image.pack()
  target=D/('benit_'+color+'_%02d.glb'%j);bpy.ops.export_scene.gltf(filepath=str(target),export_format='GLB',export_apply=True);obj.data.calc_loop_triangles();entries.append({'file':target.name,'triangles':len(obj.data.loop_triangles),'sha256':hashlib.sha256(target.read_bytes()).hexdigest()});print('DONE',target.name,entries[-1]['triangles'])
(D/'manifest.json').write_text(json.dumps(entries,indent=2),encoding='utf8')
