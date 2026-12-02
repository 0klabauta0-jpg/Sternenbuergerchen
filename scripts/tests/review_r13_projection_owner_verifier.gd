extends SceneTree
const LOG=preload("res://scripts/tactical/tactical_event_log.gd")
const MODEL=preload("res://scripts/tactical/tactical_event_projection.gd")
const PANEL=preload("res://scripts/ui/tactical_event_log_panel.gd")
var passed:=0
var failed:=0
func _init(): call_deferred("run")
func check(ok:bool,label:String):
	if ok: passed+=1
	else: failed+=1
	print("PASS " if ok else "FAIL ",label)
func run():
	var owner=LOG.new(); var events=[]
	for i in 30: events.append({"event_id":"e%02d"%i,"event_type":"contact_report" if i<20 else "needs_orders","created_msec":1000+i*1000,"fireteam_id":"blue" if i%4 else "red","unit_id":"u","short_text":"T%02d"%i})
	owner.ingest_events(events)
	var index: Array=owner.get_projection_index(); var by_id={}
	for row:Dictionary in index: by_id[row.event_id]=row
	var reference: Dictionary=owner.build_projection_groups(index,5000)
	var model=MODEL.new(); model.configure(owner,owner.get_revision(),by_id)
	var same:bool=model.row_count()==reference.entries.size(); var ids=[]
	for i in model.row_count():
		ids.append(i)
		if model.value(i,"event_id")!=reference.entries[i].event_id or int(model.value(i,"repeat_count"))!=int(reference.entries[i].get("repeat_count",0)): same=false
	check(same,"gekapselte Kontaktketten entsprechen Referenzindex")
	check(model.materialize(ids)==owner.get_projection_window(reference.entries,0,reference.entries.size(),owner.get_revision()),"volle Debugmaterialisierung entspricht Referenz")
	var burst_owner=LOG.new(); var burst=[]
	for i in 60:
		burst.append({"event_id":"burst%02d"%i,"event_type":"contact_report","created_msec":1000 if i<40 else 1000+(i-39)*4900,"fireteam_id":"blue" if i%2 else "red","unit_id":"u","short_text":"Kontakt"})
	burst_owner.ingest_events(burst)
	var burst_index: Array=burst_owner.get_projection_index(); var burst_ids={}
	for row:Dictionary in burst_index: burst_ids[row.event_id]=true
	var burst_reference: Dictionary=burst_owner.build_projection_groups(burst_index,5000)
	var burst_model=MODEL.new(); burst_model.configure(burst_owner,burst_owner.get_revision(),burst_ids)
	var burst_indices=[]
	for i in burst_model.row_count(): burst_indices.append(i)
	check(burst_model.materialize(burst_indices)==burst_owner.get_projection_window(burst_reference.entries,0,burst_reference.entries.size(),burst_owner.get_revision()),"Zeitgleichstaende und Kontaktketten ueber Gruppenraender entsprechen der Referenz")
	var panel=PANEL.new()
	root.add_child(panel)
	var labels={"blue":"Blau", "red":"Rot"}
	panel.set_fireteam_display_labels(labels)
	var full: Array=model.materialize(ids)
	var texts_match := true
	for i in model.row_count():
		if model.formatted_text(i,labels) != panel.call("_format_event_text",full[i]): texts_match=false
	check(texts_match,"gekapselte Formatierung entspricht bisherigem Panel fuer alle Gruppen")
	panel.queue_free()
	var subset: Array=model.materialize([0,2]); subset[0].short_text="fremd"
	check(model.value(0,"short_text")!="fremd" and model.value(0,"channels")==null,"Fensterausgabe und Skalarzugriff schuetzen den Besitzer")
	var text: String=model.formatted_text(0,{})
	var builds: int=model.get("_format_build_count")
	check(model.formatted_text(0,{})==text and int(model.get("_format_build_count"))==builds,"unveraenderter Zeilentext wird nicht neu erzeugt")
	var prior_id: String=model.value(0,"event_id")
	owner.ingest_events([{"event_id":"additional","event_type":"needs_orders","created_msec":100000,"short_text":"Neu"}])
	by_id["additional"]=true
	model.configure(owner,owner.get_revision(),by_id)
	var found_index := -1
	for i in model.row_count():
		if model.value(i,"event_id")==prior_id: found_index=i
	check(found_index>=0 and model.formatted_text(found_index,{})==text and int(model.get("_format_build_count"))==builds,"neue Revision uebernimmt unveraenderten formatierten Text")
	var original_id: String=model.value(0,"event_id")
	var synthetic={"event_id":original_id,"short_text":"synthetisch","created_msec":90000,"fireteam_id":"blue"}
	model.add_synthetic(synthetic)
	var both: Array=model.materialize([0,model.row_count()-1])
	check(both.size()==2 and both[0].short_text!="synthetisch" and both[1].short_text=="synthetisch","synthetische ID-Kollision veraendert vorhandenes Ereignis nicht")
	owner.reset(); check(model.materialize([0]).is_empty(),"Ownerrevision invalidiert altes Fenster")
	print("REVIEW_R13_PROJECTION_OWNER passed=%d failed=%d"%[passed,failed]); quit(1 if failed else 0)
