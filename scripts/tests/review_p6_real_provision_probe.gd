extends "res://scripts/tests/campaign_post_benit_continue_verifier.gd"
## Diagnostic: genuine saved campaign; do not inject equipment or positions.
func _remaining_missions() -> void:
 print("P6_PROVISION starting_inventory=",_supply().get("inventory",{}))
 print("P6_PROVISION fabricating_mining_tool=",_screen.call("request_operation","campaign_fabricate",{"blueprint_id":"mining_tool"}))
 print("P6_PROVISION inventory_after=",_supply().get("inventory",{}))
func _finish() -> void:
 print("P6_PROVISION source_unchanged=",FileAccess.get_sha256(SOURCE_PATH)==SOURCE_SHA," failed=",_failed," start_error=",root.get_meta("campaign_start_error", ""))
 if is_instance_valid(_flow): _flow.queue_free()
 await process_frame
 quit(1 if _failed else 0)
