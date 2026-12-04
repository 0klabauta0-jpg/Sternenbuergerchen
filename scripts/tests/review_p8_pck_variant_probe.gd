extends SceneTree
## Decode only the two observed PCK constant slices; files stay untouched.
const OFFSET=4319504
const CASES=[[11528,36,"MeshInstance3D"],[11740,40,"OccluderInstance3D"]]
func _initialize()->void:
 var folder=OS.get_environment("SB_PCK_COMPARE_ROOT")
 if folder.is_empty():quit(2);return
 for entry in CASES:
  var values:Array=[]
  for sub in ["package/Sternenbuergerchen.pck","package_complete/Sternenbuergerchen.pck"]:
   var f=FileAccess.open(folder.path_join(sub),FileAccess.READ)
   if f==null:quit(2);return
   f.seek(OFFSET+int(entry[0]));var bytes=f.get_buffer(int(entry[1]));values.append(bytes_to_var(bytes))
  var ok:bool=values[0] is NodePath and values[1] is NodePath and values[0]==values[1] and String(values[0])==entry[2]
  print("PCK_VARIANT name=",entry[2]," a=",values[0]," b=",values[1]," same=",ok)
  if not ok:quit(1);return
 quit(0)
