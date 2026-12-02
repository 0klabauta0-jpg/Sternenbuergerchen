extends SceneTree
const SUPPLY=preload('res://scripts/core/singleplayer_supply_state.gd')
var failed=0
func check(ok:bool,name:String):
 if not ok:failed+=1;print('FAIL ',name)
func _init():call_deferred('run')
func run():
 var s=SUPPLY.new();check(s.configure().get('ok',false),'configure')
 if not s.has_method('register_editor_resource_sites'):
  print('FAIL registration API missing');quit(1);return
 var location='satellite_crash';var stock=s.get_location_resources(location);var before=stock.export_state();var id='e2_vorkommen_5_15'
 var extra={id:{'id':id,'name':'B-Benit abbauen','item_id':'b_benit','quantity':5,'required_tool':'mining_tool','duration_seconds':4.0,'radius_world':96.0,'discovery_radius_world':384.0,'grid':[5,15],'kind':'ore','visual_type_id':'e2_benit_rot_01','visual_rotation_degrees':45.0,'visual_scale':1.0}}
 var setup=load('res://scripts/tests/mission_test_setup.gd').new()
 var scenario=load('res://scripts/mission/mission_scenario_data.gd').new()
 scenario.vertical_slice={'resource_sites':[extra[id]]};setup.set('_mission_scenario',scenario)
 check(setup.has_method('get_editor_resource_sites'),'mission setup exposes editor sites')
 if setup.has_method('get_editor_resource_sites'):check(setup.call('get_editor_resource_sites').has(id),'mission setup supplies editor sites')
 setup.free()
 check(s.register_editor_resource_sites(location,extra).get('ok',false),'register existing location')
 check(s.get_location_resources(location)==stock,'same owner')
 check(stock.get_site_snapshot(id).get('remaining')==5,'new full')
 check(stock.get_site_snapshot('iron_ridge_01').get('remaining')==before.iron_ridge_01.remaining,'old preserved')
 stock.discover(id);stock.consume(id)
 check(s.register_editor_resource_sites(location,extra).get('ok',false),'idempotent revisit')
 check(stock.get_site_snapshot(id).get('remaining')==0,'revisit does not refill')
 var snapshot=s.export_state();var fresh=SUPPLY.new();var result=fresh.restore_state(snapshot)
 check(result.get('ok',false),'save restore '+str(result))
 if result.get('ok',false):
  var restored=fresh.get_location_resources(location).get_site_snapshot(id)
  check(restored.get('remaining')==0 and restored.get('discovered')==true,'persist depletion')
  check(fresh.register_editor_resource_sites(location,extra).get('ok',false),'registered again after restore')
  check(fresh.get_location_resources(location).get_site_snapshot(id).get('remaining')==0,'no duplicate after restore')
 var old=SUPPLY.new();old.configure();var old_save=old.export_state();old_save.erase('editor_location_resources');var old_restored=SUPPLY.new();check(old_restored.restore_state(old_save).get('ok',false),'old save')
 var conflict=extra.duplicate(true);conflict[id].quantity=6
 check(not s.register_editor_resource_sites(location,conflict).get('ok',true),'conflict rejected')
 check(stock.get_site_snapshot(id).get('remaining')==0,'conflict atomic')
 var invalid=extra.duplicate(true);invalid[id].visual_type_id='e2_benit_blau_01'
 check(not s.register_editor_resource_sites(location,invalid).get('ok',true),'mismatched color is rejected')
 check(stock.get_site_snapshot(id).get('remaining')==0,'invalid variant leaves stock intact')
 var newplace='editor_custom';check(s.register_editor_resource_sites(newplace,extra).get('ok',false),'new place')
 var ss=SUPPLY.new();check(ss.restore_state(s.export_state()).get('ok',false),'new place save restore')
 print('BENIT_CAMPAIGN ', 'PASS' if failed==0 else 'FAIL',' failed=',failed);quit(1 if failed else 0)
