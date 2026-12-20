extends Node3D

const Course = preload("res://route.gd")
const Verge = preload("res://visual/trailside.gd")
const Leaves = preload("res://visual/leaf_cutouts.gd")
const DRIFT := 31
var trail: Node3D
var bushes: Array[Node3D] = []
var bush_origins: Array[Vector3] = []
var flecks := MultiMeshInstance3D.new()
var particles := MultiMesh.new()
var brush := MultiMeshInstance3D.new()
var leaf_blades := MultiMesh.new()
var entered_at := 0.0
var wake := 0.0
var signed_wind := 0.0
var wind_tip := 0.0
var wind_alpha := 0.0
var wet_rank := 0
var bent_grass := MultiMeshInstance3D.new()
var grass_mesh := MultiMesh.new()
var grass_sites: Array[Vector3] = []
var last_phase := 0
var age := 0.0
var active_verge := -1

func attach(world: Node3D, verge: Node3D) -> void:
	trail=world
	process_physics_priority=32
	_build_woods()
	_build_wind()
	_build_wind_grass()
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
	# Curved leaf mesh, not a solid UI line. All motion follows an event vector.
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tip:=Vector3(0.12,0.0,0.0)
	var tail:=Vector3(-0.15,-0.012,0.0)
	var crown:=Vector3(-0.06,0.021,0.008)
	for v: Vector3 in [tail,Vector3(-0.04,0.028,0),crown,crown,Vector3(-0.04,0.028,0),tip,tail,crown,Vector3(-0.04,-0.018,0),crown,tip,Vector3(-0.04,-0.018,0)]:
		st.add_vertex(v)
	st.generate_normals()
	var ribbon:=st.commit()
	var material:=StandardMaterial3D.new()
	material.albedo_color=Color("c4bb91")
	material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode=BaseMaterial3D.CULL_DISABLED
	ribbon.surface_set_material(0,material)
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

func _build_wind_grass() -> void:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for n in 6:
		var b:=Basis(Vector3.UP,n*TAU/6.0)
		var edge:=b*Vector3(0.023,0,0)
		var base:=b*Vector3(0,0,0.018+0.014*n)
		var crown:=base+b*Vector3(0.018,0.14+0.021*n,0.07)
		var top:=base+b*Vector3(-0.007,0.26+0.035*n,0.145)
		for v: Vector3 in [base-edge,base+edge,crown+edge*0.32,base-edge,crown+edge*0.32,crown-edge*0.32,crown-edge*0.32,crown+edge*0.32,top]:
			st.add_vertex(v)
	st.generate_normals()
	var blade:=st.commit()
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=Color("717346")
	mat.roughness=0.89
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	blade.surface_set_material(0,mat)
	for center: float in [Course.STORM-0.75,78.65,84.25,91.5,97.1]:
		for side: float in [-1.0,1.0]:
			for n in 9:
				var x:=side*(1.12+0.29*float(n%3)+0.12*sin(n*2.1))
				var d:=center+float(n-4)*0.55+0.15*sin(n*1.61)
				grass_sites.append(Verge.ground_surface(x,d))
	grass_mesh.transform_format=MultiMesh.TRANSFORM_3D
	grass_mesh.mesh=blade
	grass_mesh.instance_count=grass_sites.size()
	bent_grass.multimesh=grass_mesh
	bent_grass.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bent_grass.visibility_range_end=29.0
	add_child(bent_grass)
	for i in grass_sites.size():
		grass_mesh.set_instance_transform(i,Transform3D(Basis(Vector3.UP,i*2.40),grass_sites[i]))

func _wind_visual(delta: float, events) -> void:
	var d: float=trail.distance_m
	var stage: int=events.gust_phase
	var side: float=events.gust_side
	var target:=0.0
	if d>=Course.STORM and d<Course.STAIRS:
		side=events.ambient_wind_side if side==0.0 else side
		target=0.20+0.035*sin(age*1.2)
	if stage>0 and side!=0.0:
		# Existing player wind is the only gameplay force. The visual tail has no effect on it.
		target=0.51 if stage==1 else clampf(0.50+absf(events.pressure)*0.50,0.0,1.0)
	elif d>=Course.STORM-2.2 and d<Course.STORM+0.40:
		side=events.gust_direction(0)
		target=smoothstep(Course.STORM-2.2,Course.STORM-0.35,d)*0.37
	elif d<Course.STAIRS:
		var next_gust: int=events.gust_index+1
		if next_gust<events.gust_locations.size():
			var arriving: float=events.gust_station(next_gust)-d
			if arriving>0.0 and arriving<1.6:
				side=events.gust_direction(next_gust)
				target=maxf(target,(1.0-smoothstep(0.24,1.6,arriving))*0.31)
	wind_tip=lerpf(wind_tip,target,1.0-exp(-(9.0 if target>wind_tip else 5.4)*delta))
	if side!=0.0:
		# Reverse the *travel*, never ease through frames moving against a new warning.
		signed_wind=side
	if d<Course.STORM-2.5 or d>=Course.STAIRS:
		wind_tip=0.0
	wind_alpha=wind_tip
	last_phase=stage
	trail.wind_depth_accent=clampf((wind_tip-0.24)/0.76,0.0,1.0) if d>=Course.STORM else 0.0
	for i in grass_sites.size():
		var site:=grass_sites[i]
		if absf(-site.z-d)>8.0:
			continue
		var lean: float=-signed_wind*wind_tip*(0.65+0.19*sin(age*7.0+float(i)*0.46))
		var shape:=Basis(Vector3.BACK,lean)*Basis(Vector3.UP,i*2.40)
		grass_mesh.set_instance_transform(i,Transform3D(shape,site))
	flecks.visible=wind_tip>0.055
	if not flecks.visible:
		return
	var travel:=signed_wind
	wake=fposmod(wake+delta*travel*lerpf(0.50,1.66,wind_tip),256.0)
	var pelvis: Vector3=trail.player.pelvis
	flecks.global_position=pelvis-Vector3.UP*0.51
	for i in DRIFT:
		var u:=fposmod(wake+float(i)*0.272,1.0)
		var x:=lerpf(-3.68,3.67,u)
		var z:=lerpf(-3.72,-0.74,fposmod(float(i)*0.391,1.0))
		var y:=0.07+0.46*fposmod(float(i)*0.683,1.0)+0.11*sin(u*TAU+i)
		var leave_center:=smoothstep(0.39,0.71,absf(x))
		var fade_edge:=smoothstep(0.0,0.12,u)*(1.0-smoothstep(0.86,1.0,u))
		var scale:=Vector3(1,1,1)*(0.28+wind_alpha*0.92)*fade_edge*leave_center*(0.56+0.73*fposmod(float(i)*0.37,1.0))
		var tilt:=Basis.from_euler(Vector3(i*0.17+u*5.0,(PI if travel<0.0 else 0.0)+0.19*sin(i),-0.18*travel+sin(u*TAU+i)*0.23))
		particles.set_instance_transform(i,Transform3D(tilt.scaled(scale),Vector3(x,y,z)))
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
	# The wildlife roster can schedule beyond the authored shrub sites.
	var origin := Vector3.INF
	if desired>=0 and age-entered_at<0.96 and trail.wildlife_distance_at(desired)>=0.0:
		origin=trail.wildlife_entry(desired)
	brush.visible=origin.is_finite()
	if brush.visible:
		var direction: float=events.wildlife_side
		brush.global_position=origin
		var since := age-entered_at
		for i in leaf_blades.instance_count:
			var u:=clampf((since-i*0.036)/0.61,0.0,1.0)
			var leap:=sin(PI*u)
			var drift:=Vector3(-direction*(0.24+u*0.71),0.11+0.47*leap,(i-3)*0.085+0.27*u)
			var sizes:=Vector3(0.057,0.009,0.028)*leap
			var tumble:=Basis.from_euler(Vector3(u*4.0,i*1.7,u*2.3))
			leaf_blades.set_instance_transform(i,Transform3D(tumble.scaled(sizes),drift))
	_wind_visual(delta,events)
