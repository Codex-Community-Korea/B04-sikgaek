extends RefCounted
## Decorative approach visible when looking uphill from the first steps.
## All boot probes query Route, never meshes in this group.
const Course = preload("res://route.gd")
const Leaves = preload("res://visual/leaf_cutouts.gd")
const JOIN := -0.82
const LAST_VISIBLE := -16.5

static func axis(d: float) -> float:
	# Start in the same track, then take the uphill bend behind the existing stand.
	return 1.72*smoothstep(3.3,10.9,-d)+3.30*smoothstep(10.0,16.5,-d)

static func width(d: float) -> float:
	return lerpf(1.07,0.78,smoothstep(3.0,14.0,-d)) + 0.077*sin(d*0.82)

static func compose(verge, path) -> void:
	var approach := Node3D.new()
	approach.name="UphillApproach"
	verge.add_child(approach)
	var builder = Course.new()
	builder.rng.seed=661433
	var rng := RandomNumberGenerator.new()
	rng.seed=119208
	var count := 0
	for row in 31:
		var d := lerpf(-0.77,LAST_VISIBLE,float(row)/30.0)
		var x := axis(d)
		var w := width(d)
		var bend := atan2(axis(d+0.14)-axis(d-0.14),0.28)
		for i in (2 if row%3!=1 else 3):
			var u := -0.54 if i==0 else (0.32 if i==1 else 0.79)
			var sx := x+w*(u+rng.randf_range(-0.20,0.19))
			var at := d+rng.randf_range(-0.15,0.13)
			if row==0:
				at=minf(at,-0.71)
				sx*=0.77
			var reach := rng.randf_range(0.21,0.38)
			if i==2:
				reach*=0.58
			var rock = Course.Stone.new()
			rock.point=Vector2(sx,at)
			rock.kind=Course.MOSS
			rock.trail_profile=1
			var angle := rng.randf()*TAU
			for k in 8:
				var edge := Vector2.from_angle(angle+k*TAU/8.0)*reach*rng.randf_range(0.87,1.12)
				edge.y *= rng.randf_range(0.58,0.83)
				rock.boundary.append(edge.rotated(-bend))
			var lift := rng.randf_range(0.095,0.160)
			if i==2:
				lift*=0.64
			var world: Vector3 = verge.floor_at(sx,at)
			var mesh := MeshInstance3D.new()
			mesh.name="WeatheredTread_%02d"%count
			mesh.mesh=builder.build_tread(rock,lift)
			mesh.position=world+Vector3.UP*lift
			mesh.material_override=path.palette[9 if i==2 or count%8==5 else count%7]
			mesh.visibility_range_end=43.0
			approach.add_child(mesh)
			count+=1
	add_rope(verge,path)
	frame_bend(verge,path)
	approach.set_meta("visual_stones",count)
	approach.set_meta("course_extent_m",-LAST_VISIBLE)
	approach.set_meta("accepted_contact",false)

static func add_rope(verge, path) -> void:
	var stakes: Array[Transform3D]=[]
	var rope: Array[Transform3D]=[]
	var knots: Array[Transform3D]=[]
	for side: float in [-1.0,1.0]:
		var join: Vector3 = verge.floor_at(verge.rail_offset(path,side,JOIN),JOIN)
		join.y=verge.rail_tread_height(path,JOIN)+0.95
		var previous := join
		var sections := 6 if side<0.0 else 8
		for i in range(1,sections+1):
			var d := JOIN-1.18*i
			var x := axis(d)+side*lerpf(absf(verge.rail_offset(path,side,JOIN)),width(d)+0.20,smoothstep(0.0,4.1,-d+JOIN))
			var post: Vector3 = verge.floor_at(x,d)
			var tie := post+Vector3.UP*0.98
			verge.piece(stakes,post-Vector3.UP*0.20,tie+Vector3.UP*0.10,0.055 if i<sections else 0.071)
			verge.piece(knots,tie-Vector3.UP*0.023,tie+Vector3.UP*0.027,0.062)
			var from := previous
			for j in range(1,7):
				var u := j/6.0
				var at := previous.lerp(tie,u)-Vector3.UP*(0.04*4.0*u*(1.0-u))
				verge.piece(rope,from,at,0.012)
				from=at
			previous=tie
	verge.batch("ApproachPosts",stakes,verge.tube(0.85,7),verge.bark(),49.0,true)
	verge.batch("ApproachRope",rope,verge.tube(1.0,5),verge.material("a58860"),49.0,false)
	verge.batch("ApproachKnots",knots,verge.tube(0.95,7),verge.material("a58860"),49.0,false)

static func frame_bend(verge, path) -> void:
	var rocks: Array[Transform3D]=[]
	var brush: Array[Transform3D]=[]
	for item: Vector3 in [Vector3(-1.34,-4.1,0.41),Vector3(1.69,-5.3,0.60),Vector3(-0.18,-8.7,0.59),Vector3(3.48,-9.42,0.76),Vector3(2.0,-13.3,0.97),Vector3(5.7,-14.7,1.39),Vector3(6.4,-15.2,0.80)]:
		var at: Vector3=verge.floor_at(item.x,item.y)
		var k := item.z
		rocks.append(Transform3D(Basis.from_euler(Vector3(0.07,item.y*0.73,0.15)).scaled(Vector3(k,k*0.63,k*0.88)),at-Vector3.UP*0.10))
	for item: Vector3 in [Vector3(5.05,-14.3,0.60),Vector3(3.88,-14.55,0.83),Vector3(4.32,-15.0,0.88),Vector3(5.34,-15.5,0.77),Vector3(4.98,-16.1,1.02),Vector3(6.18,-15.5,0.82)]:
		var at: Vector3=verge.floor_at(item.x,item.y)
		var k := item.z
		brush.append(Transform3D(Basis(Vector3.UP,item.y*2.35).scaled(Vector3(k,k*0.71,k*1.05)),at+Vector3.UP*k*0.50))
	if path.outcrop_mesh!=null:
		verge.batch("ApproachGranite",rocks,path.outcrop_mesh,path.outcrop_material,45.0,true)
	var foliage:=Leaves.material_for("024")
	if foliage!=null:
		verge.batch("ApproachTurnBrush",brush,Leaves.cluster(2731,true),foliage,45.0,true)
