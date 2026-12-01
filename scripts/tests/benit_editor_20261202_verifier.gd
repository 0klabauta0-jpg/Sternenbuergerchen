extends SceneTree
const E2=preload('res://scripts/editor/editor_bestuecken.gd')
const CATALOG=preload('res://scripts/terrain/terrain_tile_catalog.gd')
const PROPS=preload('res://scripts/editor/editor_object_properties.gd')
const MAP=preload('res://scripts/terrain/terrain_map_data.gd')
const RULES=preload('res://scripts/terrain/e2_object_rules.gd')
const SCENARIO=preload('res://scripts/mission/mission_scenario_data.gd')
func _init():call_deferred('run')
func run():
 var map=MAP.load_from_file('res://maps/editor_e2_gm01_testkopie.json')
 var scenario=SCENARIO.load_from_file('res://data/mission_scenarios/editor_e2_testszenario.json')
 var failed=0;var n=0;var catalog=CATALOG.load_from_file()
 for color in ['gruen','rot','blau']:
  for i in range(1,5):
   var id='e2_benit_%s_%02d'%[color,i];var entry=catalog.get_type(id)
   if entry.is_empty() or not ResourceLoader.exists(String(entry.get('texture_path',''))):print('FAIL palette preview ',id);failed+=1
   if PROPS.get_schema(id).size()!=1:print('FAIL fixed schema ',id);failed+=1
   var tile=map.get_tiles()[n];var grid=tile.grid_position
   if not RULES.is_editor_only(id):print('FAIL vor Entdeckung sichtbar ',id);failed+=1
   if not E2.is_e2_type(id):print('FAIL fehlender Typ ',id);failed+=1;n+=1;continue
   if not E2.place_object(map,scenario,id,grid):print('FAIL Platzieren ',id);failed+=1
   var v=E2.get_values(map,scenario,tile);var expected={'gruen':'a_benit','rot':'b_benit','blau':'c_benit'}[color]
   var site=scenario.get_resource_sites().get('e2_vorkommen_%d_%d'%[grid.x,grid.y],{})
   if site.get('visual_type_id')!=id:print('FAIL visuelle Zuordnung ',id);failed+=1
   if v.get('art')!=expected: print('FAIL Ressourcenart ',id,' ',v);failed+=1
   if E2.set_value(map,scenario,tile,'art','salvage'):print('FAIL Art veränderbar ',id);failed+=1
   tile.object_rotation_degrees=45.0;tile.object_scale=1.3
   if not E2.set_value(map,scenario,tile,'menge',15):print('FAIL Menge ',id);failed+=1
   n+=1
 var map_path='user://benit_editor_map.json';var scenario_path='user://benit_editor_scenario.json'
 if not bool(E2.sync(map,scenario).get('ok',false)):print('FAIL sync');failed+=1
 if map.save_to_file(map_path)!=OK or scenario.save_to_file(scenario_path)!=OK:print('FAIL save');failed+=1
 var map2=MAP.load_from_file(map_path);var scenario2=SCENARIO.load_from_file(scenario_path);var sites=scenario2.get_resource_sites()
 if sites.size()!=12:print('FAIL loaded sites ',sites.size());failed+=1
 for i in range(12):
  var tile=map2.get_tiles()[i];var vals=E2.get_values(map2,scenario2,tile)
  if int(vals.get('menge',0))!=15:print('FAIL loaded amount ',tile.object_type_id);failed+=1
  var k=E2.site_id_for(E2.tile_suffix(tile));var site=sites.get(k,{})
  if site.get('visual_type_id')!=tile.object_type_id or site.get('item_id')!=vals.get('art'):print('FAIL loaded visual and resource ',tile.object_type_id);failed+=1
  if abs(float(site.get('visual_rotation_degrees',0))-45)>0.01 or abs(float(site.get('visual_scale',0))-1.3)>0.01:print('FAIL loaded transform ',tile.object_type_id);failed+=1
 print('BENIT_EDITOR ', 'PASS' if failed==0 else 'FAIL',' checked=',n,' failed=',failed);quit(1 if failed else 0)
