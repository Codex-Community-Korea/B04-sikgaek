extends Node3D

const Course = preload("res://route.gd")
var path = Course.new()
var distance_m = 0.0
var time = 0.0

var light: DirectionalLight3D
var sky: Environment
var ridge_material: ShaderMaterial
var deer = Node3D.new()
var rain = CPUParticles3D.new()
var crossing = -1
var elapsed = 0.0

func build_map():
	path.build(self)
	var earth = MeshInstance3D.new()
	var base = SurfaceTool.new()
	base.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in range(-36,ceili(Course.FINISH*2)+36):
		for corner in [0,2,1,2,3,1]:
			var x = -28.0 if corner%2==0 else 28.0
			var d = (row+floorf(corner/2.0))*0.5
			base.set_uv(Vector2(x,d)/1.7)
			base.set_normal(Vector3.UP.rotated(Vector3.RIGHT,Course.pitch(d)))
			base.add_vertex(Course.slope(Vector2(x,d))+Vector3.DOWN*Course.BED_DEPTH)
	var dirt = StandardMaterial3D.new()
	dirt.albedo_texture = preload("res://textures/forest_floor_diff_1k.jpg")
	dirt.albedo_color = Color("716258")
	dirt.cull_mode = BaseMaterial3D.CULL_DISABLED
	earth.mesh = base.commit()
	earth.material_override = dirt
	add_child(earth)
	light = DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-34,-58,0)
	light.light_color = Color("ffe5c9")
	light.light_energy = 0.78
	light.shadow_enabled = true
	light.directional_shadow_max_distance = 12.0
	add_child(light)
	sky = Environment.new()
	sky.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_color = Color("d8e0ff")
	sky.ambient_light_energy = 0.72
	sky.background_mode = Environment.BG_SKY
	sky.sky = Sky.new()
	ridge_material = ShaderMaterial.new()
	ridge_material.shader = preload("res://visual/ridge_layers.gdshader")
	sky.sky.sky_material = ridge_material
	sky.fog_sky_affect = 0.0
	sky.fog_enabled = true
	sky.fog_density = 0.045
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

func build_scenery():
	var rng = RandomNumberGenerator.new()
	rng.seed = 308
	for side in [-1,1]:
		for n in 40:
			var d = Course.FOREST + n*0.84
			var foot = Course.slope(Vector2(Course.center(d)+side*rng.randf_range(1.85,4.4),d))
			var h = rng.randf_range(2.4,5.5)
			block(self, foot+Vector3.UP*(h*0.22), Vector3(0.19,h*0.65,0.19), "513929")
			for tier in 2:
				var pine = CylinderMesh.new()
				pine.top_radius = 0
				pine.bottom_radius = h*(0.25-tier*0.07)
				pine.height = h*0.56
				pine.radial_segments = 8
				part(self,pine,foot+Vector3.UP*h*(0.52+0.24*tier),["264936","426b46"][tier])
	add_child(deer)
	deer.name = "DeerPlaceholder"
	deer.hide()
	block(deer,Vector3(0,0.56,0),Vector3(0.78,0.34,0.29),"ae673b")
	block(deer,Vector3(0.34,0.8,0),Vector3(0.2,0.39,0.21),"bf7743").rotation.z = -0.35
	block(deer,Vector3(0.49,0.97,0),Vector3(0.34,0.18,0.2),"cf9058")
	block(deer,Vector3(-0.4,0.67,0),Vector3(0.13,0.15,0.17),"fff2dc")
	for side in [-1,1]:
		block(deer,Vector3(0.38,1.12,0.09*side),Vector3(0.08,0.2,0.06),"724027").rotation.x = side*0.45
		block(deer,Vector3(0.52,1,0.1*side),Vector3.ONE*0.045,"211811")
		for end in [-1,1]:
			block(deer,Vector3(0.27*end,0.26,0.09*side),Vector3(0.075,0.53,0.075),"673a28")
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
	var water = StandardMaterial3D.new()
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.albedo_color = Color(0.75,0.9,1,0.58)
	drop.material = water
	rain.mesh = drop
	rain.emitting = false
	add_child(rain)

func update_events(delta, previous, focus):
	for i in Course.CROSSINGS.size():
		var trigger = Course.CROSSINGS[i]-3.2
		if previous < trigger and distance_m >= trigger:
			crossing = i
			elapsed = 0
	if crossing >= 0:
		elapsed += delta
		var d = Course.CROSSINGS[crossing]
		var side = 1 if crossing%2 == 0 else -1
		var t = clampf((elapsed-0.55)/1.3,0,1)
		deer.rotation.y = 0 if side == 1 else PI
		deer.position = Course.slope(Vector2(Course.center(d)+side*lerpf(-2.4,2.4,t),d))
		deer.position.y += 0.24*abs(sin(t*TAU))
		if elapsed > 1.85 or abs(distance_m-d)>4:
			crossing = -1
	deer.visible = crossing >= 0
	var storm = distance_m >= Course.STORM
	var blend = smoothstep(Course.STORM-3,Course.STORM+2,distance_m)
	sky.background_color = Color("c8d8e1").lerp(Color("56697a"),blend)
	sky.fog_light_color = sky.background_color
	sky.fog_density = 0.045+blend*0.05
	ridge_material.set_shader_parameter("storm",blend)
	light.light_energy = 0.78-blend*0.55
	sky.ambient_light_energy = 0.72-blend*0.22
	rain.emitting = storm
	rain.visible = storm
	rain.position = focus+Vector3(-1.5,4,-2)
	rain.direction = Vector3(0.42+0.28*sin(time*1.8),-1,0).normalized()
