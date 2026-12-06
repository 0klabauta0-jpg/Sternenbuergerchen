extends SceneTree
## Exact historical layout selection; no fake save is represented as a real continue.
const GUARD=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const MAP=preload("res://scripts/terrain/terrain_map_data.gd")
const REGISTRY=preload("res://scripts/terrain/terrain_registry.gd")
const OUTPOST=preload("res://scripts/terrain/outpost_structure_blocking.gd")
const PREVIOUS=preload("res://scripts/mission/field_scale_checkpoint_map.gd")
const PATH="res://maps/windbruch_outpost.json"
const OLD="5a463ae9958a98a2c0130ba42240a85ee0194dcae976818b689de4001af40ac4"
const MID="f8308d3b5f14785e7209a8502167de90c7f3e13a466d897cebe4a2e6228fdfb7"
const PASSAGE="d52e22cf0b995c3d2484269b54c41a82302ef08a7b10d9a287f6b8eb9a0aa767"
const SITE="8598d9f67da3ca9b8030fded3121dc4554d354c3f6ec6f06ec65805db0a825d2"
const PADS="1d31e06d324c9e8549c11bb0402554bc57847ca960c3a6b7e04a198b05335351"
## Bunker P1 (06.12.2026): Stand vor dem Klippenbunker (windbruch_outpost_before_bunker.json)
const BUNKER="f489c39709e0c798631859f7b62c58dd6dfb7ba82deca8161e5f7edb504152f2"
const NEW="460ade3bc594d31398a32916a9c8da72c62b04a8379fd5fa6247e47b29d02d6d"
var passed:=0
var failed:=0
func check(ok:bool,label:String)->void:
 if ok:passed+=1
 else:failed+=1
 print("PASS: " if ok else "FAIL: ",label)
func _initialize()->void:call_deferred("run")
func fingerprint(map)->String:
 var terrain=REGISTRY.new()
 var size:Dictionary=map.get_tile_size()
 terrain.configure_iso_grid(map.get_grid_origin(),size.half_width,size.half_height,map.get_grid_topology())
 for tile in map.get_tiles():terrain.register_tile(tile)
 OUTPOST.apply_to_registry(map,terrain)
 var value:String=terrain.get_checkpoint_map_fingerprint()
 terrain.free()
 return value
func run()->void:
 if not GUARD.verdict_from_environment().ok:print("ISOLATION REFUSED");quit(2);return
 var live:String=fingerprint(MAP.load_from_file(PATH))
 print("INFO: live fingerprint ",live)
 check(live==NEW,"new exact live registry fingerprint")
 for hash in [OLD,MID,PASSAGE,SITE,PADS,BUNKER]:
  var reference:Dictionary=PREVIOUS.reference_for_checkpoint(PATH,"windbruch_outpost",hash)
  check(not reference.is_empty() and reference.fingerprint==hash,"historical fingerprint selects exact reference "+hash.left(8))
  var previous=PREVIOUS.load_previous(PATH,reference) if not reference.is_empty() else null
  check(previous!=null and fingerprint(previous)==hash,"historical map reconstructs exact registry "+hash.left(8))
 check(PREVIOUS.reference_for(PATH).fingerprint==OLD,"existing default API still selects original field-scale reference")
 var malformed:Dictionary=PREVIOUS.reference_for_checkpoint(PATH,"windbruch_outpost",MID).duplicate(true)
 malformed.fields=["wrong"]
 check(PREVIOUS.load_previous(PATH,malformed)==null,"malformed historical reference is refused")
 var tampered:Dictionary=PREVIOUS.reference_for_checkpoint(PATH,"windbruch_outpost",MID).duplicate(true)
 tampered.tiles[0][2]=not tampered.tiles[0][2]
 var changed=PREVIOUS.load_previous(PATH,tampered)
 check(changed!=null and fingerprint(changed)!=MID,"tampered terrain cannot reproduce checkpoint fingerprint")
 for pair in [["wrong_map",OLD],["windbruch_outpost","0".repeat(64)],["windbruch_outpost",NEW],[123,OLD],["windbruch_outpost",null]]:
  check(PREVIOUS.reference_for_checkpoint(PATH,pair[0],pair[1]).is_empty(),"unknown or wrong-typed identity selects no historical map: "+str(pair))
 check(PREVIOUS.reference_for_checkpoint("res://maps/trade_outpost.json","windbruch_outpost",MID).is_empty(),"other map cannot select Windbruch reference")
 print("WINDBRUCH_CHECKPOINT_MAP passed=",passed," failed=",failed)
 quit(0 if failed==0 else 1)
