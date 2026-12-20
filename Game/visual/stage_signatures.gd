extends Node3D

const Course = preload("res://route.gd")
const Verge = preload("res://visual/trailside.gd")
const Leaves = preload("res://visual/leaf_cutouts.gd")
const DRIFT := 14
var trail: Node3D
var bushes: Array[Node3D] = []
var bush_origins: Array[Vector3] = []
var flecks := MultiMeshInstance3D.new()
var particles := MultiMesh.new()
var brush := MultiMeshInstance3D.new()
var leaf_blades := MultiMesh.new()
var entered_at := 0.0
var wake := 0.0
var last_phase := 0
var age := 0.0
var active_verge := -1

func attach(world: Node3D, verge: Node3D) -> void:
	trail=world
	process_physics_priority=32
	_build_woods()
	_build_wind()
	_build_stone_gate(verge)
	set_physics_process(world.has_method("gameplay_camera"))

func _build_woods() -> void:
	var leaf:=Leaves.material_for("024")
	var crown:=Leaves.cluster(53278,true)
	for i in Course.CROSSINGS.size():
		var side: float = -1.0 if i%2==0 else 1.0
		var d: float=Course.CROSSINGS[i]
		var base:=Verge.ground_surface(side*2.4,d)
		var stalk:=Node3D.new()
		bushes.append(stalk)
		bush_origins.append(base)
		add_child(stalk)
		stalk.global_position=base
		if leaf==null:
			continue
		for k in 5:
			var patch:=MeshInstance3D.new()
			patch.mesh=crown
			patch.material_override=leaf
			patch.position=Vector3(side*(0.16+0.17*k),0.18+0.11*float((k+1)%3),(k-2)*0.31)
			patch.scale=Vector3(0.63,0.59+0.06*k,0.68)
			patch.rotation=Vector3(0.25*sin(k*1.8),k*1.7,-0.18*side)
			patch.visibility_range_end=20.0
			stalk.add_child(patch)

func _build_wind() -> void:
	var ribbon:=QuadMesh.new()
	ribbon.size=Vector2(0.21,0.032)
	var material:=StandardMaterial3D.new()
	material.albedo_color=Color("c7bda0")
	material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode=BaseMaterial3D.CULL_DISABLED
	ribbon.material=material
	particles.transform_format=MultiMesh.TRANSFORM_3D
	particles.mesh=ribbon
	particles.instance_count=DRIFT
	flecks.multimesh=particles
	flecks.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flecks.custom_aabb=AABB(Vector3(-6,-1,-8),Vector3(12,5,14))
	add_child(flecks)
	flecks.hide()
	brush.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	brush.custom_aabb=AABB(Vector3(-2,-1,-2),Vector3(4,3,4))
	var leaf:=SphereMesh.new()
	leaf.radial_segments=6
	leaf.rings=3
	var ochre:=StandardMaterial3D.new()
	ochre.albedo_color=Color("9c8548")
	ochre.roughness=0.89
	leaf.material=ochre
	leaf_blades.transform_format=MultiMesh.TRANSFORM_3D
	leaf_blades.mesh=leaf
	leaf_blades.instance_count=7
	brush.multimesh=leaf_blades
	add_child(brush)
	brush.hide()

func _build_stone_gate(verge: Node3D) -> void:
	if trail.path.outcrop_mesh==null:
		return
	var masonry: Array[Transform3D]=[]
	for side: float in [-1.0,1.0]:
		for j in 8:
			var d:=Course.STAIRS+0.05+j*0.44
			var x:=side*(1.29+0.13*cos(j*0.65))
			var at:=Verge.ground_surface(x,d)
			var foot := 0.29+0.028*sin(j*3.9)
			var yaw := Basis.from_euler(Vector3(0.10,0.20*sin(j*4.0),0.06))
			var volume:=Vector3(foot*1.21,foot*0.96,foot*1.46)
			masonry.append(Transform3D(yaw.scaled(volume),at-Vector3.UP*0.035))
			if j in [0,1,2,3,5,7]:
				masonry.append(Transform3D(yaw.scaled(volume*0.77),at+Vector3.UP*0.18+Vector3(side*0.07,0,0.11)))
	verge.batch("StairShoulderMasonry",masonry,trail.path.outcrop_mesh,trail.path.outcrop_material,37.0,true)

func _physics_process(delta: float) -> void:
	if not is_instance_valid(trail):
		return
	var events = trail.stage_hazards
	age+=delta
	if trail.tour.active:
		brush.hide()
		flecks.hide()
		return
	var desired: int=trail.crossing if events.wildlife_phase in [1,2] else -1
	if desired != active_verge:
		active_verge=desired
		entered_at=age
	for i in bushes.size():
		var pulse := 0.0
		if i==active_verge:
			var t:=age-entered_at
			var decay:=lerpf(0.18,1.0,exp(-t*1.6))
			pulse=sin(t*17.0)*decay*0.24
		bushes[i].rotation.z=lerpf(bushes[i].rotation.z,pulse,1.0-exp(-18.0*delta))
	brush.visible=desired>=0 and age-entered_at<0.96
	if brush.visible:
		var direction: float=events.wildlife_side
		brush.global_position=bush_origins[desired]
		var since := age-entered_at
		for i in leaf_blades.instance_count:
			var u:=clampf((since-i*0.036)/0.61,0.0,1.0)
			var leap:=sin(PI*u)
			var drift:=Vector3(-direction*(0.24+u*0.71),0.11+0.47*leap,(i-3)*0.085+0.27*u)
			var sizes:=Vector3(0.057,0.009,0.028)*leap
			var tumble:=Basis.from_euler(Vector3(u*4.0,i*1.7,u*2.3))
			leaf_blades.set_instance_transform(i,Transform3D(tumble.scaled(sizes),drift))
	var stage: int=events.gust_phase
	if stage==0 or events.gust_side==0:
		flecks.hide()
		last_phase=0
		return
	if last_phase==0:
		wake=0.0
	last_phase=stage
	var side: float=events.gust_side
	wake+=delta*(1.3 if stage==2 else 0.78)
	flecks.show()
	var pelvis: Vector3=trail.player.pelvis
	flecks.global_position=pelvis-Vector3.UP*0.56
	for i in DRIFT:
		var u:=fposmod(wake+float(i)*0.272,1.0)
		var x: float=side*lerpf(-3.42,3.45,u)
		var z:=lerpf(-2.95,-0.82,fposmod(float(i)*0.391,1.0))
		var y:=0.10+0.43*fposmod(float(i)*0.683,1.0)+0.12*sin(u*TAU+i)
		var k:=0.63 if stage==1 else 1.0
		var in_aim := absf(x)<0.38 and y<0.55
		var scale:=Vector3(k,k,k)*(0.02 if in_aim else 1.0)
		var tilt:=Basis.from_euler(Vector3(i*0.12,0.13*sin(i),-0.18*side+sin(u*TAU+i)*0.10))
		particles.set_instance_transform(i,Transform3D(tilt.scaled(scale),Vector3(x,y,z)))