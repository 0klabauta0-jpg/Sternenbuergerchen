"""Polisar R09: compiles layout.json into map tiles, compiled facts and offline checks.

Adapted from art/polisa_r08_20261111/build_candidate.py (same tile rule, same
marker and reachability checks). Writes the candidate map to output/ and
layout_compiled.json next to this file; tools/build_polisa_station.py turns the
candidate into maps/polisa_station.json.
"""
import json, math, hashlib, os
from pathlib import Path
from collections import deque
ROOT=Path(__file__).resolve().parents[2]
ART=Path(__file__).resolve().parent
OUT=ROOT/'output/native_glut_maps/polisar_r09_20261114'
FIELD=os.environ.get('SB_POLISA_FIELD_SCALE')=='1'
ADMINISTRATION=FIELD and os.environ.get('SB_POLISA_ADMINISTRATION')=='1'
CLINIC = ADMINISTRATION and os.environ.get("SB_POLISA_CLINIC") == "1"
SHOPS = CLINIC and os.environ.get("SB_POLISA_SHOPS") == "1"
SHOPS_EXTRA = SHOPS and os.environ.get("SB_POLISA_SHOPS_EXTRA") == "1"
TRIPO_CLINIC = os.environ.get("SB_POLISA_TRIPO_CLINIC_FITOUT") == "1"
TRIPO_NETWORK = TRIPO_CLINIC or os.environ.get("SB_POLISA_TRIPO_NETWORK") == "1"
TRIPO_PRODUCTION = TRIPO_NETWORK or bool(os.environ.get("SB_POLISA_TRIPO_PRODUCTION_FACTS"))
ADOPT_FIELD = os.environ.get("SB_POLISA_ADOPT_FIELD") == "1"
# Weltraum P4: the wreck station reuses this tile rule with its own layout and checks
# (art/wrackstation_20261206/finish_wrack_map.py). Every Polisa branch stays as it was.
WRACK = os.environ.get("SB_WRACKSTATION") == "1"
if WRACK and any((FIELD, TRIPO_PRODUCTION, ADOPT_FIELD)):
 raise ValueError("SB_WRACKSTATION cannot be combined with Polisa build flags")
PRODUCTION_VARIANT = "tripo_clinic" if TRIPO_CLINIC else "tripo_network" if TRIPO_NETWORK else "tripo_production"
if TRIPO_PRODUCTION:
 if not SHOPS_EXTRA:
  raise ValueError("The Tripo production candidate requires the five-shop layout")
 OUT = OUT / PRODUCTION_VARIANT
if WRACK:
 OUT = ROOT/'output/native_glut_maps/wrackstation_20261206'
OUT.mkdir(parents=True,exist_ok=True)
SOURCE=ROOT/'art/wrackstation_20261206/layout_wrack.json' if WRACK else ART/(f'layout_{PRODUCTION_VARIANT}.json' if TRIPO_PRODUCTION else 'layout_shops_extra.json' if SHOPS_EXTRA else 'layout_shops.json' if SHOPS else 'layout_clinic.json' if CLINIC else 'layout_administration.json' if ADMINISTRATION else 'layout_field.json' if FIELD else 'layout.json')
L=json.loads(SOURCE.read_text(encoding='utf-8'))
PRODUCTION_VISUAL = f"res://scenes/terrain/polisa_station_{PRODUCTION_VARIANT}_visual.tscn"
if TRIPO_PRODUCTION and ADOPT_FIELD:
 from assemble_tripo_production import ASSETS, SCENES, resources_for
 production_assets = [*(ROOT / resource.removeprefix("res://") for resource in resources_for(PRODUCTION_VARIANT).values()),
                      ROOT / PRODUCTION_VISUAL.removeprefix("res://"), SCENES / f"polisa_station_{PRODUCTION_VARIANT}_assembly.tscn"]
 lobby_model = ROOT / ASSETS.removeprefix("res://") / "polisar_lobby_tripo_large.glb"
 if not all(path.is_file() for path in [*production_assets, lobby_model]):
  raise FileNotFoundError("The assembled production scene and every Tripo module are required for adoption")
 if hashlib.sha256(lobby_model.read_bytes()).hexdigest() != L["production_lobby"]["mesh_sha256"]:
  raise ValueError("The production lobby must match the geometry used to bake collision")
D=[(1,0),(1,-1),(0,-1),(-1,0),(-1,1),(0,1)]
def rect(center,size):
 x,z=center; w,h=size
 return [x-w/2,z-h/2,x+w/2,z+h/2]
def inside(p,r):return r[0]-1e-7<=p[0]<=r[2]+1e-7 and r[1]-1e-7<=p[1]<=r[3]+1e-7
def plane(g):return (g[0]+g[1]/2,g[1]*math.sqrt(3)/2)

def lobby_walkaround(center, walk):
 x,z=center
 space=(x-4,z-4,x+4,z+4)
 lobby={g for g in walk if inside(plane(g),space)}
 if not lobby:return False
 doors=[(x,z+3.7),(x,z-3.6),(x-3.2,z),(x+3.2,z)]
 front,rear,west,east=[nearest(p,lobby) for p in doors]
 if any(math.dist(plane(g),p)>.8 for g,p in zip([front,rear,west,east],doors)):return False
 for mid in (west,east):
  side=-1 if mid==west else 1
  reached={mid};queue=deque([mid])
  while queue:
   q,r=queue.popleft()
   for dq,dr in D:
    n=(q+dq,r+dr)
    if n in lobby and n not in reached and side*(plane(n)[0]-x)>=-.5:
     reached.add(n);queue.append(n)
  if front not in reached or rear not in reached:return False
 return True

def nearest(p,grids):return min(grids,key=lambda g:((plane(g)[0]-p[0])**2+(plane(g)[1]-p[1])**2,g))
# Exact convex SAT between a full hex and every authored rectangular blocker.
corners=[(math.cos(math.radians(30+60*i))/math.sqrt(3),math.sin(math.radians(30+60*i))/math.sqrt(3)) for i in range(6)]
def overlaps(poly,r):
 box=[(r[0],r[1]),(r[2],r[1]),(r[2],r[3]),(r[0],r[3])]
 axes=[(1,0),(0,1)]
 for a,b in zip(poly,poly[1:]+poly[:1]):axes.append((a[1]-b[1],b[0]-a[0]))
 for ax in axes:
  ap=[p[0]*ax[0]+p[1]*ax[1] for p in poly]; bp=[p[0]*ax[0]+p[1]*ax[1] for p in box]
  if max(ap)<=min(bp)+1e-6 or max(bp)<=min(ap)+1e-6:return False
 return True

origin=L['origin_plane']
def world(p):return [p[0]+origin[0],p[1]+origin[1]]
def wr(r):return [r[0]+origin[0],r[1]+origin[1],r[2]+origin[0],r[3]+origin[1]]
decks=L['decks']+[dict(z,kind='technical_zone') for z in L['blocked_zones']]+[{'id':p['id'],'rect':rect(p['center'],p['size']),'kind':'pad'} for p in L['pads']]
world_decks=[wr(d['rect']) for d in decks]
solids=[dict(w,kind='wall') for w in L['walls']]+L['furniture']+L['blocked_zones']
for room_id in ['administration', 'medical']:
 if room_id in L: solids += [{'rect': bounds} for bounds in L[room_id]['blockers']]
solids += [{'rect': rect(entry['center'], entry['size'])} for entry in L.get('fitout', [])]
world_solids=[wr(s['rect']) for s in solids]
module_cells={tuple(cell) for shop in L.get('shop_modules', {}).values() for cell in shop['blocked_cells']}
module_cells.update(tuple(cell) for cell in L.get('lobby_blocked_cells', []))
module_cells.update(tuple(cell) for cell in L.get('network_blocked_cells', []))
tiles=[];walk=set();allgrids=set()
left,top,right,bottom=L['grid_offset_bounds']
# Local row filtering bounds offline authoring work to sparse station geometry.
for r in range(top,bottom+1):
 z=r*math.sqrt(3)/2
 row_decks=[d for d in world_decks if d[1]-.6<=z<=d[3]+.6]
 if not row_decks:continue
 row_solids=[d for d in world_solids if d[1]-.6<=z<=d[3]+.6]
 mincol=max(left,math.floor(min(d[0] for d in row_decks)-1));maxcol=min(right,math.ceil(max(d[2] for d in row_decks)+1))
 for column in range(mincol,maxcol+1):
  g=(column-r//2,r);x,z=plane(g);poly=[(x+cx,z+cz) for cx,cz in corners]
  nearby=[d for d in row_decks if d[0]-.6<=x<=d[2]+.6]
  if not all(any(inside(v,d) for d in nearby) for v in [(x,z)]+poly):continue
  blocked=g in module_cells or any(overlaps(poly,s) for s in row_solids if s[0]-.6<=x<=s[2]+.6)
  tiles.append({'grid_position':{'x':g[0],'y':g[1]},'type_id':'ground_flat','height_level':0,'surface_type':'road','edge_type':'none','walkable':not blocked,'blocks_los':blocked,'object_height':3 if blocked else 0,'cover_value':60 if blocked else 0})
  allgrids.add(g)
  if not blocked:walk.add(g)

start=nearest(world(L['markers'][L.get('reachability_marker','trade_service')]),walk);seen={start};queue=deque([start])
while queue:
 g=queue.popleft()
 for dx,dy in D:
  n=(g[0]+dx,g[1]+dy)
  if n in walk and n not in seen:seen.add(n);queue.append(n)
shop_footprints=[wr(room['rect']) for room in L['rooms'] if room['id'] in L.get('shop_modules', {})]
# Small gaps behind the imported shelves are not occupiable ground if no
# legal hex path reaches them. Keep this rule confined to the authored shops.
shop_pockets={g for g in walk-seen if any(inside(plane(g),footprint) for footprint in shop_footprints)}
if shop_pockets:
 for tile in tiles:
  grid=tile['grid_position']
  if (grid['x'],grid['y']) in shop_pockets:
   tile.update(walkable=False, blocks_los=True, object_height=3, cover_value=60)
 walk-=shop_pockets
if TRIPO_NETWORK:
 # Narrow deck pockets between walls and fittings have no pedestrian
 # entrance. Exclude only the cut-off hexes, leaving sight to actual meshes.
 skin=[wr(bounds) for bounds in L['network_enclosed_deck']]
 enclosed={g for g in walk-seen if any(inside(plane(g),bounds) for bounds in skin)}
 for tile in tiles:
  grid=tile['grid_position']
  if (grid['x'],grid['y']) in enclosed:
   tile['walkable']=False
 walk-=enclosed
if WRACK:
 import runpy
 runpy.run_path(str(ROOT/'art/wrackstation_20261206/finish_wrack_map.py'), run_name='__main__',
  init_globals={'L':L,'SOURCE':SOURCE,'OUT':OUT,'ROOT':ROOT,'tiles':tiles,'walk':walk,'seen':seen,'allgrids':allgrids,
   'plane':plane,'world':world,'wr':wr,'nearest':nearest,'inside':inside,'rect':rect})
 raise SystemExit(0)
# Frozen R03 candidate is provenance, never the concurrently changed production map.
baseline=ROOT/'art/polisa_r08_20261111/baseline_r04/polisa_station_candidate.json'
data=json.loads(baseline.read_text(encoding='utf-8'))
data['grid_size']={'x':L['grid_size'][0],'y':L['grid_size'][1]};data['map_name']='Polisar / R09';data['tiles']=tiles
retained=set(data['markers'])

anchors={}
for mid,p in L['markers'].items():
 g=nearest(world(p),walk);x,z=plane(g)
 marker=data['markers'].get(mid,{'marker_type_id':'spawn_alpha','name':mid,'placement_context':'editor_only','symbol':'circle'})
 marker.update({'x':(x-z)*64,'y':(x+z)*32});data['markers'][mid]=marker
 anchors[mid]={'local_plane':p,'world_plane':[x,z],'grid':g,'world_iso':[marker['x'],marker['y']]}
data['place_presentation']['initial_camera_size']=L['standard_camera']['size']
data['place_presentation']['station_camera_max_size']=360
data['place_presentation']['props']=[{'path':'res://scenes/terrain/polisa_station_visual.tscn','center':origin,'scale':1.0}]
data['place_presentation']['pads']=[] # This field spawns FrontierOutpostPad dressing; owned station pads are already rendered.
data['place_world']['layout_revision']='polisar_r09'
data['place_world']['space_bounds_plane']=L['space_bounds']
data['place_world']['station_origin_plane']=origin
path=OUT/('polisa_station_field_candidate.json' if FIELD else 'polisa_station_candidate.json');path.write_text(json.dumps(data,ensure_ascii=False,separators=(',',':'))+'\n',encoding='utf-8',newline='\n')
derived={k:L[k] for k in ['schema','revision','display_name','origin_plane','space_bounds','map_boundary_local_z','walls','rooms','furniture','pads','engineering','globe','standard_camera','sectors','blocked_zones','technical_modules','rear_decoration','pad_aliases','pad_scale_source','passages','station_camera']}
derived['decks']=decks;derived['layout_sha256']=hashlib.sha256(SOURCE.read_bytes()).hexdigest()
if TRIPO_PRODUCTION: derived['production_lobby']=L['production_lobby']
if TRIPO_NETWORK: derived['network_modules']=L['network_modules']
if TRIPO_CLINIC: derived['fitout']=L['fitout']
if ADMINISTRATION: derived['administration']=L['administration']
if CLINIC: derived['medical']=L['medical']
if SHOPS: derived['shop_modules']={room_id:{k:v for k,v in shop.items() if k not in ('blocked_cells', 'atlas')} for room_id,shop in L['shop_modules'].items()}
(ART/(f'layout_{PRODUCTION_VARIANT}_compiled.json' if TRIPO_PRODUCTION else 'layout_shops_extra_compiled.json' if SHOPS_EXTRA else 'layout_shops_compiled.json' if SHOPS else 'layout_clinic_compiled.json' if CLINIC else 'layout_administration_compiled.json' if ADMINISTRATION else 'layout_field_compiled.json' if FIELD else 'layout_compiled.json')).write_text(json.dumps(derived,indent=2,ensure_ascii=False)+'\n',encoding='utf-8',newline='\n')
room_anchors={}
for room in L['rooms']:
 g=nearest(world(room['service_anchor']),walk)
 room_anchors[room['id']]={'grid':g,'world_plane':plane(g),'reachable':g in seen and inside(plane(g),wr(room['rect']))}
checks={'single_walkable_component':walk==seen,'retained_marker_ids':retained.issubset(data['markers']),'seven_front_pads':len(L['pads'])==7 and all(p['center'][1]-p['size'][1]/2>=L['sectors'][0]['concourse'][3]-1e-6 for p in L['pads']),'one_sector_seven_pads':len(L['sectors'])==1 and all(len([p for p in L['pads'] if p['sector']==sec['id']])==7 for sec in L['sectors']),'rooms_reachable':all(r['reachable'] for r in room_anchors.values()),'markers_reachable':all(tuple(a['grid']) in seen for a in anchors.values()),'rings_diameter_covers_large_pad':L['engineering']['ring_radius']*2>=max(p['size'][1] for p in L['pads']),'ring_planes_perpendicular_to_x':L['engineering']['ring_yaw_degrees']==0,'pads_not_larger_than_r08':all(p['size'][i]<=L['pad_scale_source']['r08_sizes'][p['class']][i] for p in L['pads'] for i in range(2)),'medium_and_large_pads_more_compact':all(p['size'][0]*p['size'][1]<=.6*L['pad_scale_source']['r08_sizes'][p['class']][0]*L['pad_scale_source']['r08_sizes'][p['class']][1] for p in L['pads'] if p['class']!='S'),'pad_classes_ordered':max(p['size'][0]*p['size'][1] for p in L['pads'] if p['class']=='S')<min(p['size'][0]*p['size'][1] for p in L['pads'] if p['class']=='M')<=min(p['size'][0]*p['size'][1] for p in L['pads'] if p['class']=='L')}
envelopes=[]
for pad in L['pads']:
 er=rect(world(pad['center']),pad['reserve_envelope']);entries=[g for g in allgrids if inside(plane(g),er)]
 envelopes.append({'id':pad['id'],'deck':pad['size'],'reserve_envelope':pad['reserve_envelope'],'clear_cells':len(entries),'clear':bool(entries) and all(g in walk for g in entries),'margin_per_side':[L['pad_scale_source']['reserve_margin']]*2})
if FIELD:
 checks.pop('pads_not_larger_than_r08')
 checks.pop('medium_and_large_pads_more_compact')
 checks['cutlass_decks_fit_field_body'] = all(p['size'][0] >= 12.07834*.88+.6 and p['size'][1] >= 16*.88+.65 for p in L['pads'] if p['class'] in ('M','L'))
 checks['field_portal_clearance'] = all(p['clear_height'] >= 2.10*1.1632 for p in L['passages'])
checks['rings_clear_all_pad_rectangles']=all(abs(rx-p['center'][0])>p['size'][0]/2+L['engineering']['ring_width']/2 for rx in L['engineering']['ring_x'] for p in L['pads'])
checks['technical_zones_blocked']=all(not any(inside(plane(g),wr(zone['rect'])) for g in walk) for zone in L['blocked_zones'])
checks['outer_port_approaches_clear']=all(not any(inside(plane(g),wr(port['approach_rect'])) for g in allgrids) for port in L['engineering']['outer_ports'])
homebase_path=ROOT/L['pad_scale_source']['path']
homebase=json.loads(homebase_path.read_text(encoding='utf-8'))
checks['small_pad_exact_homebase_size']=all(p['size']==homebase['homebase_exploration']['landing_pads'][0]['size'] for p in L['pads'] if p['class']=='S')
checks['homebase_source_hash_matches']=hashlib.sha256(homebase_path.read_bytes()).hexdigest()==L['pad_scale_source']['sha256']
E=L['engineering']
checks['one_common_straight_ring_axis']=E['ring_yaw_degrees']==0 and E['ring_center_y']==E['axle_y'] and E['ring_z']==E['axle_z'] and all(p['center'][1]==E['axle_z'] and p['arm_from'][1]==E['axle_z'] for p in E['outer_ports'])
checks['rings_and_axle_larger_than_r08']=E['ring_radius']>E['r08_ring_radius'] and E['axle_x'][1]>E['r08_axle_x'][1] and all(abs(p['center'][0])>abs(p['r08_center_x']) for p in E['outer_ports'])
checks['four_tanks_two_plus_two_right']=len(E['fuel_tanks'])==4 and all(t['center'][0]>E['ring_x'][1] for t in E['fuel_tanks']) and sorted(t['center'][1]<E['axle_z'] for t in E['fuel_tanks'])==[False,False,True,True]
checks['solar_wings_both_sides_left']=len(E['solar_wings'])==2 and all(w['center'][0]<E['ring_x'][0] for w in E['solar_wings']) and sorted(w['center'][1]<E['axle_z'] for w in E['solar_wings'])==[False,True]
checks['attachments_clear_of_docks_and_rings']=all(E['ring_x'][1]+E['ring_width']<t['center'][0]-t['length']/2 and t['center'][0]+t['length']/2<E['outer_ports'][1]['center'][0]-4 for t in E['fuel_tanks']) and all(E['outer_ports'][0]['center'][0]+4<w['center'][0]-w['size'][0]/2 and w['center'][0]+w['size'][0]/2<E['ring_x'][0]-E['ring_width'] for w in E['solar_wings'])
checks['front_rooms_inside_map_boundary']=all(d['rect'][1]>=L['map_boundary_local_z'] for d in L['decks']+L['blocked_zones']) and all(d['rect'][3]<=L['map_boundary_local_z'] for d in L['rear_decoration'])
r08_interior=28*20+5*144;interior=sum((d['rect'][2]-d['rect'][0])*(d['rect'][3]-d['rect'][1]) for d in L['decks'] if d['kind'] in ('hub','room'))
checks['interior_larger_than_r08']=interior>=1.4*r08_interior
checks['no_duplicate_pad_dressing']=data['place_presentation']['pads']==[]
checks['pad_envelopes_clear']=all(e['clear'] for e in envelopes)
if TRIPO_NETWORK:
 checks['all_seven_pads_connected']=len(L['pads'])==7 and all(nearest(world(p['center']),walk) in seen for p in L['pads'])
# The smaller lobby has seats in the old, open plaza's circular sample band.
if L.get('lobby_blocked_cells'):
 checks['globe_walkaround']=all(lobby_walkaround(world(center),walk) for center in L['globe']['centers'])
else:
 checks['globe_walkaround']=all(all(nearest(p,walk) in seen and math.dist(plane(nearest(p,walk)),p)<.8 for p in [(world(gc)[0]+4.8*math.cos(i*math.tau/24),world(gc)[1]+4.8*math.sin(i*math.tau/24)) for i in range(24)]) for gc in L['globe']['centers'])
passage_checks=[]
for passage in L['passages']:
 pc=world(passage['center'])
 half_x,half_z=(1.7,passage['width']/2) if passage.get('cross_along_x',False) else (passage['width']/2,1.7)
 step_x,step_z=(1.2,0.0) if passage.get('cross_along_x',False) else (0.0,1.2)
 reach_rect=[pc[0]-half_x,pc[1]-half_z,pc[0]+half_x,pc[1]+half_z]
 local={g for g in walk if inside(plane(g),reach_rect)}
 if not local:
  passage_checks.append({'id':passage['id'],'width':passage['width'],'status':passage['status'],'crossing_reachable':False,'local_walkable_cells':0})
  continue
 start_side=nearest((pc[0]-step_x,pc[1]-step_z),local);end_side=nearest((pc[0]+step_x,pc[1]+step_z),local)
 reached={start_side};pending=deque([start_side])
 while pending:
  g=pending.popleft()
  for dx,dy in D:
   n=(g[0]+dx,g[1]+dy)
   if n in local and n not in reached:reached.add(n);pending.append(n)
 passage_checks.append({'id':passage['id'],'width':passage['width'],'status':passage['status'],'crossing_reachable':start_side != end_side and end_side in reached,'local_walkable_cells':len(local)})
checks['open_passages_crossable']=all(p['crossing_reachable'] for p in passage_checks)
checks['passages_are_geometry_only']=all(p['status']=='open_geometry' for p in passage_checks)
report={'checks':checks,'open_passages':passage_checks,'tile_count':len(tiles),'walkable':len(walk),'reachable':len(seen),'blocked':len(allgrids-walk),'unreachable_sample':list(sorted(walk-seen))[:10],'pad_envelopes':envelopes,'marker_anchors':anchors,'room_service_anchors':room_anchors,'rooms':len(L['rooms']),'walls':len(L['walls']),'furniture':len(L['furniture']),'layout_sha256':derived['layout_sha256'],'map_sha256':hashlib.sha256(path.read_bytes()).hexdigest(),'space_bounds_plane':L['space_bounds'],'station_deck_z_bounds':[min(plane(g)[1] for g in allgrids),max(plane(g)[1] for g in allgrids)],'scope':'offline authoring graph; not live navigation, travel, shop or landing acceptance'}
(OUT/'offline_checks.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf-8',newline='\n')
print(json.dumps({k:report[k] for k in ['checks','tile_count','walkable','reachable','blocked','unreachable_sample','station_deck_z_bounds']},indent=2))
assert all(checks.values()),'Authoring checks failed'

# Adopt only the geometry and anchor positions owned by the station layout.
# Other production metadata (services, camera, map identity) stays on the map.
if FIELD and (SHOPS_EXTRA or ADOPT_FIELD):
 source = ROOT / "maps/polisa_station.json"
 live = json.loads(source.read_text(encoding="utf-8-sig"))
 assert live["grid_origin"] == data["grid_origin"]
 assert live["grid_size"] == data["grid_size"]
 assert data["markers"].keys() - {"administration_terminal", "medical_treatment"} <= live["markers"].keys()
 live["tiles"] = tiles
 if TRIPO_PRODUCTION and any((live["markers"][k]["x"], live["markers"][k]["y"]) != (m["x"], m["y"])
                             for k, m in data["markers"].items() if not (TRIPO_CLINIC and k == "medical_treatment")):
  raise ValueError("The Tripo production revision must retain the existing station anchors")
 for key, marker in data["markers"].items():
  live["markers"].setdefault(key, marker.copy()).update(x=marker["x"], y=marker["y"])
 live["place_presentation"]["props"][0]["path"] = "res://scenes/terrain/polisa_station_field_visual.tscn"
 live["place_presentation"]["field_craft_scale"] = True
 if ADMINISTRATION:
  live["place_presentation"]["props"][0]["path"] = "res://scenes/terrain/polisa_station_administration_visual.tscn"
  live["markers"]["administration_terminal"].update(name="Datenterminal", marker_type_id="objective_point")
 else:
  live["markers"].pop("administration_terminal", None)
 if CLINIC:
  live["place_presentation"]["props"][0]["path"] = "res://scenes/terrain/polisa_station_clinic_visual.tscn"
  live["markers"]["medical_treatment"].update(name="Behandlungsplatz", marker_type_id="objective_point")
 else:
  live["markers"].pop("medical_treatment", None)
 if SHOPS:
  live["place_presentation"]["props"][0]["path"] = "res://scenes/terrain/polisa_station_shops_visual.tscn"
 if SHOPS_EXTRA:
  live["place_presentation"]["props"][0]["path"] = "res://scenes/terrain/polisa_station_shops_extra_visual.tscn"
 if TRIPO_PRODUCTION:
  live["place_presentation"]["props"][0]["path"] = PRODUCTION_VISUAL
 live["place_presentation"]["space_bounds_plane"] = L["space_bounds"]
 live["place_world"]["layout_revision"] = L["revision"]
 live["place_world"]["space_bounds_plane"] = L["space_bounds"]
 target = source if ADOPT_FIELD else OUT / (f"polisa_station_{PRODUCTION_VARIANT}.json" if TRIPO_PRODUCTION else "polisa_station_shops_extra.json")
 target.write_bytes((json.dumps(live, ensure_ascii=False, separators=(",", ":")) + "\n").encode("utf-8"))
