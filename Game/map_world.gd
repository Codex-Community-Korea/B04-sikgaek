extends Node3D

const Course = preload("res://route.gd")
const Verge = preload("res://visual/trailside.gd")
var path = Course.new()
var distance_m = 0.0
var time = 0.0

var light: DirectionalLight3D
var sky: Environment
var wind_depth_accent := 0.0
var ridge_material: ShaderMaterial
var deer = Node3D.new()
var water_deer_visual = preload("res://visual/water_deer_visual.gd").new()
var wildlife_variants = preload("res://visual/wildlife_variants.gd").new()
var deer_nodes: Array[Node] = []
var wildlife_occupied_stone := -1
var wildlife_anchor := Vector3.INF
var rain = CPUParticles3D.new()
var rain_surface := StandardMaterial3D.new()
var crossing = -1
var elapsed = 0.0

func build_map():
	path.build(self)
	preload("res://visual/scanned_moss.gd").bind_tread_material(path)
	var earth = MeshInstance3D.new()
	var base = SurfaceTool.new()
	base.begin(Mesh.PRIMITIVE_TRIANGLES)
	var across: Array[float] = [-51.0,-40.0,-32.0,-26.0,-20.0,-15.0,-12.0,-10.0,-8.0,-6.5,-5.0,-4.1,-3.2,-2.6,2.6,3.2,4.1,5.0,6.5,8.0,10.0,12.0,15.0,20.0,26.0,32.0,40.0,51.0]
	for row in range(-36,ceili(Course.FINISH*2)+42):
		for col in range(across.size()-1):
			for corner in [0,2,1,2,3,1]:
				var x: float = across[col+corner%2]
				var d := (row+floorf(corner/2.0))*0.5
				var at: Vector3 = Verge.ground_surface(x,d)
				var lateral: Vector3 = Verge.ground_surface(x+0.06,d)-Verge.ground_surface(x-0.06,d)
				var forward: Vector3 = Verge.ground_surface(x,d+0.06)-Verge.ground_surface(x,d-0.06)
				base.set_normal(lateral.cross(forward).normalized())
				base.set_color(Color(smoothstep(2.1,5.0,absf(x)),0.0,0.0,1.0))
				base.add_vertex(at)
	var dirt = ShaderMaterial.new()
	dirt.shader = preload("res://visual/forest_bed.gdshader")
	dirt.set_shader_parameter("forest_tex",preload("res://textures/forest_floor_diff_1k.jpg"))
	earth.mesh=base.commit()
	earth.material_override=dirt
	add_child(earth)

	light = DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-23.0,128.0,0.0)
	light.light_color = Color("ffdbac")
	light.light_energy = 1.12
	light.shadow_enabled = true
	light.directional_shadow_max_distance = 35.0
	light.directional_shadow_blend_splits = true
	add_child(light)
	sky = Environment.new()
	sky.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_color = Color("b5c9dc")
	sky.ambient_light_energy = 0.37
	sky.background_mode = Environment.BG_SKY
	sky.sky = Sky.new()
	ridge_material = ShaderMaterial.new()
	ridge_material.shader = preload("res://visual/ridge_layers.gdshader")
	sky.sky.sky_material = ridge_material
	ridge_material.set_shader_parameter("sun_dir",light.global_basis.z.normalized())
	sky.fog_sky_affect = 0.0
	sky.fog_enabled = true
	sky.fog_mode = Environment.FOG_MODE_DEPTH
	sky.fog_depth_begin = 13.0
	sky.fog_depth_end = 115.0
	sky.fog_depth_curve = 1.35
	sky.fog_density = 0.40
	build_scenery()

func part(parent, shape: PrimitiveMesh, pos: Vector3, tint: String):
	var item = MeshInstance3D.new()
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(tint)
	shape.material = mat
	item.mesh = shape
	item.position = pos
	item.visibility_range_end = 21
	parent.add_child(item)
	return item

func block(parent, pos, size, tint):
	var box = BoxMesh.new()
	box.size = size
	return part(parent, box, pos, tint)

func build_downslope_understory(verge: Node3D) -> void:
	var cards:=preload("res://visual/leaf_cutouts.gd")
	var barkleaf:=cards.material_for("024")
	if barkleaf == null:
		return
	var rng:=RandomNumberGenerator.new()
	rng.seed=78452
	var foliage: Array[Transform3D]=[]
	for host: Vector3 in [Vector3(7.6,10.7,1.2),Vector3(9.6,14.1,0.9),Vector3(5.3,18.4,0.8),Vector3(7.2,26.7,0.9),Vector3(12.4,30.9,1.25),Vector3(7.4,42.8,0.9),Vector3(9.3,49.6,1.14),Vector3(6.6,56.8,0.83),Vector3(10.9,59.2,1.18),Vector3(10.0,69.9,0.97)]:
		for i in 5:
			var a:=rng.randf()*TAU
			var x:=host.x+cos(a)*rng.randf_range(0.2,1.65)
			var d:=host.y+sin(a)*rng.randf_range(0.25,1.7)
			var w:=host.z*rng.randf_range(0.44,0.94)
			var p:=Verge.ground_surface(x,d)+Vector3.UP*(w*0.43)
			foliage.append(Transform3D(Basis(Vector3.UP,a).scaled(Vector3(w,w*0.88,w*0.76)),p))
	verge.batch("ValleyUnderstory",foliage,cards.cluster(2167,true),barkleaf,44.0,true)

func build_scenery():
	var verge = Verge.new()
	verge.name = "Trailside"
	add_child(verge)
	verge.build(path)
	build_downslope_understory(verge)
	preload("res://visual/backwoods.gd").compose(verge,path)
	preload("res://visual/opening_trail.gd").compose(verge,path)
	preload("res://visual/understory_patches.gd").compose(verge)
	preload("res://visual/hillside_gallery.gd").compose(verge,path)
	preload("res://visual/finish_outlook.gd").compose(verge,path)
	preload("res://visual/stage_landmarks.gd").compose(verge,path)
	preload("res://visual/scanned_moss.gd").place_scan_subset(verge,path)
	var signatures := preload("res://visual/stage_signatures.gd").new()
	signatures.name = "StageSignatures"
	add_child(signatures)
	signatures.attach(self,verge)
	add_child(deer)
	deer.name = "DeerPlaceholder"
	deer.hide()
	if not water_deer_visual.attach(deer):
		block(deer,Vector3(0,0.56,0),Vector3(0.78,0.34,0.29),"ae673b")
		block(deer,Vector3(0.34,0.8,0),Vector3(0.2,0.39,0.21),"bf7743").rotation.z = -0.35
		block(deer,Vector3(0.49,0.97,0),Vector3(0.34,0.18,0.2),"cf9058")
		block(deer,Vector3(-0.4,0.67,0),Vector3(0.13,0.15,0.17),"fff2dc")
		for side in [-1,1]:
			block(deer,Vector3(0.38,1.12,0.09*side),Vector3(0.08,0.2,0.06),"724027").rotation.x = side*0.45
			block(deer,Vector3(0.52,1,0.1*side),Vector3.ONE*0.045,"211811")
			for end in [-1,1]:
				block(deer,Vector3(0.27*end,0.26,0.09*side),Vector3(0.075,0.53,0.075),"673a28")
	deer_nodes = deer.get_children()
	wildlife_variants.attach(deer)
	var goal = Course.slope(Vector2(Course.center(Course.FINISH),Course.FINISH+0.85))
	block(self,goal+Vector3.DOWN*0.12,Vector3(3.6,0.3,1.65),"c8b99a")
	for side in [-1,1]:
		block(self,goal+Vector3(1.45*side,1.3,0),Vector3(0.14,3,0.14),"594330")
	block(self,goal+Vector3.UP*2.55,Vector3(3.2,0.55,0.16),"185547")
	var sign = Label3D.new()
	sign.text = "하산 완료"
	sign.position = goal+Vector3(0,2.55,0.1)
	sign.font_size = 64
	add_child(sign)
	rain.amount = 1500
	rain.lifetime = 0.7
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(6,1,6)
	rain.gravity = Vector3.ZERO
	rain.spread = 2
	rain.initial_velocity_min = 10
	rain.initial_velocity_max = 13
	rain.particle_flag_align_y = true
	var drop = BoxMesh.new()
	drop.size = Vector3(0.006,0.24,0.006)
	rain_surface.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rain_surface.albedo_color = Color(0.75,0.9,1,0.58)
	drop.material = rain_surface
	rain.mesh = drop
	rain.emitting = false
	add_child(rain)

func animal_stone(id: int) -> Vector3:
	var stone = path.stones[id]
	return path.top_at(stone,stone.point)

func wildlife_entry(station: int) -> Vector3:
	var species := Course.wildlife_kind(station)
	if species==Course.BOAR:
		var p := animal_stone(Course.BOAR_CENTER_STONE)
		return Course.slope(Vector2(p.x+1.37,-p.z+1.45))
	if species==Course.SNAKE:
		var p := animal_stone(Course.SNAKE_EDGE_STONE)
		return p+Vector3(-0.38,-0.09,0.10)
	return Course.slope(Course.deer_lane(station,0.0))

func boar_lane(progress: float, stone: Vector3) -> Vector2:
	var lead := smoothstep(0.0,0.42,progress)
	var peel := smoothstep(0.68,1.0,progress)
	# Reach the centre while the lane is occupied, before peeling off.
	var approach := 1.0-(1.0-progress)*(1.0-progress)
	return Vector2(stone.x+1.37*(1.0-lead)+1.42*peel,-stone.z+lerpf(1.45,0.03,approach))

func show_boar(progress: float):
	var center := animal_stone(Course.BOAR_CENTER_STONE)
	var here := boar_lane(progress,center)
	var direction := boar_lane(minf(progress+0.012,1.0),center)-boar_lane(maxf(progress-0.012,0.0),center)
	deer.rotation.y = atan2(direction.y,direction.x)
	var floor := Course.slope(here)
	var picked: Dictionary = path.pick(floor+Vector3.UP*1.3,Vector3.DOWN)
	deer.position = picked.get("point",floor)
	if progress>0.35 and progress<0.72:
		wildlife_occupied_stone = Course.BOAR_CENTER_STONE

func show_snake(progress: float):
	var center := animal_stone(Course.SNAKE_EDGE_STONE)
	var drift := -0.38*(1.0-smoothstep(0.03,0.24,progress))-0.50*smoothstep(0.76,1.0,progress)
	deer.rotation.y = 0.12 if progress<0.75 else PI
	deer.position = center+Vector3(drift,lerpf(-0.08,0.018,1.0-clampf(absf(drift)/0.32,0.0,1.0)),0.04)
	if progress>=0.21 and progress<=0.78:
		wildlife_occupied_stone = Course.SNAKE_EDGE_STONE

func update_events(delta, previous, focus):
	var just_armed := false
	for i in Course.CROSSINGS.size():
		var trigger = Course.CROSSINGS[i]-3.2
		if previous < trigger and distance_m >= trigger and wildlife_variants.available(Course.wildlife_kind(i)):
			crossing = i
			just_armed = true
			elapsed = 0.0
	var warning := Course.DEER_WARNING
	var progress := 0.0
	var species := Course.wildlife_kind(crossing)
	wildlife_occupied_stone = -1
	wildlife_anchor = Vector3.INF
	if crossing >= 0:
		# Distance only arms an encounter. Do not advance on the trigger frame.
		if not just_armed:
			elapsed += delta
		var d: float = Course.CROSSINGS[crossing]
		warning = Course.wildlife_warning(crossing)
		var traversal := Course.wildlife_traverse(crossing)
		progress = clampf((elapsed-warning)/traversal,0.0,1.0)
		wildlife_anchor = wildlife_entry(crossing)
		if species==Course.BOAR:
			show_boar(progress)
		elif species==Course.SNAKE:
			show_snake(progress)
		else:
			var track := Course.deer_lane(crossing,1.0)-Course.deer_lane(crossing,0.0)
			deer.rotation.y = atan2(track.y,track.x)
			deer.position = Course.slope(Course.deer_lane(crossing,progress))
			deer.position.y += 0.24*abs(sin(progress*TAU))
		if elapsed>=warning+traversal or absf(distance_m-d)>4.0:
			crossing = -1
			species = -1
	deer.visible = crossing >= 0
	for node: Node3D in deer_nodes:
		node.visible = species==Course.DEER
	var phase := 0 if elapsed<=0.0 else (1 if elapsed<warning else 2)
	var anim_time := 0.0 if phase==0 else 0.06+0.49*clampf(elapsed/warning,0.0,1.0)+1.30*progress
	water_deer_visual.animate(anim_time,species==Course.DEER)
	wildlife_variants.update(species,phase,progress)
	var storm = distance_m >= Course.STORM
	var blend = smoothstep(Course.STORM-2.25,Course.STORM+2.0,distance_m)
	var veil := smoothstep(Course.STORM-1.95,Course.STORM+2.7,distance_m)
	# Last stair landing opens a weather window; already wet stones stay wet.
	var opening := smoothstep(Course.STAIRS+2.15,Course.FINISH-1.45,distance_m)
	var cover: float = blend*(1.0-0.73*opening)
	sky.background_color = Color("657e84").lerp(Color("526675"),cover)
	sky.fog_light_color = sky.background_color
	sky.fog_depth_begin = lerpf(13.0,4.8,veil)-2.55*wind_depth_accent*veil+6.2*opening
	sky.fog_depth_end = lerpf(115.0,16.8,veil)-8.5*wind_depth_accent*veil+63.0*opening
	sky.fog_density = lerpf(0.40,0.91,veil)+0.07*wind_depth_accent*veil-0.31*opening
	sky.fog_depth_curve = lerpf(1.35,1.41,veil)+0.20*opening
	sky.fog_sky_affect = veil*(0.37+0.54*wind_depth_accent)*(1.0-0.79*opening)
	ridge_material.set_shader_parameter("storm",cover)
	light.light_energy = lerpf(1.12,0.49,blend)+opening*0.31
	light.light_color = Color("ffdbac").lerp(Color("bac9db"),cover)
	sky.ambient_light_energy = lerpf(0.37,0.32,blend)
	sky.ambient_light_color = Color("b5c9dc").lerp(Color("d1dbdd"),blend)
	rain.emitting = storm
	rain.visible = storm
	rain_surface.albedo_color = Color(0.75,0.9,1.0,lerpf(0.58,0.13,opening))
	rain.position = focus+Vector3(-1.5,4,-2)
	rain.direction = Vector3(-0.15+0.065*sin(time*0.9),-1,0.035).normalized()
