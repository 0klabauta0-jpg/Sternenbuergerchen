extends SceneTree
## Pure, synthetic value-contract cases; not a save, live owner or gameplay proof.
var passed:=0
var failed:=0
func check(ok:bool,label:String)->void:
 if ok:passed+=1
 else:failed+=1
 print("PASS " if ok else "FAIL ",label)
func _initialize()->void:
 var path:="res://scripts/mission/campaign_ground_crew_manifest.gd"
 if not ResourceLoader.exists(path):
  check(false,"versioned detached manifest contract exists")
  print("CREW_MANIFEST %d/%d"%[passed,failed]);quit(1);return
 var contract:GDScript=load(path)
 var identity:Dictionary={"craft_id":"craft-a","location_id":"site-a","scenario_id":"scenario-a","job_id":"job-a","departure_token":"departure-a"}
 var roster:=PackedStringArray(["pilot-a","unit-a","unit-b"])
 var valid:Dictionary={"schema":"campaign_ground_crew_manifest.v1","identity":identity.duplicate(true),"unit_ids":["unit-a","unit-b"]}
 var result:Dictionary=contract.validate(valid,identity,roster,"pilot-a")
 check(result.get("ok",false),"canonical matching manifest validates")
 if result.get("ok",false):
  var detached:Dictionary=result.get("manifest",{})
  detached.identity.craft_id="changed"
  detached.unit_ids.append("changed")
  check(valid.identity.craft_id=="craft-a" and valid.unit_ids.size()==2,"returned values are detached from inputs")
 var cases:Array=[]
 var bad:=valid.duplicate(true);bad.schema="campaign_ground_crew_manifest.v2";cases.append(bad)
 bad=valid.duplicate(true);bad.identity.craft_id="craft-b";cases.append(bad)
 bad=valid.duplicate(true);bad.identity.departure_token="other";cases.append(bad)
 bad=valid.duplicate(true);bad.identity.extra=true;cases.append(bad)
 bad=valid.duplicate(true);bad.unit_ids=["unit-a","unit-a"];cases.append(bad)
 bad=valid.duplicate(true);bad.unit_ids=["unit-b","unit-a"];cases.append(bad)
 bad=valid.duplicate(true);bad.unit_ids=["pilot-a"];cases.append(bad)
 bad=valid.duplicate(true);bad.unit_ids=["foreign"];cases.append(bad)
 bad=valid.duplicate(true);bad.unit_ids=[" unit-a"];cases.append(bad)
 bad=valid.duplicate(true);bad.unit_ids=["unit-a",17];cases.append(bad)
 bad=valid.duplicate(true);bad["unknown"]=true;cases.append(bad)
 var rejected:=0
 for candidate in cases:
  if not contract.validate(candidate,identity,roster,"pilot-a").get("ok",false):rejected+=1
 check(rejected==cases.size(),"reject wrong version/identity, duplicates/order, pilot, foreign IDs, types and unknown fields")
 var roundtrip:Variant=JSON.parse_string(JSON.stringify(valid))
 check(roundtrip is Dictionary and contract.validate(roundtrip,identity,roster,"pilot-a").get("ok",false),"JSON roundtrip preserves the exact value contract")
 var empty_ids:=valid.duplicate(true);empty_ids.unit_ids=[]
 check(not contract.validate(empty_ids,identity,roster,"pilot-a").get("ok",false),"empty manifest is rejected rather than inferred")
 var duplicate_roster:=PackedStringArray(["pilot-a","unit-a","unit-a","unit-b"])
 check(not contract.validate(valid,identity,duplicate_roster,"pilot-a").get("ok",false),"ambiguous expected roster is rejected")
 var empty_token:=valid.duplicate(true);empty_token.identity.departure_token=""
 var empty_expected:=identity.duplicate(true);empty_expected.departure_token=""
 check(not contract.validate(empty_token,empty_expected,roster,"pilot-a").get("ok",false),"missing departure identity is rejected even when both sides agree")
 var jobless:=valid.duplicate(true);jobless.identity.job_id=""
 var jobless_expected:=identity.duplicate(true);jobless_expected.job_id=""
 check(not contract.validate(jobless,jobless_expected,roster,"pilot-a").get("ok",false),"V1 explicitly rejects jobless locations even when both sides agree")
 var foreign_roster:=PackedStringArray(["pilot-a","unit-a"])
 check(not contract.validate(valid,identity,foreign_roster,"pilot-a").get("ok",false),"reject manifest whose member is missing from expected roster")
 check(not contract.validate(valid,identity,roster,"unit-a").get("ok",false),"reject mismatch against actual expected pilot")
 print("CREW_MANIFEST %d/%d"%[passed,failed]);quit(1 if failed else 0)
