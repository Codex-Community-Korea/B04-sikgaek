extends Node3D

const Course = preload("res://route.gd")
const GOLD = Color("ffcb79")
const WHITE = Color("fff7e7")

const DURATION := 1.65
const PERIOD := 0.64
const SPEED := 2.05
var lens := Camera3D.new()
var layer := CanvasLayer.new()
var panel := Control.new()
var action := Button.new()
var heading := Label.new()
var tag := Label.new()
var records := Control.new()
var clock := Label.new()
var falls := Label.new()
var font := SystemFont.new()
var finish_at := Course.slope(Vector2(Course.center(Course.FINISH),Course.FINISH))
var fill := DirectionalLight3D.new()
var runner_start := Vector3.ZERO
var entered := false
var shade := TextureRect.new()

func _ready():
	add_child(lens)
	lens.environment = get_parent().sky
	add_child(fill)
	fill.rotation_degrees = Vector3(-38,156,0)
	fill.light_color = Color("ffebcd")
	fill.light_energy = 0.44
	fill.hide()
	layer.layer = 12
	add_child(layer)
	layer.hide()
	layer.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var fade := GradientTexture2D.new()
	fade.gradient = Gradient.new()
	fade.gradient.offsets = PackedFloat32Array([0,0.32,0.57,0.78,1])
	fade.gradient.colors = PackedColorArray([Color("0b252400"),Color("0b252400"),Color("0b252492"),Color("0a2222ed"),Color("091f20fa")])
	shade.texture = fade
	layer.add_child(panel)
	panel.size = Vector2(400,460)
	font.font_names = PackedStringArray(["Malgun Gothic","Noto Sans CJK KR"])
	font.font_weight = 700
	place_label(panel,tag,0,25,400,36,17,GOLD)
	place_label(panel,heading,0,60,400,116,74,WHITE)
	panel.add_child(records)
	records.position = Vector2(0,198)
	records.size = Vector2(400,116)
	for i in 2:
		var caption := Label.new()
		place_label(records,caption,i*200,6,200,30,17,Color("b6cebf"))
		caption.text = ["걸린 시간","넘어진 횟수"][i]
		place_label(records,[clock,falls][i],i*200,36,200,68,38,WHITE)
	records.draw.connect(func():
		records.draw_line(Vector2(200,14),Vector2(200,97),Color("ffcb7966"),1.5))
	panel.draw.connect(func():
		for x in [24,300]:
			panel.draw_line(Vector2(x,43),Vector2(x+76,43),Color("ffcb7988"),1.5)
		panel.draw_polyline(PackedVector2Array([Vector2(176,13),Vector2(190,0),Vector2(203,13),Vector2(215,4),Vector2(225,13)]),GOLD,2.5,true))
	action.text = "메인 화면으로"
	action.disabled = true
	action.focus_mode = Control.FOCUS_NONE
	panel.add_child(action)
	action.position = Vector2(45,344)
	action.size = Vector2(310,58)
	action.add_theme_font_override("font",font)
	action.add_theme_font_size_override("font_size",21)
	action.add_theme_color_override("font_disabled_color",Color("b5bdbb"))
	var muted := StyleBoxFlat.new()
	muted.bg_color = Color("78938a42")
	muted.set_corner_radius_all(7)
	action.add_theme_stylebox_override("disabled",muted)
	var restart := Label.new()
	place_label(panel,restart,0,408,400,40,16,WHITE)
	restart.text = "R  다시 걷기"
	get_viewport().size_changed.connect(layout)
	layout()

func layout():
	var size := get_viewport().get_visible_rect().size
	var scale_by := minf(size.x/1000.0,size.y/590.0)
	panel.scale = Vector2.ONE*scale_by
	panel.position = (size*Vector2(0.765,0.51)-panel.size*scale_by*0.5).round()
	if lens.current:
		frame_camera()

func place_label(parent: Control,item: Label,x: int,y: int,w: int,h: int,pt: int,ink: Color):
	parent.add_child(item)
	item.position = Vector2(x,y)
	item.size = Vector2(w,h)
	item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	item.add_theme_font_override("font",font)
	item.add_theme_font_size_override("font_size",pt)
	item.add_theme_color_override("font_color",ink)

func show_result(summary: Dictionary):
	tag.text = "하 산   완 료"
	heading.text = "클리어!"
	var elapsed := int(summary.elapsed_seconds)
	clock.text = "%02d:%02d" % [elapsed/60,elapsed%60]
	falls.text = "%d회" % summary.falls
	layer.show()
	panel.modulate.a = 0
	create_tween().tween_property(panel,"modulate:a",1.0,0.24)

func stop():
	entered = false
	layer.hide()
	fill.hide()
	action.release_focus()

var target := Vector3.ZERO
var offset := Vector3.ZERO

func frame_camera():
	var size := get_viewport().get_visible_rect().size
	var aspect := size.x/maxf(1.0,size.y)
	lens.position = target+offset*maxf(1.0,1.55/aspect)
	lens.look_at(target)
	# Pan toward the free space on the right without moving off the runner's right side.
	lens.rotate_object_local(Vector3.UP,-atan(0.36*tan(deg_to_rad(lens.fov*0.5))*aspect))

# Animate the actual rig independently of the last two recorded contacts.
func celebrate(player, seconds: float, delta: float):
	var rig = player.rig
	if not entered:
		entered = true
		runner_start = (player.feet[0]+player.feet[1])*0.5
		rig.reset_pose()
		rig.sole_yaws = [0.0,0.0] as Array[float]
		lens.make_current()
		fill.show()
	var t := minf(seconds,DURATION)
	var blend := smoothstep(0,0.23,t)
	var path_start := finish_at+Vector3.UP*Course.PAVING_TOP
	path_start.z = minf(path_start.z,runner_start.z)
	var origin := runner_start.lerp(path_start,blend)+Vector3.FORWARD*SPEED*t
	var cycle := t/PERIOD+0.5
	var stride := Vector2.ZERO
	var shoes: Array[Vector3] = []
	for i in 2:
		var u := fposmod(cycle+i*0.5,1.0)
		# Planted shoes travel backwards at ground speed, then swing clear.
		var swing := clampf((u-0.36)/0.64,0.0,1.0)
		var z := SPEED*PERIOD*(minf(u,0.36)-0.18)
		var y := 0.0
		if u>0.36:
			z += 0.105*sin(TAU*swing)-SPEED*PERIOD*0.36*smoothstep(0.12,0.91,swing)
			y = sin(PI*swing)*(0.28+0.13*cos(PI*swing))
		var shoe := origin+Vector3((i*2-1)*0.108,y,z)
		shoes.append(player.feet[i].lerp(shoe,blend))
		stride[i] = swing*blend
	var bob := -0.048*cos(2.0*TAU*(cycle-0.18))
	var hips := origin+Vector3(0.025*sin(TAU*cycle),0.916+bob,0)
	rig.victory = smoothstep(0.04,0.48,t)
	rig.pose(player.pelvis.lerp(hips,blend),shoes,Basis.IDENTITY,delta,stride,0.0)
	var zoom := smoothstep(0,1.40,t)
	target = origin+Vector3.UP*lerpf(1.89,1.02,zoom)
	offset = Vector3(1.35,0.1,-5.65).lerp(Vector3(1.93,0.14,-2.94),zoom)
	lens.fov = lerpf(51.0,46.0,zoom)
	frame_camera()
