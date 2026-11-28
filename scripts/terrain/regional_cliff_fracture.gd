extends RefCounted
## Approved fractured sandstone direction. Static render triangles only.
## The four boundary edges stay exactly on the owning terrain face. Interior
## facets recess into its volume; no new stand, collision, LOS or RNG owner.

## detail=true (Grafikpass R3, small maps only): a broken ledge at mid-height,
## a recessed upper block, a bulging lower block and more talus. Ten triangles
## per face instead of four; the four boundary edges still stay on the face.
## Paket K3: edge_break = Vector2(Hoehenstufe, Welteinheiten je Meter); (0,0) = aus (Netz wie vorher).
## Nur mit detail=true, nur bei jedem dritten Stueck (key%3==0), nur ab zwei Stufen Hoehe: hoechstens
## EDGE_BREAK_MAX_TRIANGLES Zusatzdreiecke (Simssteine an der Oberkante), die Wandflaeche bleibt unveraendert.
const EDGE_BREAK_MAX_TRIANGLES := 6

static func append_face(surface:SurfaceTool,a:Vector3,b:Vector3,base_a:Vector3,base_b:Vector3,seed:int,cell_size:float=1.0,rubble:bool=true,detail:bool=false,edge_break:Vector2=Vector2.ZERO)->int:
	var height:float=maxf(a.y-base_a.y,b.y-base_b.y)
	var tangent:Vector3=Vector3(b.x-a.x,0.0,b.z-a.z)
	if height<=0.00001 or tangent.length()<0.00001:return 0
	var outward:Vector3=Vector3(tangent.z,0.0,-tangent.x).normalized()
	# Small steps have no legible interior fracture at tactical zoom. Keep their
	# exact silhouette with two triangles; reserve facets/rubble for steep faces.
	if height<cell_size*1.25:
		return _triangle(surface,a,base_a,base_b)+_triangle(surface,a,base_b,b)
	var depth:float=minf(cell_size*0.11,height*0.12)
	var key:int=absi(seed)
	if detail:
		var count:int=_detailed_face(surface,a,b,base_a,base_b,outward,tangent.normalized(),height,key,cell_size,rubble)
		if edge_break.x>0.0 and edge_break.y>0.0 and key%3==0 and height>=edge_break.x*2.0-0.00001:
			count+=edge_blocks(surface,a,b,outward,tangent.length(),height,key,edge_break.y)
		return count
	var u:float=0.34+float(key%25)*0.01
	var rise:float=0.35+float((key/25)%31)*0.01
	var center:Vector3=base_a.lerp(base_b,u).lerp(a.lerp(b,u),rise)-outward*depth
	var boundary:Array[Vector3]=[a,base_a,base_b,b]
	var triangles:=0
	# Four broad fracture facets retain every outside edge. The former 3x2
	# subdivision used twelve triangles per face and overflowed the actual
	# 512x256 mission resource cache. No per-frame tessellation or terrain edits.
	for edge in range(4):
		triangles+=_triangle(surface,boundary[edge],boundary[(edge+1)%4],center)
	if rubble and height>=cell_size*0.4 and key%11==0:
		var foot:Vector3=base_a.lerp(base_b,0.32+float(key%33)*0.01)
		triangles+=_rubble(surface,foot+outward*cell_size*0.025,tangent.normalized(),outward,cell_size*0.055)
	return triangles

static func _detailed_face(surface:SurfaceTool,a:Vector3,b:Vector3,base_a:Vector3,base_b:Vector3,outward:Vector3,tangent:Vector3,height:float,key:int,cell_size:float,rubble:bool)->int:
	# Pure functions of the cell/edge key: stable across rebuilds and chunks.
	var r0:float=float(key%97)/96.0
	var r1:float=float((key/97)%89)/88.0
	var r2:float=float((key/8633)%83)/82.0
	var r3:float=float((key/716539)%79)/78.0
	# Ledge line: both ends slide along their own boundary edge only.
	var left:Vector3=a.lerp(base_a,0.34+r0*0.26)
	var right:Vector3=b.lerp(base_b,0.34+r1*0.26)
	var ledge:Vector3=left.lerp(right,0.35+r2*0.3)+outward*cell_size*(0.05+r3*0.07)+Vector3.UP*height*(r0-0.5)*0.08
	var upper:Vector3=a.lerp(b,0.3+r1*0.4).lerp(ledge,0.5)-outward*cell_size*(0.06+r2*0.07)
	var lower:Vector3=base_a.lerp(base_b,0.3+r3*0.4).lerp(ledge,0.45)+outward*cell_size*(0.03+r0*0.06)
	var triangles:=0
	var top:Array[Vector3]=[a,left,ledge,right,b]
	for index in range(top.size()):
		triangles+=_triangle(surface,top[index],top[(index+1)%top.size()],upper)
	var bottom:Array[Vector3]=[left,base_a,base_b,right,ledge]
	for index in range(bottom.size()):
		triangles+=_triangle(surface,bottom[index],bottom[(index+1)%bottom.size()],lower)
	if rubble and key%3==0:
		var foot:Vector3=base_a.lerp(base_b,0.2+r2*0.6)
		triangles+=_rubble(surface,foot+outward*cell_size*(0.07+r1*0.06),tangent,outward,cell_size*(0.07+r3*0.07))
		if key%2==0:
			triangles+=_rubble(surface,foot+outward*cell_size*0.2+tangent*cell_size*(r0-0.5)*0.3,tangent,outward,cell_size*(0.04+r2*0.04))
	return triangles

## Ein bis zwei Simssteine als Tetraeder: zwei Punkte oben auf der Kante (auf der Wandebene), eine Spitze
## 0,15-0,35 m vor der Wand und 0,3-0,8 m tiefer, ein Fusspunkt leicht in der Wand. Die Luecke zwischen zwei
## Bloecken wirkt als Kerbe. Rein Funktion des Schluessels, kein Zufall. Gibt die Dreieckszahl zurueck (3 oder 6).
static func edge_blocks(surface:SurfaceTool,a:Vector3,b:Vector3,outward:Vector3,edge_length:float,height:float,key:int,units_per_meter:float)->int:
	var blocks:int=1+int((key/3)%2)
	var r0:float=float((key/7)%41)/40.0
	var r1:float=float((key/289)%37)/36.0
	var r2:float=float((key/10693)%31)/30.0
	var triangles:=0
	for index in range(blocks):
		var rv:float=r0 if index==0 else r2
		var rw:float=r1 if index==0 else r0
		var rp:float=r2 if index==0 else r1
		var centre:float=(0.5 if blocks==1 else (0.27 if index==0 else 0.73))+(rv-0.5)*(0.3 if blocks==1 else 0.12)
		var width:float=minf((0.3+rw*0.5)*units_per_meter,edge_length*(0.4 if blocks==1 else 0.28))
		var drop:float=minf((0.3+rv*0.5)*units_per_meter,height*0.3)
		var out:float=(0.15+rp*0.2)*units_per_meter
		var half:float=width*0.5/edge_length
		var p0:Vector3=a.lerp(b,centre-half)
		var p1:Vector3=a.lerp(b,centre+half)
		var mid:Vector3=a.lerp(b,centre)
		var tip:Vector3=mid+outward*out+Vector3.DOWN*drop
		var foot:Vector3=mid-outward*out*0.6+Vector3.DOWN*drop*0.85
		var inside:Vector3=(p0+p1+tip+foot)*0.25-outward*out*0.5
		triangles+=_triangle_facing(surface,p0,p1,tip,inside)
		triangles+=_triangle_facing(surface,p0,tip,foot,inside)
		triangles+=_triangle_facing(surface,p1,foot,tip,inside)
	return triangles

## Dreieck, dessen Normale vom Innenpunkt weg zeigt (Wicklung wird bei Bedarf gedreht).
static func _triangle_facing(surface:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,inside:Vector3)->int:
	var normal:Vector3=(c-a).cross(b-a)
	if normal.dot((a+b+c)/3.0-inside)<0.0:
		return _triangle(surface,a,c,b)
	return _triangle(surface,a,b,c)

static func _rubble(surface:SurfaceTool,center:Vector3,tangent:Vector3,outward:Vector3,radius:float)->int:
	var ring:Array[Vector3]=[center+tangent*radius,center+outward*radius*0.8,center-tangent*radius*0.75,center-outward*radius*0.55]
	var top:Vector3=center+Vector3.UP*radius*0.85+tangent*radius*0.12
	var triangles:=0
	for edge in range(4):triangles+=_triangle(surface,ring[(edge+1)%4],ring[edge],top)
	return triangles

static func _triangle(surface:SurfaceTool,a:Vector3,b:Vector3,c:Vector3)->int:
	var normal:Vector3=(c-a).cross(b-a)
	if normal.length_squared()<0.00000001:return 0
	surface.set_normal(normal.normalized())
	surface.add_vertex(a);surface.add_vertex(b);surface.add_vertex(c)
	return 1
