extends RefCounted
## Test-only validation of contiguous frames and actual correlated damage.
static func has_hit(hits:Array,fire:Dictionary,min_frame:int=-1,max_frame:int=9223372036854775807)->bool:
 for hit in hits:
  if not hit is Dictionary or int(hit.get("process_frame",-1))<min_frame or int(hit.get("process_frame",-1))>max_frame: continue
  var context:Dictionary=hit.get("context",{})
  var event_id:=String(context.get("fire_event_id",""))
  if event_id.is_empty() or not fire.has(event_id): continue
  var event:Dictionary=fire[event_id]
  if bool(event.get("combat_hit",false)) and String(event.get("target_unit_id",""))==String(hit.get("id","")) and float(hit.get("amount",0.0))>0.0:return true
 return false
static func samples_complete(samples:Array,min_frame:int,max_frame:int)->bool:
 if max_frame-min_frame!=119:return false
 var expected:=min_frame
 for sample in samples:
  if not sample is Dictionary:return false
  var frame:=int(sample.get("frame",-1))
  if frame<min_frame:continue
  if frame>max_frame:break
  if frame!=expected:return false
  expected+=1
 return expected==max_frame+1
