extends SceneTree
const STORE=preload("res://scripts/meta/campaign_checkpoint_store.gd")
const FIXTURE="res://scripts/tests/fixtures/main_639a49d65_checkpoint.json"
const BASE="user://campaigns/review_pending_schema/"
func _init()->void:call_deferred("run")
func run()->void:
 var home:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(FIXTURE))
 var saved:Dictionary=STORE.save_checkpoint(home,BASE+"home.json")
 var old:Dictionary=STORE.save_pending_total_loss({"loss_id":"old","penalty":{}},BASE+"old.json",BASE+"home.json")
 var legacy:Dictionary=STORE.load_pending_total_loss(BASE+"old.json",BASE+"home.json")
 var foreign:Dictionary=STORE.save_pending_total_loss({"schema":"campaign_pending_loss.v999","loss_id":"foreign","penalty":{}},BASE+"unknown.json",BASE+"home.json")
 var manual:=FileAccess.open(BASE+"manual.json",FileAccess.WRITE)
 manual.store_string(JSON.stringify({"schema":"campaign_pending_loss.v999","loss_id":"foreign","penalty":{},"checkpoint_sha256":FileAccess.get_sha256(BASE+"home.json")}));manual.close()
 var unknown:Dictionary=STORE.load_pending_total_loss(BASE+"manual.json",BASE+"home.json")
 var explicit:Dictionary=STORE.save_pending_total_loss({"schema":"campaign_pending_loss.v1","loss_id":"explicit","penalty":{}},BASE+"explicit.json",BASE+"home.json")
 var explicit_loaded:Dictionary=STORE.load_pending_total_loss(BASE+"explicit.json",BASE+"home.json")
 var raw:Dictionary=STORE._save_pending_total_loss_locked({"schema":"campaign_pending_loss.v2","loss_id":"unsafe","penalty":{}},BASE+"raw.json",BASE+"home.json","")
 var malformed:Dictionary=STORE.save_pending_total_loss({"schema":2,"loss_id":"invalid","penalty":{}},BASE+"invalid.json",BASE+"home.json")
 var ok:bool=saved.get("ok",false) and old.get("ok",false) and legacy.get("ok",false) and legacy.get("matches_checkpoint",false) and explicit.get("ok",false) and explicit_loaded.get("ok",false) and not raw.get("ok",false) and not malformed.get("ok",false) and not foreign.get("ok",false) and not unknown.get("ok",false)
 print("PENDING_SCHEMA ","PASS" if ok else "FAIL", " old=",legacy.get("ok",false)," foreign_write=",foreign.get("ok",false)," foreign_read=",unknown.get("ok",false))
 quit(0 if ok else 1)
