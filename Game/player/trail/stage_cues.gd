extends PanelContainer

# Guidance appears only at the first approach or while a real hazard is active.
const Course = preload("res://route.gd")
const ENTRY_METERS := [Course.NARROW_START - 0.45, Course.FOREST, Course.STORM, Course.STAIRS]
const ENTRY_CUES := [
	"좁은 길 · 넓은 곳에서 비켜주기",
	"숲길 · 고라니가 지나가면 잠깐 멈추기",
	"비바람 · 몸이 밀리는 반대쪽으로 버티기",
	"돌계단 · 발바닥 절반 이상 올려 딛기",
]
const WARM := Color("ffdbab")
const COOL := Color("c2e8f2")
var scene_root: Node
var label: Label
var entry_seen: Array[bool] = [false, false, false, false]
var hint_time := 0.0
var entry_tip := ""
var last_distance := 0.0
var captions_enabled := "--caption-hazards" in OS.get_cmdline_user_args()
var edge: ColorRect
var edge_material := ShaderMaterial.new()
var edge_mode := 0
var edge_side := 0
var edge_opacity := 0.0
var animal_index := -2
var animal_shown := 0.0
var recent_species := -1

func _ready():
	scene_root = get_parent().get_parent()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var background := StyleBoxFlat.new()
	background.bg_color = Color(0.06, 0.10, 0.12, 0.85)
	background.border_color = Color(0.55, 0.64, 0.62, 0.45)
	background.set_border_width_all(1)
	background.set_corner_radius_all(5)
	background.content_margin_left = 13.0
	background.content_margin_right = 13.0
	background.content_margin_top = 6.0
	background.content_margin_bottom = 6.0
	add_theme_stylebox_override("panel", background)
	label = Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Malgun Gothic", "Noto Sans CJK KR"])
	font.font_weight = 600
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", 15)
	add_child(label)
	setup_edge()
	var counter = preload("res://player/trail/back_counter_overlay.gd").new()
	counter.setup(scene_root)
	get_parent().add_child.call_deferred(counter)
	hide()

# Reuse the same briefing when explicit developer checkpoints skip an entry.
func preview_stage(index: int):
	if index < 0 or index >= ENTRY_CUES.size():
		return
	entry_seen[index] = true
	animal_index = -2
	animal_shown = 0.0
	entry_tip = ENTRY_CUES[index]
	hint_time = 3.2
func _process(delta: float):
	var player = scene_root.get_node("Player")
	if not player.initialized or scene_root.intro > 0.0 or scene_root.tour.active or player.complete or player.looking or player.stumble:
		render_edge(0,0,0,0,delta,true)
		hide()
		return
	var d: float = scene_root.distance_m
	if d < 1.0 and last_distance > 2.0:
		entry_seen.fill(false)
		hint_time = 0.0
		entry_tip = ""
		animal_index = -2
		animal_shown = 0.0
	last_distance = d
	for i in ENTRY_METERS.size():
		var at: float = ENTRY_METERS[i]
		if not entry_seen[i] and d >= at:
			entry_seen[i] = true
			if d < at + 2.0:
				entry_tip = ENTRY_CUES[i]
				hint_time = 3.2
	hint_time = maxf(0.0, hint_time - delta)
	var text := entry_tip if hint_time > 0.0 else ""
	var tint := Color("edf0df")
	var cue_side := 0
	var effect := 0
	var cue_species := -1
	var incoming_side := 0
	var contact := 0.0
	var gust_sweep := 0.0
	var events = scene_root.get("stage_hazards")
	if events != null and is_instance_valid(events):
		var gust_phase = events.get("gust_phase")
		var wildlife_phase = events.get("wildlife_phase")
		var actual_species = events.get("wildlife_species")
		if wildlife_phase in [1,2]:
			cue_species = int(actual_species) if actual_species!=null and int(actual_species)>=0 else Course.DEER
			recent_species = cue_species
		if gust_phase>0:
			var onset := clampf(float(events.get("gust_age"))/0.83,0.0,1.0)
			gust_sweep = smoothstep(0.0,1.0,onset)
		if gust_phase == 1:
			text = "옆바람이 불어옵니다"
			tint = COOL
			effect = 2
			incoming_side = -int(events.get("gust_side"))
		elif gust_phase == 2:
			var side = events.get("gust_side")
			text = "왼쪽으로 밀려요 · 오른쪽으로 버티기" if side == -1 else "오른쪽으로 밀려요 · 왼쪽으로 버티기"
			tint = COOL
			effect = 2
			incoming_side = -int(side)
			contact = absf(float(events.get("pressure")))
			gust_sweep = lerpf(0.44,1.0,contact)
		elif wildlife_phase in [1,2]:
			var entry = events.get("wildlife_side")
			if entry == -1 or entry == 1:
				cue_side = int(entry)
				var source = events.get("wildlife_origin")
				var camera := get_viewport().get_camera_3d()
				if source is Vector3 and source.is_finite() and camera != null:
					var lateral := camera.global_basis.x.dot(source - camera.global_position)
					if absf(lateral)>0.20:
						cue_side = int(signf(lateral))
				var source_name := "왼쪽 덤불" if cue_side<0 else "오른쪽 덤불"
				var animal_tip := "뱀이 보여요" if cue_species==Course.SNAKE else ("멧돼지가 보여요" if cue_species==Course.BOAR else "고라니가 보여요")
				text = "‹  %s · %s" % [source_name,animal_tip] if cue_side<0 else "%s · %s  ›" % [source_name,animal_tip]
			else:
				text = "뱀이 보여요" if cue_species==Course.SNAKE else ("멧돼지가 보여요" if cue_species==Course.BOAR else "덤불에서 고라니가 나와요")
			tint = WARM
			effect = 1
			incoming_side = cue_side
			if wildlife_phase==2:
				text = "뱀이 가장자리 돌에 있어요" if cue_species==Course.SNAKE else ("멧돼지가 가운데를 건너는 중" if cue_species==Course.BOAR else "고라니가 건너는 중 · 잠깐 멈추기")
				cue_side = 0
				var animal = events.get("wildlife_point")
				if animal is Vector3 and animal.is_finite():
					var path_mid := Course.center(-animal.z)
					contact = 1.0-smoothstep(0.25,1.30,absf(animal.x-path_mid))
	var animal_peak := 0.0
	var static_view: bool = player.camera_roll<=0.02
	if effect==1:
		var current_event: int = scene_root.crossing
		if current_event!=animal_index:
			animal_index=current_event
			animal_shown=0.0
		animal_shown+=delta
		if not static_view:
			# One steady entry crest, never retriggered by lingering or the animation.
			animal_peak=smoothstep(0.0,0.11,animal_shown)*(1.0-smoothstep(0.23,0.60,animal_shown))
	var peak := 0.99 if effect==1 else 0.88
	# Use the actual swept contact sign, not the warning or a timer.
	if player.wildlife_recoil_age>0.0 and player.wildlife_recoil_side!=0.0:
		var incoming := -int(player.wildlife_recoil_side)
		if effect==1 and incoming_side!=0:
			incoming = incoming_side
		else:
			var eye := get_viewport().get_camera_3d()
			if eye != null:
				var apparent: float = eye.global_basis.x.dot(player.facing.x * float(incoming))
				if absf(apparent)>0.20:
					incoming = int(signf(apparent))
		incoming_side = incoming
		effect = 3
		var age: float = player.DEER_RECOIL_SECONDS-player.wildlife_recoil_age
		contact = smoothstep(0.0,0.055,age)*(1.0-smoothstep(0.115,0.47,age))
		if static_view:
			contact *= 0.56
		peak = maxf(peak,0.84+contact*0.16)
		if cue_species<0:
			cue_species=recent_species
		text = "멧돼지와 스쳤어요" if cue_species==Course.BOAR else ("고라니와 스쳤어요" if cue_species==Course.DEER else "동물과 스쳤어요")
		tint = WARM
	render_edge(effect,incoming_side,peak,contact,delta,static_view)
	edge_material.set_shader_parameter("species",cue_species)
	edge_material.set_shader_parameter("accent",animal_peak)
	edge_material.set_shader_parameter("sweep",0.0 if static_view else gust_sweep)
	if not captions_enabled or text.is_empty():
		hide()
		return
	if label.text != text:
		label.text = text
		label.add_theme_color_override("font_color", tint)
		reset_size()
	# Bias the calm warning to its entry side, above the player and monitor.
	# Keep the same caption while waiting rather than repeatedly flashing.
	var available_width := get_viewport_rect().size.x
	var horizontal := 0.38 if cue_side < 0 else (0.62 if cue_side > 0 else 0.5)
	var x := clampf(floorf(available_width * horizontal - size.x * 0.5), 12.0, maxf(12.0,available_width-size.x-12.0))
	position = Vector2(x, 105.0)
	show()

func setup_edge():
	edge = ColorRect.new()
	edge.name = "DirectionalTrailNotice"
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	edge.material = edge_material
	edge_material.shader = preload("res://player/trail/stage_edge.gdshader")
	edge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	edge.hide()
	get_parent().add_child.call_deferred(edge)

func render_edge(mode: int, side: int, target: float, contact: float, delta: float, static_view: bool):
	edge_mode = mode
	edge_side = side
	if mode==0:
		edge_opacity = 0.0
	else:
		edge_opacity = target if static_view else move_toward(edge_opacity,target,delta*5.0)
	if not is_instance_valid(edge):
		return
	edge.visible = mode!=0 and side!=0 and edge_opacity>0.01
	edge_material.set_shader_parameter("mode",mode)
	edge_material.set_shader_parameter("side",float(side))
	edge_material.set_shader_parameter("opacity",edge_opacity)
	edge_material.set_shader_parameter("contact",contact)
