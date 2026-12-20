extends Node

const Course = preload("res://route.gd")
const STAGE_M := [21.9,43.3,77.6,101.5,Course.FINISH-Course.SPACING]
const STAGE_KEYS := [KEY_1,KEY_2,KEY_3,KEY_4,KEY_5]
const STAGE_KEYPAD := [KEY_KP_1,KEY_KP_2,KEY_KP_3,KEY_KP_4,KEY_KP_5]
const STAGE_FUNCTIONS := [KEY_F1,KEY_F2,KEY_F3,KEY_F4,KEY_F5]
const STAGE_NAMES := ["1 · 좁은 길", "2 · 고라니", "3 · 소나기·돌풍", "4 · 돌계단", "5 · 하산문"]
var last_stage := -1


var hiker
var walker
var scene_root
var panel: CanvasLayer
var launch: Button
var previous_mouse := Input.MOUSE_MODE_CAPTURED
var previous_pause := false

# Optional operating-system launch route used only for filming; keeps normal title intact.
static func requested_filming_stage(args: PackedStringArray) -> int:
	for i in args.size():
		var value := ""
		if args[i].begins_with("--filming-stage="):
			value=args[i].trim_prefix("--filming-stage=")
		elif args[i]=="--filming-stage" and i+1<args.size():
			value=args[i+1]
		if value in ["1","2","3","4","5"]:
			return int(value)-1
	return -1

func stage_after_spawn(stage: int) -> void:
	for tick in 36:
		await get_tree().physics_frame
		if not is_instance_valid(walker):
			return
		if walker.initialized:
			prepare_stage(stage)
			return

func stage_pressed(event: InputEventKey) -> int:
	if event.alt_pressed or event.meta_pressed:
		return -1
	var ctrl := event.ctrl_pressed or Input.is_physical_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_CTRL)
	for candidate in [event.physical_keycode,event.keycode,event.key_label]:
		if ctrl:
			var stage: int = STAGE_KEYS.find(candidate)
			if stage<0:
				stage=STAGE_KEYPAD.find(candidate)
			if stage>=0:
				return stage
		elif not event.shift_pressed:
			var function_stage: int = STAGE_FUNCTIONS.find(candidate)
			if function_stage>=0:
				return function_stage
	return -1

func setup(owner_hiker, player):
	hiker = owner_hiker
	walker = player
	scene_root = player.get_parent()
	process_mode = Node.PROCESS_MODE_ALWAYS
	panel = CanvasLayer.new()
	panel.layer = 12
	add_child(panel)
	var overlay := Control.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	launch = Button.new()
	launch.text = "뒤쪽 등산객 부르기"
	launch.focus_mode = Control.FOCUS_NONE
	overlay.add_child(launch)
	launch.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	launch.offset_left = -250
	launch.offset_right = -18
	launch.offset_top = 98
	launch.offset_bottom = 136
	launch.pressed.connect(prepare)
	for i in STAGE_NAMES.size():
		var button := Button.new()
		button.text = STAGE_NAMES[i] + "  (Ctrl+" + str(i+1) + ")"
		button.focus_mode = Control.FOCUS_NONE
		overlay.add_child(button)
		button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		button.offset_left = -250
		button.offset_right = -18
		button.offset_top = 146.0 + i*39.0
		button.offset_bottom = 182.0 + i*39.0
		button.pressed.connect(prepare_stage.bind(i))
	panel.hide()
	var film := requested_filming_stage(OS.get_cmdline_user_args())
	if film>=0:
		stage_after_spawn.call_deferred(film)
	elif "--playtest" in OS.get_cmdline_user_args():
		_open_after_spawn.call_deferred()

func _open_after_spawn() -> void:
	# Keep the debug overlay from pausing the scene with its initial camera at the origin.
	for tick in 36:
		await get_tree().physics_frame
		if not is_instance_valid(walker):
			return
		if walker.initialized:
			await get_tree().physics_frame
			if is_instance_valid(walker) and not get_tree().paused:
				scene_root.intro = 0.0
				open_menu()
				print("Courtesy playtest initialized camera and paused: ", panel.visible)
			return

func open_menu():
	if panel.visible or scene_root.tour.active:
		return
	previous_mouse = Input.mouse_mode
	previous_pause = get_tree().paused
	if scene_root.rear_monitor:
		scene_root.rear_monitor.reset()
	get_tree().paused = true
	if DisplayServer.get_name()!="headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	panel.show()

func close_menu():
	if not panel.visible:
		return
	panel.hide()
	get_tree().paused = previous_pause
	if DisplayServer.get_name()!="headless":
		Input.mouse_mode = previous_mouse

func _input(event):
	if not panel or not (event is InputEventKey and event.pressed and not event.echo):
		return
	if scene_root.ui_managed_escape and get_tree().paused and not panel.visible:
		return
	var key: Key = event.physical_keycode if event.physical_keycode else event.keycode
	var stage := stage_pressed(event)
	if stage>=0 and not scene_root.tour.active:
		get_viewport().set_input_as_handled()
		prepare_stage.call_deferred(stage)
		return
	if key==KEY_R:
		last_stage = -1
	if panel.visible and key in [KEY_ESCAPE,KEY_R]:
		close_menu()
		if key==KEY_ESCAPE:
			get_viewport().set_input_as_handled()
	elif key==KEY_F7 and not scene_root.tour.active:
		get_viewport().set_input_as_handled()
		if event.shift_pressed:
			call_deferred("prepare")
		elif panel.visible:
			close_menu()
		else:
			open_menu()

func prepare_stage(stage: int):
	close_menu()
	var route = hiker.route
	var toward: float = STAGE_M[stage]
	var candidates: Array[Vector2] = []
	for n in range(2,route.steps.size()-1):
		var stone = route.stones[route.steps[n-1]]
		if absf(stone.point.y-toward)<=2.0:
			candidates.append(Vector2(absf(stone.point.y-toward), n))
	candidates.sort_custom(func(a,b): return a.x < b.x)
	for candidate in candidates:
		var n := int(candidate.y)
		var held: Dictionary = hiker.stone_contact(route.steps[n-2],walker)
		var support: Dictionary = hiker.stone_contact(route.steps[n-1],walker)
		var aim_hit: Dictionary = hiker.stone_contact(route.steps[n],walker)
		if not held.get("supported",false) or not support.get("supported",false) or not aim_hit.get("supported",false):
			continue
		var moving := 0 if n%2 else 1
		var facing := Basis(Vector3.UP,walker.route_yaw(-support.position.z))
		var offset: Vector3 = facing.inverse()*(aim_hit.position-support.position)
		var width := offset.x*(moving*2-1)
		if offset.length()>walker.MAX_SPAN or offset.y < -0.42 or offset.y>0.235 or offset.z>0.40 or width< -0.22 or (width<0.16 and absf(offset.z)<0.31):
			continue
		stage_pose(held,support,aim_hit,moving)
		last_stage = stage
		if STAGE_KEYS[stage]==KEY_5:
			scene_root.intro = 1.25
		var stage_cues = scene_root.get_node_or_null("HUD/StageCues")
		if stage_cues != null and stage_cues.has_method("preview_stage"):
			stage_cues.preview_stage(stage)
		print("Test stage ",stage+1," staged at ",scene_root.distance_m,"m. Next foot: ","Q" if moving==0 else "E")
		return
	push_warning("No supported two-foot stance for stage "+str(stage+1)+". Returning to normal play.")

func prepare():
	close_menu()
	hiker.request_group()

func stage_pose(held: Dictionary,support: Dictionary,aim_hit: Dictionary,moving: int):
	walker.reset()
	scene_root.stage_hazards.clear()
	walker.wind_pressure = 0.0
	scene_root.crossing = -1
	scene_root.elapsed = 0.0
	scene_root.deer.hide()
	walker.complete = false
	walker.looking = false
	walker.gaze = Vector2.ZERO
	walker.next = moving
	walker.contacts.assign([held, support] if moving==0 else [support, held])
	walker.feet.assign([walker.contacts[0].position,walker.contacts[1].position])
	walker.rig.soles.assign([walker.contacts[0].normal,walker.contacts[1].normal])
	walker.rig.sole_yaws.assign([float(walker.contacts[0].yaw),float(walker.contacts[1].yaw)])
	walker.body_yaw = walker.route_yaw(-support.position.z)
	walker.facing = Basis(Vector3.UP,walker.body_yaw)
	walker.rear_orbit.x = walker.body_yaw
	var midpoint: Vector3 = (walker.feet[0]+walker.feet[1])*0.5
	walker.floor_height = midpoint.y
	walker.pelvis = walker.fit(midpoint+Vector3.UP*0.91)
	walker.eyes.global_transform = Transform3D(walker.facing*Basis(Vector3.RIGHT,-deg_to_rad(walker.look_down_degrees)),walker._eye_target())
	walker.initialized = true
	scene_root.camera_blend = 0.0
	scene_root.rear_selected = false
	walker.eyes.make_current()
	scene_root.intro = 0.0
	scene_root.distance_m = -walker.pelvis.z
	walker.aim = Vector2.ZERO
	walker.last_aim = Vector2.ZERO
	walker.need_target = false
	walker.opening_aim_available = false
	walker.cursor_world = aim_hit.position
	walker.preview = aim_hit
	walker.show_current_marker()
	hiker.reset()
	if DisplayServer.get_name()!="headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
