extends "res://map_world.gd"

var lens = Camera3D.new()
var mark = Label.new()
var automatic = false

func _ready():
	build_map()
	lens.environment = sky
	lens.fov = 68
	lens.far = 24
	add_child(lens)
	mark.position = Vector2(22,18)
	mark.add_theme_font_size_override("font_size",20)
	mark.add_theme_constant_override("outline_size",7)
	mark.add_theme_color_override("font_outline_color",Color("1b2025"))
	add_child(mark)
	print("RockPath loaded with ",path.stones.size()," stones, ",path.steps.size()," steps")

func _unhandled_key_input(event):
	if not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_SPACE: automatic = not automatic
		KEY_1: distance_m = 0
		KEY_2: distance_m = Course.FOREST
		KEY_3: distance_m = Course.STORM
		KEY_END: distance_m = Course.FINISH

func _process(delta):
	time += delta
	path.update_motion(time)
	var travel = Input.get_axis("ui_down","ui_up")
	if travel != 0:
		automatic = false
	var previous = distance_m
	var speed = Course.SPACING if automatic else travel*2.1
	distance_m = clampf(distance_m + speed*delta,0,Course.FINISH)
	if distance_m >= Course.FINISH-0.00001:
		distance_m = Course.FINISH
		automatic = false
	var focus = Course.slope(Vector2(Course.center(distance_m),distance_m))
	update_events(delta,previous,focus)
	lens.position = focus + Vector3(0,1.55,0.65).rotated(Vector3.UP,-Course.heading(distance_m))
	var ahead = minf(distance_m+2.5,Course.FINISH)
	var finish_blend = smoothstep(Course.FINISH-3,Course.FINISH,distance_m)
	var target = Course.slope(Vector2(Course.center(ahead),ahead))+Vector3.UP*0.25
	lens.look_at(target + Vector3(0,1.25,-0.85)*finish_blend)
	mark.text = "%s   %.1f / %.1f m   %s\n↑ ↓ 이동    Space 자동 진행/정지    1 2 3 구간 이동    End 도착" % [
		["01  돌계단","02  고라니 숲길","03  비바람"][Course.section(distance_m)],
		distance_m,Course.FINISH,"고라니 출현!" if deer.visible else ("자동 진행" if automatic else "")]
