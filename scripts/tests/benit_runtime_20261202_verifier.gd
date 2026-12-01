extends SceneTree
func _init():call_deferred('run')
func run():
 var v=load('res://scripts/terrain/location_resource_visuals.gd');var failed=0
 for c in ['gruen','rot','blau']:
  for n in range(1,5):
   var id='e2_benit_%s_%02d'%[c,n];var node=v.build({'id':id,'kind':'ore','visual_type_id':id,'visual_rotation_degrees':45,'visual_scale':1.3});root.add_child(node)
   if node.get_child_count()!=1:print('FAIL visual ',id);failed+=1
   elif abs(node.get_child(0).rotation_degrees.y-45)>0.01 or abs(node.get_child(0).scale.x-1.3)>0.01:print('FAIL transform ',id);failed+=1
   node.free()
 print('BENIT_RUNTIME_VISUAL ', 'PASS' if failed==0 else 'FAIL',' failed=',failed);quit(1 if failed else 0)
