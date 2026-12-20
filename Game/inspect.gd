extends Node3D

const Course = preload("res://route.gd")
var path = Course.new()
var lens = Camera3D.new()
var mark = Label.new()
var distance_m = 0.0
var time = 0.0

func _ready():
	path.build(self)
	var earth = MeshInstance3D.new()
	var base = PlaneMesh.new()
	base.size = Vector2(42,64)
	var dirt = StandardMaterial3D.new()
	dirt.albedo_texture = preload("res://textures/forest_floor_diff_1k.jpg")
	dirt.albedo_color = Color("716258")
	dirt.uv1_scale = Vector3(25,38,1)
	base.material = dirt
	earth.mesh = base
	earth.rotation.x = -atan(0.31)
	earth.position = Course.slope(Vector2(0,11))+Vector3.DOWN*0.129
	add_child(earth)
	var light = DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-34,-58,0)
	light.light_color = Color("ffe5c9")
	light.light_energy = 0.78
	light.shadow_enabled = true
	light.directional_shadow_max_distance = 12.0
	add_child(light)
	var sky = Environment.new()
	sky.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_color = Color("d8e0ff")
	sky.ambient_light_energy = 0.72
	lens.environment = sky
	lens.fov = 55
	add_child(lens)
	mark.position = Vector2(22,18)
	mark.add_theme_font_size_override("font_size",20)
	mark.add_theme_constant_override("outline_size",7)
	mark.add_theme_color_override("font_outline_color",Color("1b2025"))
	add_child(mark)
	print("RockPath loaded with ",path.stones.size()," stones, ",path.steps.size()," steps")

func _process(delta):
	time += delta
	path.update_motion(time)
	var travel = Input.get_axis("ui_down","ui_up")
	distance_m = clampf(distance_m + travel*delta*2.1,0.0,Course.COUNT*Course.SPACING)
	var focus = Course.slope(Vector2(Course.center(distance_m),distance_m))
	lens.position = focus + Vector3(0,1.48,0.7).rotated(Vector3.UP,-Course.heading(distance_m))
	lens.look_at(focus)
	mark.text = "돌길  %.1f m    /    ↑ ↓ 이동" % distance_m
