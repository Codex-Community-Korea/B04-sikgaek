extends "res://map_world.gd"

var started := -1.0
var finish := -1.0
signal run_finished(summary: Dictionary)
signal restart_requested
const ENDING_PAUSE_S := 1.65
var _ending_summary: Dictionary = {}
var _ending_wait := 0.0
var _ending_announced := false
var _ending_custom_ui := false
var _ending_mouse_released := false
var _ending_falls := 0
var _ending_last_stumble := false
var _ending_started_distance := 0.0
var intro := 0.0
var cursor := Control.new()
var flash := 0.0
var contact_point := Vector3.ZERO
var opening_feedback := 0.0
var fade := 0.0
const Flyover = preload("res://player/trail/route_flyover.gd")
var tour = Flyover.new()
var checkpoints := Label.new()
var progress_line := Control.new()
var hud_distance_m := 0.0
var hud_is_tour := false
var stage_hazards = preload("res://player/trail/stage_hazards.gd").new()
var cinematic := Camera3D.new()
const RearMonitor = preload("res://player/trail/rear_monitor.gd")
var rear_monitor = RearMonitor.new()
const VIEW_SETTINGS := "user://view_preferences.cfg"
var automatic_rear := true
var camera_blend := 0.0
var skid_roll := 0.0
var rear_selected := false
var slip_path: Array[Vector3] = []
var slip_linger := 0.0
var courtesy = preload("res://player/trail/yield_hiker.gd").new()
@onready var player = $Player

func _ready():
	build_map()
	build_shoulder_stones()
	player.eyes.environment = sky
	$Rear.environment = sky
	cinematic.environment = sky
	add_child(cinematic)
	player.eyes.make_current()
	player.route = path
	add_child(stage_hazards)
	add_child(courtesy)
	courtesy.setup(path,player)
	var soundscape = preload("res://player/trail/trail_audio_mix.gd").new()
	soundscape.name = "TrailAudioMix"
	add_child(soundscape)
	player.foot_landed.connect(landing)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		intro = 2.5
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Malgun Gothic","Noto Sans CJK KR"])
	font.font_weight = 600
	$HUD/Hint.add_theme_font_override("font",font)
	$HUD/Hint.add_theme_constant_override("line_spacing",6)
	tour.environment = sky
	tour.fov = 68
	tour.far = 130.0
	add_child(tour)
	checkpoints.add_theme_font_override("font",font)
	checkpoints.add_theme_font_size_override("font_size",17)
	checkpoints.add_theme_constant_override("outline_size",5)
	checkpoints.add_theme_color_override("font_outline_color",Color(0.02,0.04,0.04,0.88))
	checkpoints.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	checkpoints.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$HUD.add_child(checkpoints)
	checkpoints.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	checkpoints.offset_right = -22.0
	checkpoints.offset_left = -294.0
	checkpoints.offset_top = 19.0
	checkpoints.offset_bottom = 70.0
	progress_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$HUD.add_child(progress_line)
	progress_line.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	progress_line.offset_left = -266.0
	progress_line.offset_right = -23.0
	progress_line.offset_top = 76.0
	progress_line.offset_bottom = 95.0
	progress_line.draw.connect(draw_progress)
	update_checkpoints(0.0,false)
	cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$HUD.add_child(cursor)
	cursor.draw.connect(draw_cursor)
	rear_monitor.setup($HUD,get_viewport(),font,sky)
	var prefs := ConfigFile.new()
	if prefs.load(VIEW_SETTINGS)==OK:
		automatic_rear=bool(prefs.get_value("camera","automatic_rear",true))
	player.stable_camera=not automatic_rear
	if "--rear" in OS.get_cmdline_user_args():
		rear_selected = true
		$Rear.make_current()
	if "--verify" in OS.get_cmdline_user_args():
		call_deferred("verify")
	elif "--tour" in OS.get_cmdline_user_args():
		call_deferred("auto_tour")

func auto_tour():
	for tick in 5:
		await get_tree().physics_frame
	intro = 0.0
	toggle_tour()

func update_checkpoints(meters: float, viewing: bool):
	hud_distance_m = clampf(meters,0.0,Course.FINISH)
	hud_is_tour = viewing
	var section := 4 if hud_distance_m>=Course.FINISH else (3 if hud_distance_m>=float(Flyover.BOUNDARIES[3]) else Course.section(hud_distance_m))
	var heading := "경로 보기" if viewing else "현재"
	var stage := "완주" if section==4 else "%d/4 · %s" % [section+1,Flyover.SECTIONS[section]]
	checkpoints.text = "%s  %.1f / %.1f m\n%s" % [heading,hud_distance_m,Course.FINISH,stage]
	progress_line.queue_redraw()

func draw_progress():
	var left := 6.0
	var width := progress_line.size.x-12.0
	var height := 8.0
	var baseline := Vector2(left,height)
	var end := Vector2(left+width,height)
	var accent := Color("afcbd3") if hud_is_tour else Color("f3e6b7")
	var x := left+width*hud_distance_m/Course.FINISH
	progress_line.draw_line(baseline,end,Color(0.04,0.06,0.07,0.82),5.0,true)
	progress_line.draw_line(baseline,end,Color(0.82,0.84,0.83,0.52),1.4,true)
	progress_line.draw_line(baseline,Vector2(x,height),accent,2.4,true)
	for stop_meters in Flyover.BOUNDARIES:
		var stop := Vector2(left+width*float(stop_meters)/Course.FINISH,height)
		progress_line.draw_circle(stop,3.4,Color(0.08,0.11,0.13,0.96))
		progress_line.draw_circle(stop,1.8,accent if float(stop_meters)<=hud_distance_m else Color("b8c5c7"))
	var current := Vector2(x,height)
	progress_line.draw_circle(current,5.3,Color("18252c"))
	progress_line.draw_circle(current,3.5,accent)

func toggle_tour():
	if tour.active:
		tour.close()
		courtesy.set_survey(false)
		player.process_mode = Node.PROCESS_MODE_INHERIT
		player.show_current_marker()
		update_checkpoints(distance_m,false)
		return
	if not player.initialized or player.phase!=player.Phase.READY or player.holding or player.return_time>0 or player.looking or player.skid!=0 or camera_blend>0.0:
		return
	tour.start(distance_m,gameplay_camera(),self)
	courtesy.set_survey(true)
	player.left = false
	player.right = false
	player.rig.marker.hide()
	player.process_mode = Node.PROCESS_MODE_DISABLED

func build_shoulder_stones():
	# Granite V4 is decorative. Clickable footholds retain the exact Map triangle mesh.
	var kit = preload("res://assets/granite_v4/kit.gd").new()
	for i in 11:
		var meters := 7.0+i*10.1
		var side := 1 if i%2==0 else -1
		var p := Vector2(Course.center(meters)+side*(2.50+float(i%3)*0.22),meters)
		var stone: MeshInstance3D = kit.make_stone(i,2 if meters>=Course.STORM else 0,Vector2(0.64,0.51),0.36*i)
		stone.position += Course.slope(p)+Vector3.UP*0.035
		add_child(stone)

func landing(_foot,point,_normal,_supported):
	contact_point = point
	flash = 1.0
	if player.steps<=2 and player.skid==0:
		opening_feedback = 0.85

func draw_cursor():
	var screen := get_viewport().get_visible_rect()
	if fade > 0:
		cursor.draw_rect(screen,Color(0.035,0.021,0.015,fade))
	if tour.active or not player.initialized or player.looking or intro>0 or player.return_time>0:
		return
	var cam := get_viewport().get_camera_3d()
	draw_slip_trace(cam)
	if player.skid!=0:
		draw_slip_edge(screen)
		return
	if flash>0 and not cam.is_position_behind(contact_point):
		var light := Color("ffda95") if player.chain>=2 else Color("d2eddf")
		light.a = flash*0.78
		cursor.draw_arc(cam.unproject_position(contact_point),12+23*(1-flash),0,TAU,48,light,2,true)
	if player.phase==player.Phase.SWING or player.complete:
		return
	if cam.is_position_behind(player.cursor_world):
		return
	var at := cam.unproject_position(player.cursor_world)
	var valid: bool = player.preview_legal()
	if not valid:
		if preload("res://visual/stair_contact_cue.gd").render(cursor,cam,path,player.preview,at):
			pass
		elif player.preview_too_far():
			for side in [-1.0,1.0]:
				var bracket := at+Vector2(side*6.0,0.0)
				cursor.draw_line(bracket+Vector2(0,-3),bracket+Vector2(0,3),Color(0.86,0.87,0.85,0.66),1.4,true)
				cursor.draw_line(bracket+Vector2(-side*3,0),bracket,Color(0.86,0.87,0.85,0.66),1.4,true)
		else:
			for j in 3:
				var start := j*TAU/3.0
				cursor.draw_arc(at,6.0,start+0.18,start+1.20,10,Color(0.84,0.84,0.82,0.46),1.4,true)
	if player.holding or player.wet_time_left>0:
		# The bead falls toward the loaded side. The open arc shrinks with fatigue.
		var risk := maxf(player.fatigue,absf(player.sway))
		var tint := Color("deffe3").lerp(Color("ff593d"),smoothstep(0.32,0.83,risk))
		var radius := 43.0
		var center := (at+Vector2(0,4)).clamp(Vector2(45,0),screen.size-Vector2(45,56))
		var arc: float = 0.89*player.SAFE_RELEASE
		cursor.draw_arc(center,radius,PI/2-0.89,PI/2+0.89,36,Color(0,0,0,0.55),5,true)
		cursor.draw_arc(center,radius,PI/2-arc,PI/2+arc,36,tint,2,true)
		cursor.draw_arc(center,radius+5,PI/2-0.89,PI/2+0.89-1.78*player.fatigue,36,tint,1.5,true)
		var bead := center+Vector2.DOWN.rotated(-player.sway*0.89)*radius
		cursor.draw_circle(bead,6,Color(0,0,0,0.66))
		cursor.draw_circle(bead,4.5,tint)

func _process(delta):
	cursor.queue_redraw()
	var monitoring: bool = automatic_rear and player.initialized and not rear_selected and not player.looking and not tour.active and not player.complete and (not player.stumble or cinematic.current)
	if player.stumble and not cinematic.current and rear_monitor.visible:
		rear_monitor.reset()
	var want_rear := smoothstep(0.0,1.0,camera_blend)>=RearMonitor.MAIN_HANDOFF_AT
	var pending_cut := monitoring and want_rear!=cinematic.current
	rear_monitor.tick(delta,monitoring,$Rear,courtesy.nearby(),rain.emitting,player.camera_roll<=0.02,camera_blend,cinematic,pending_cut)
	if pending_cut and rear_monitor.cover_painted:
		# The previous frame is already fully opaque. Retain the identical
		# portrait buffer through the frame in which the underlying view changes.
		rear_monitor.hold_cover_through_cut()
		if want_rear:
			cinematic.make_current()
		else:
			gameplay_camera().make_current()
	elif not monitoring and not rear_selected and cinematic.current and not tour.active:
		gameplay_camera().make_current()

func _input(event):
	if intro>0 and (event is InputEventKey or event is InputEventMouseButton):
		intro = 0
	if event is InputEventKey and event.pressed and not event.echo:
		var key: Key = event.physical_keycode if event.physical_keycode else event.keycode
		# F8 is the Godot editor's Stop shortcut in an embedded session.
		if key==KEY_T:
			toggle_tour()
			get_viewport().set_input_as_handled()
			return
		if tour.active:
			if key==KEY_ESCAPE:
				toggle_tour()
			get_viewport().set_input_as_handled()
			return
		match key:
			KEY_ESCAPE:
				get_tree().quit()
			KEY_P:
				set_automatic_rear(not automatic_rear)
				get_viewport().set_input_as_handled()
			KEY_V:
				if player.looking:
					return
				rear_selected = not rear_selected
				if camera_blend<=0.0:
					gameplay_camera().make_current()
			KEY_R:
				rear_monitor.reset()
				courtesy.reset()
				camera_blend = 0.0
				skid_roll = 0.0
				slip_linger = 0.0
				opening_feedback = 0.0
				slip_path.clear()
				gameplay_camera().make_current()
				clear_run_ending(true)
				started = -1.0
				finish = -1.0
				restart_requested.emit()

# Connect before play; late UI bindings can also read get_run_summary().
func use_custom_ending_ui() -> void:
	_ending_custom_ui = true
	if _ending_announced:
		show_ending_cursor()

func get_run_summary() -> Dictionary:
	return _ending_summary.duplicate(true)

# Use for a UI button. Normal R retains the walker's existing reset input.
func request_restart() -> void:
	if tour.active:
		toggle_tour()
	player.reset()
	rear_monitor.reset()
	stage_hazards.clear()
	courtesy.reset()
	clear_run_ending(true)
	camera_blend = 0.0
	skid_roll = 0.0
	slip_linger = 0.0
	opening_feedback = 0.0
	slip_path.clear()
	gameplay_camera().make_current()
	started = -1.0
	finish = -1.0
	restart_requested.emit()

func clear_run_ending(reset_falls: bool) -> void:
	_ending_summary = {}
	_ending_wait = 0.0
	_ending_announced = false
	if _ending_mouse_released and DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_ending_mouse_released = false
	if reset_falls:
		_ending_falls = 0
		_ending_last_stumble = false
		_ending_started_distance = 0.0

func show_ending_cursor() -> void:
	if _ending_custom_ui and DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_ending_mouse_released = true

func update_run_ending(delta: float) -> void:
	if not player.complete:
		if not _ending_summary.is_empty():
			# F7 staging or any external walker reset invalidates a prior result.
			clear_run_ending(true)
		if player.stumble and not _ending_last_stumble:
			_ending_falls += 1
		_ending_last_stumble = player.stumble
		return
	if _ending_summary.is_empty():
		finish = time
		player.rig.marker.hide()
		_ending_summary = {
			"distance_m": float(Course.FINISH),
			"elapsed_seconds": maxf(0.0,finish-started) if started>=0.0 else 0.0,
			"steps": int(player.steps),
			"falls": _ending_falls,
			"wildlife_contacts": int(stage_hazards.wildlife_contacts),
			"hikers_passed": int(courtesy.passed_count),
			"stable_camera": bool(player.stable_camera),
			"started_distance_m": _ending_started_distance,
			"debug_stage": _ending_started_distance>6.0 or "--verify" in OS.get_cmdline_user_args()
		}
	# Keep the actual current view; no automatic pan, shake, or movement.
	if not _ending_announced:
		_ending_wait += delta
		if _ending_wait>=ENDING_PAUSE_S:
			_ending_announced = true
			show_ending_cursor()
			run_finished.emit(get_run_summary())

func set_automatic_rear(enabled: bool) -> void:
	automatic_rear=enabled
	player.stable_camera=not enabled
	if not enabled:
		rear_monitor.reset()
		update_cinematic(0.0)
	var prefs:=ConfigFile.new()
	if prefs.load(VIEW_SETTINGS)!=OK:
		prefs.clear()
	prefs.set_value("camera","automatic_rear",automatic_rear)
	prefs.save(VIEW_SETTINGS)

func gameplay_camera() -> Camera3D:
	return $Rear if rear_selected else player.eyes

func update_slip_trace(delta: float):
	if player.skid == 0.0:
		slip_linger = maxf(0.0,slip_linger-delta)
		if slip_linger <= 0.0:
			slip_path.clear()
		return
	var boot: Vector3 = player.feet[player.moving]+Vector3.UP*0.008
	if slip_linger<0.29:
		slip_path.clear()
	slip_linger = 0.29
	if slip_path.is_empty() or slip_path.back().distance_to(boot)>0.004:
		slip_path.append(boot)
		if slip_path.size()>8:
			slip_path.pop_front()

func draw_slip_trace(cam: Camera3D):
	if slip_path.size()<2 or slip_linger<=0.0:
		return
	var warm := Color(0.91,0.80,0.64,slip_linger*2.2)
	for i in range(1,slip_path.size()):
		var p := slip_path[i-1]
		var q := slip_path[i]
		if cam.is_position_behind(p) or cam.is_position_behind(q):
			continue
		var a := cam.unproject_position(p)
		var b := cam.unproject_position(q)
		cursor.draw_line(a,b,Color(0.12,0.085,0.06,slip_linger*1.6),4.2,true)
		cursor.draw_line(a,b,warm,1.45,true)
		cursor.draw_circle(a+Vector2((i%3-1)*2.0,-1.0-float(i%2)),1.1,warm)

func draw_slip_edge(screen: Rect2):
	# Direction is indicated at the edge of the view, never over the target.
	var strength := clampf(absf(player.sway),0.0,1.0)*0.24
	for j in 7:
		var width := 2.25
		var x := j*width if player.skid<0 else screen.size.x-(j+1)*width
		var accent := Color(0.52,0.32,0.20,strength*(1.0-float(j)/7.0))
		cursor.draw_rect(Rect2(x,screen.size.y*0.22,width,screen.size.y*0.55),accent)


func horizon_roll(cam: Camera3D) -> float:
	var unit := cam.global_basis.orthonormalized()
	return rad_to_deg(atan2(unit.x.y,unit.y.y))

func update_cinematic(delta: float) -> void:
	var base := gameplay_camera()
	# Presentation never becomes the camera used for the foot aiming ray.
	if not automatic_rear or player.camera_roll <= 0.02 or player.looking:
		camera_blend = 0.0
		skid_roll = 0.0
		if cinematic.current:
			base.make_current()
		return
	var active: bool = (player.stumble and rear_selected) or (not player.stumble and player.skid != 0.0 and (rear_selected or player.skid_time>=0.09))
	camera_blend = move_toward(camera_blend,1.0 if active else 0.0,delta/((0.27 if active else 0.36) if rear_selected else (0.57 if active else (0.20 if player.stumble else 0.55))))
	if camera_blend <= 0.0:
		skid_roll = 0.0
		if cinematic.current and rear_selected:
			base.make_current()
		return
	var t := smoothstep(0.0,1.0,camera_blend)
	var target_roll := 0.0
	if player.skid!=0.0:
		# Weight, not just elapsed time: a successful catch can visibly straighten the view.
		var load := smoothstep(0.45,0.94,absf(player.sway))
		var entry := smoothstep(0.0,0.16,player.skid_time)
		target_roll = -player.skid * deg_to_rad(lerpf(2.4,13.5,load)*entry) * player.camera_roll
	elif player.stumble:
		var f := smoothstep(0.0,0.38,player.FALL_TIME-player.return_time)
		target_roll = -player.fall_side * deg_to_rad(lerpf(13.5,17.0,f)) * player.camera_roll
	if not rear_selected:
		target_roll *= 0.43 * smoothstep(0.10,0.86,camera_blend)
	skid_roll = lerpf(skid_roll,target_roll,1.0-exp(-(11.0 if active else 10.0)*delta))
	var theatre: Transform3D
	var fov := base.fov
	if rear_selected:
		# Stay in the chosen rear view; apply roll on the presentation camera only.
		theatre = base.global_transform
	else:
		# Largely behind the player, with enough horizon to make tilt legible.
		var focus: Vector3 = player.pelvis + player.facing*Vector3(0,0.38,-0.24)
		var wanted: Vector3 = focus + player.facing * Vector3(0.53,0.63,2.25)
		var offset := wanted-focus
		var obstruction: Dictionary = path.pick(focus,offset.normalized())
		if not obstruction.is_empty():
			var reach: float = focus.distance_to(obstruction.point)
			if reach < offset.length():
				wanted=focus+offset.normalized()*maxf(0.28,reach-0.13)
		# Never dolly the active viewport through the avatar. As the rear image
		# expands, the uncovered background remains a true first-person view.
		theatre = Transform3D(Basis(),wanted).looking_at(focus,Vector3.UP)
		if wanted.distance_to(focus)<0.68:
			theatre = $Rear.global_transform
		fov = 63.0
	theatre.basis = theatre.basis * Basis(Vector3.BACK,skid_roll)
	cinematic.global_transform = theatre
	cinematic.fov = fov
	cinematic.near = 0.12
	cinematic.cull_mask = $Rear.cull_mask & ~RearMonitor.SOLE_LAYER
	# Automatic swaps are owned by the observer compositor after render ack.
	if rear_selected and not cinematic.current:
		cinematic.make_current()

func position_rear():
	var center: Vector3 = player.pelvis + Vector3(0,-0.04,-0.20)
	var offset := Vector3(1.24,1.88,1.68)
	var orbit: Vector2 = player.rear_orbit
	var pitch := clampf(atan2(offset.y,Vector2(offset.x,offset.z).length())-orbit.y,0.15,1.46)
	offset = Vector3(0,sin(pitch),cos(pitch)).rotated(Vector3.UP,atan2(offset.x,offset.z)+orbit.x)*offset.length()
	$Rear.global_position = center + offset
	$Rear.look_at(center)

func crossing_blocks_foot(position: Vector3, stone: int = -1) -> bool:
	return stage_hazards.blocks_foot(position,stone)

func _physics_process(delta):
	if tour.active:
		tour.tick(delta)
		if tour.time_left<=0:
			toggle_tour()
			return
		update_checkpoints(tour.position_m,true)
		$HUD/Hint.text = "경로 미리보기 · 진행 기록 없음\nT / Esc 돌아가기"
		return
	time += delta
	flash = maxf(0,flash-5*delta)
	opening_feedback = maxf(0.0,opening_feedback-delta)
	fade = smoothstep(0.71,0.98,player.FALL_TIME-player.return_time) if player.stumble else maxf(0,fade-4*delta)
	intro = maxf(0.0,intro-delta)
	if not player.initialized:
		return
	var previous = distance_m
	distance_m = clampf(-player.pelvis.z,0,Course.FINISH)
	if not player.complete:
		update_events(stage_hazards.crossing_time(delta,self),previous,player.pelvis)
		stage_hazards.tick(delta,previous,self)
	if distance_m<0.1 and previous>2.0:
		courtesy.reset()
	courtesy.tick(delta,player,distance_m)
	update_checkpoints(Course.FINISH if player.complete else distance_m,false)
	position_rear()
	# Never rotate a rock underneath a planted foot or a committed preview.
	var fixed := {}
	for hit in player.contacts+[player.preview,player.locked,player.queued_hit]:
		if hit.has("index"):
			var rock = path.stones[hit.index]
			fixed[rock] = rock.node.basis
	path.update_motion(time)
	for rock in fixed:
		rock.node.basis = fixed[rock]
	update_slip_trace(delta)
	update_cinematic(delta)
	if started < 0 and (player.phase != 0 or player.holding):
		started = time
		_ending_started_distance = distance_m
	update_run_ending(delta)
	var action := "Q 왼발 / E 오른발"
	if player.skid!=0:
		action = ""
	elif player.return_time>0:
		action = "넘어짐" if player.stumble else "발 회수"
	elif not player.queued_hit.is_empty():
		action = "발 디딤 예약"
	elif player.holding:
		var key := "Q" if player.moving==0 else "E"
		action = key+" 놓으면 디딤" if player.preview_legal() else "다른 돌을 조준하세요"
	elif player.phase==player.Phase.SWING:
		action = ""
	elif player.wet_time_left>0:
		action = "젖은 발 · 균형 회복 중"
	var run_time := maxf(0,time-started) if started>=0 else 0.0
	$HUD/Hint.text = "하산   %02d:%02d   ·   %s" % [int(run_time/60),int(run_time)%60,action]
	$HUD/Hint.modulate.a = 1.0-fade
	if player.steps<2 or opening_feedback>0.0:
		var coach := opening_tip()
		if not coach.is_empty():
			$HUD/Hint.text += "\n"+coach
		if player.steps==0:
			$HUD/Hint.text += "\nV 시점   P 자동 시점   T 경로 보기   R 다시"
	if player.looking or intro>0:
		$HUD/Hint.text = ""
	if player.complete:
		if _ending_custom_ui:
			$HUD/Hint.text = ""
		elif not _ending_announced:
			$HUD/Hint.text = ""
		else:
			$HUD/Hint.text = "하산 완료\n%.1f초   ·   %d걸음\nR  다시 걷기" % [_ending_summary.elapsed_seconds,_ending_summary.steps]

func opening_tip() -> String:
	if player.stumble:
		return "다시 밟으려면 R"
	if player.skid!=0:
		return "발이 밀려요. 반대 방향으로 버텨보세요."
	if opening_feedback>0.0:
		return "안정적으로 디뎠어요. 다음 돌을 골라보세요."
	if player.phase!=player.Phase.READY:
		return ""
	var chosen: int = player.preview_foot()
	if chosen<0:
		return "마우스를 움직여 돌 위에 발자국을 띄우세요."
	var key := "Q 왼발" if chosen==0 else "E 오른발"
	if player.preview.get("slide",0.0)!=0.0:
		return "붉은 가장자리는 미끄러울 수 있어요."
	if player.holding:
		return key+" 키를 놓으면 디뎌요."
	return "발자국이 보이면 "+key+" 키를 짧게 눌러 디뎌요."

var qa_active_wind_key := 0

func qa_counter_storm() -> void:
	# The verification walker reacts to the same signed warning as a player.
	var wanted := 0
	if stage_hazards.gust_phase in [1,2]:
		wanted=KEY_D if stage_hazards.gust_side<0.0 else KEY_A
	if qa_active_wind_key==wanted:
		return
	if qa_active_wind_key!=0:
		var released:=InputEventKey.new()
		released.physical_keycode=qa_active_wind_key
		released.pressed=false
		get_viewport().push_input(released)
	qa_active_wind_key=wanted
	if wanted!=0:
		var pressed:=InputEventKey.new()
		pressed.physical_keycode=wanted
		pressed.pressed=true
		get_viewport().push_input(pressed)

func verify():
	for tick in 5:
		await get_tree().physics_frame
	var failures := await verify_flyover()
	failures += verify_same_stone_slope()
	failures += await verify_quick_tap()
	failures += await verify_free_boots()
	failures += await verify_saved_cursor()
	failures += verify_rear_roll()
	var continuous := "--flow" in OS.get_cmdline_user_args()
	var ending_calls: Array[Dictionary] = []
	run_finished.connect(func(data: Dictionary): ending_calls.append(data))
	var longest := 0.0
	var max_link := 0.0
	var max_hand := 0.0
	var max_eye := 0.0
	var prev_eye: Vector3 = player.eyes.global_position
	for n in path.steps.size():
		# The verification walker respects a live animal; it does not bypass
		# collision or inject a new foot while another body occupies the path.
		qa_counter_storm()
		var restart_input: bool = stage_hazards.wildlife_phase in [1,2] or player.deer_foot_check() or player.wind_falter_time>0.005
		if restart_input:
			if player.holding:
				var cancel_hold := InputEventKey.new()
				cancel_hold.physical_keycode = KEY_SPACE
				cancel_hold.pressed = true
				get_viewport().push_input(cancel_hold)
			for wait in 195:
				if stage_hazards.wildlife_phase not in [1,2] and not player.deer_foot_check() and player.return_time<=0.0 and player.wind_falter_time<=0.005:
					break
				await get_tree().physics_frame
		var i: int = 1-n%2
		var other: Vector3 = player.feet[1-i]
		var key := InputEventKey.new()
		key.physical_keycode = KEY_Q if i==0 else KEY_E
		key.pressed = true
		if not continuous or n==0 or restart_input:
			get_viewport().push_input(key)
		elif not player.holding:
			failures += 1
		for k in (6 if continuous else 13):
			await get_tree().physics_frame
			qa_counter_storm()
			max_eye = maxf(max_eye,prev_eye.distance_to(player.eyes.global_position))
			prev_eye = player.eyes.global_position
		var s = path.stones[path.steps[n]]
		var top: Vector3 = path.top_at(s,s.point)
		if top.distance_to(other) > player.MAX_SPAN:
			var closer: Vector3 = other+other.direction_to(top)*(player.MAX_SPAN-0.02)
			top = path.top_at(s,Vector2(closer.x,-closer.z))
		var cam: Camera3D = get_viewport().get_camera_3d()
		# Test visible footholds without moving stones or snapping gameplay input.
		for offset in [Vector2.ZERO, Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN, Vector2(-1,-1), Vector2(1,-1), Vector2(-1,1), Vector2(1,1)]:
			var candidate: Vector3 = path.top_at(s,Vector2(top.x,-top.z)+offset*0.105)
			if not candidate.is_finite():
				continue
			var pixel := cam.unproject_position(candidate)
			if not get_viewport().get_visible_rect().has_point(pixel):
				continue
			var hit: Dictionary = player.terrain(cam.project_ray_origin(pixel),cam.project_ray_normal(pixel))
			if hit.has("index") and player.can_step(i,hit) and hit.position.distance_to(candidate)<0.15:
				top = hit.position
				break
		var e := InputEventMouseMotion.new()
		e.relative = (cam.unproject_position(top)-cam.unproject_position(player.cursor_world))/0.6
		get_viewport().push_input(e)
		for k in 2:
			await get_tree().physics_frame
			qa_counter_storm()
			max_eye = maxf(max_eye,prev_eye.distance_to(player.eyes.global_position))
			prev_eye = player.eyes.global_position
		longest = maxf(longest,top.distance_to(other))
		if not player.can_step(i,player.preview) or player.preview.position.distance_to(top)>0.005:
			print("Rejected ",n," delta ",top-other," hit ",player.preview, " target ",top)
			failures += 1
			break
		if player.feet[1-i]!=other or player.contacts[i].supported or player.feet[i].y <= player.contacts[i].position.y:
			failures += 1
		key = key.duplicate()
		key.pressed = false
		get_viewport().push_input(key)
		var queued := false
		for tick in 80:
			await get_tree().physics_frame
			qa_counter_storm()
			if continuous and not queued and n+1<path.steps.size() and player.phase==player.Phase.SWING and player.swing_seconds-player.elapsed<0.085:
				var buffered_key := InputEventKey.new()
				buffered_key.physical_keycode = KEY_E if i==0 else KEY_Q
				buffered_key.pressed = true
				get_viewport().push_input(buffered_key)
				queued = true
			max_eye = maxf(max_eye,prev_eye.distance_to(player.eyes.global_position))
			prev_eye = player.eyes.global_position
			for leg in player.rig.legs:
				for part in 2:
					max_link = maxf(max_link,leg[part].global_basis.y.length()-0.032)
			var hands = player.rig.arms
			max_hand = maxf(max_hand,absf(hands[0][2].global_position.z-hands[1][2].global_position.z))
			if player.feet[1-i]!=other:
				failures += 1
			if tick>1 and player.phase==0:
				break
		if player.steps!=n+1 or player.feet[i].distance_to(top)>0.005:
			failures+=1
			break
		if n in [30,90,160,210]:
			await get_tree().process_frame
			var live_matches: bool = not hud_is_tour and is_equal_approx(hud_distance_m,Course.FINISH if player.complete else distance_m)
			print("Live HUD at step ",n+1,": ",hud_distance_m,"m matches player state: ",live_matches)
			if not live_matches:
				failures+=1
	if not player.complete or player.impact_count!=path.steps.size() or max_link>0.434 or max_hand<0.15:
		failures+=1
	print("Trail ",path.stones.size()," rocks / ",player.steps," steps / max span ",longest," / failures ",failures," seconds ",finish-started)
	print("Longest leg link ",max_link," hand separation ",max_hand," eye step ",max_eye)
	var result := get_run_summary()
	if result.get("steps",-1)!=path.steps.size() or not is_equal_approx(float(result.get("distance_m",-1.0)),Course.FINISH) or not ending_calls.is_empty():
		failures += 1
	for tick in 142:
		await get_tree().physics_frame
	if ending_calls.size()!=1 or get_run_summary()!=result or not $HUD/Hint.text.begins_with("하산 완료"):
		failures += 1
	if not ending_calls.is_empty():
		ending_calls[0]["steps"] = -5
	if get_run_summary()!=result:
		failures += 1
	print("Ending result ",result,"; one signal ",ending_calls.size())
	var restart := InputEventKey.new()
	restart.physical_keycode = KEY_R
	restart.pressed = true
	get_viewport().push_input(restart)
	for tick in 24:
		await get_tree().physics_frame
	if player.complete or player.steps!=0 or player.next!=1 or player.impact_count!=0 or started!=-1.0 or not get_run_summary().is_empty():
		failures+=1
	print("After restart: ",failures," failures")
	get_tree().quit(1 if failures else 0)


func verify_flyover() -> int:
	var feet_before: Array[Vector3] = player.feet.duplicate()
	var cam_before := get_viewport().get_camera_3d()
	var distance_before: float = distance_m
	var toggle := InputEventKey.new()
	toggle.physical_keycode = KEY_T
	toggle.pressed = true
	get_viewport().push_input(toggle)
	for i in 10:
		await get_tree().physics_frame
	var passed: bool = tour.active and tour.position_m>distance_before and get_viewport().get_camera_3d()==tour
	for i in range(1,Flyover.BOUNDARIES.size()):
		tour.seek(i)
		passed = passed and is_equal_approx(tour.position_m,Flyover.BOUNDARIES[i])
		for tick in 2:
			await get_tree().physics_frame
		passed = passed and hud_is_tour and is_equal_approx(hud_distance_m,tour.position_m)
	var escape := InputEventKey.new()
	escape.physical_keycode = KEY_ESCAPE
	escape.pressed = true
	get_viewport().push_input(escape)
	await get_tree().physics_frame
	passed = passed and not tour.active and distance_m==distance_before and player.feet==feet_before and player.steps==0 and started<0 and get_viewport().get_camera_3d()==cam_before and not hud_is_tour and is_equal_approx(hud_distance_m,distance_before)
	get_viewport().push_input(toggle)
	for tick in 370:
		await get_tree().physics_frame
	passed = passed and not tour.active and player.feet==feet_before and player.steps==0 and started<0 and get_viewport().get_camera_3d()==cam_before and not hud_is_tour and is_equal_approx(hud_distance_m,distance_before)
	print("T survey, Esc cancel and six-second return preserve live spawn and clock: ",passed)
	return 0 if passed else 1

func verify_same_stone_slope() -> int:
	for idx in path.stones.size():
		var stone = path.stones[idx]
		if stone.cut_slope==0.0 or stone.kind!=Course.STABLE:
			continue
		var top: Vector3 = path.top_at(stone,stone.point)
		var center: Dictionary = player.contact({"index":idx,"point":top})
		if not center.supported:
			continue
		var side := signf(stone.cut_slope)
		for n in range(3,21):
			var p: Vector3 = path.top_at(stone,stone.point+Vector2(side*n*0.012,0))
			if not p.is_finite():
				continue
			var face: Dictionary = player.contact({"index":idx,"point":p})
			if not face.supported or absf(face.downhill-center.downhill)<0.15:
				continue
			player.rig.show_target(face,player.facing,true,0,path)
			var direction: Vector2 = player.rig.marker.material_override.get_shader_parameter("downhill_uv")
			var wrapped: ArrayMesh = player.rig.marker.mesh
			var samples: Array = wrapped.surface_get_arrays(0)
			var heights: PackedVector3Array = samples[Mesh.ARRAY_VERTEX]
			var indices: PackedInt32Array = samples[Mesh.ARRAY_INDEX]
			var lowest := INF
			var highest := -INF
			for vertex_index in indices:
				lowest = minf(lowest,heights[vertex_index].y-0.014)
				highest = maxf(highest,heights[vertex_index].y-0.014)
			var conforming: bool = player.rig.marker.material_override.get_shader_parameter("conformed")
			player.show_current_marker()
			var ok: bool = signf(direction.x)==side and face.risk>center.risk and conforming and highest-lowest>=0.035
			print("Target contour sampled relative heights: ",lowest," / ",highest," m")
			print("Same stone ",idx," center/cut sole angle ",rad_to_deg(Vector3.UP.angle_to(center.normal))," / ",rad_to_deg(Vector3.UP.angle_to(face.normal)),"; signed downhill ",center.downhill," / ",face.downhill,"; cue ",direction)
			return 0 if ok else 1
	print("No valid comparison for center and cut side on same rock")
	return 1

func verify_quick_tap() -> int:
	var rock = path.stones[path.steps[0]]
	var aim_world: Vector3 = path.top_at(rock,rock.point)
	var valid: bool = player.preview_legal() and player.preview_foot()==1 and player.rig.marker.visible and opening_tip().contains("E 오른발")
	print("Default opening no mouse: center marker and E hint ",valid)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_E
	key.pressed = true
	get_viewport().push_input(key)
	key = key.duplicate()
	key.pressed = false
	get_viewport().push_input(key)
	for tick in 45:
		await get_tree().physics_frame
	var passed: bool = valid and player.steps==1 and player.feet[1].distance_to(aim_world)<0.005
	print("Valid marked tap without hold time accepts exact point: ",passed)
	var restart := InputEventKey.new()
	restart.physical_keycode = KEY_R
	restart.pressed = true
	get_viewport().push_input(restart)
	for tick in 6:
		await get_tree().physics_frame
	return 0 if passed and player.steps==0 else 1

func qa_key(k: Key, pressed := true):
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.pressed = pressed
	get_viewport().push_input(e)

func qa_ticks(count: int):
	for tick in count:
		await get_tree().physics_frame

func qa_aim(p: Vector3):
	var cam := gameplay_camera()
	var input := InputEventMouseMotion.new()
	input.relative = (cam.unproject_position(p)-cam.unproject_position(player.cursor_world))/0.6
	get_viewport().push_input(input)

func qa_land(foot: int, rock_id: int, repeat: bool) -> bool:
	var stone = path.stones[rock_id]
	var aimed := Vector3.INF
	var opposite: Vector3 = player.feet[1-foot]
	var previous_steps: int = player.steps
	for span in ([0.13,0.17,0.21] if repeat else [0.0,0.08,0.14]):
		for angle in 16:
			var point: Vector3 = path.top_at(stone,stone.point+Vector2.from_angle(TAU*angle/16.0)*span)
			if not point.is_finite():
				continue
			qa_aim(point)
			await qa_ticks(2)
			if player.preview.get("index",-1)==rock_id and player.can_step(foot,player.preview) and player.preview.get("slide",0.0)==0.0:
				aimed = player.preview.position
				break
		if aimed.is_finite():
			break
	if not aimed.is_finite():
		print("Could not find test placement, foot ",foot," repeat ",repeat)
		return false
	var key := KEY_E if foot==1 else KEY_Q
	qa_key(key)
	await qa_ticks(2)
	var visual_ok: bool = player.holding and player.moving==foot and player.rig.marker_foot==foot
	qa_key(key,false)
	await qa_ticks(47)
	return visual_ok and player.steps==previous_steps+1 and player.feet[1-foot]==opposite and player.feet[foot].distance_to(aimed)<0.006

func verify_free_boots() -> int:
	var right: bool = await qa_land(1,path.steps[0],false)
	if right:
		right = await qa_land(1,path.steps[0],true)
	qa_key(KEY_R)
	qa_key(KEY_R,false)
	await qa_ticks(6)
	var precondition: bool = await qa_land(1,path.steps[0],false)
	var left := false
	if precondition:
		left = await qa_land(0,path.steps[1],false)
	if left:
		left = await qa_land(0,path.steps[1],true)
	print("Free selected footprints: E/E ",right,"; Q/Q ",left)
	qa_key(KEY_R)
	qa_key(KEY_R,false)
	await qa_ticks(6)
	return int(not left)+int(not right)

func verify_saved_cursor() -> int:
	var cam := gameplay_camera()
	var size := get_viewport().get_visible_rect().size
	qa_key(KEY_E)
	await qa_ticks(8)
	for fraction in [Vector2(0.03,0.91),Vector2(0.96,0.93),Vector2(0.02,0.13)]:
		var move := InputEventMouseMotion.new()
		move.relative = (fraction*size-cam.unproject_position(player.cursor_world))/0.6
		get_viewport().push_input(move)
		await qa_ticks(2)
		if not player.preview_legal():
			break
	var hold_point := cam.unproject_position(player.cursor_world)
	var rejected: bool = not player.preview_legal() and player.holding
	qa_key(KEY_E,false)
	await qa_ticks(21)
	var difference := hold_point.distance_to(cam.unproject_position(player.cursor_world))
	var pinned: bool = rejected and difference<1.75 and player.steps==0
	print("Invalid release holds aim: ",pinned,"; pixel drift ",difference)
	qa_key(KEY_R)
	qa_key(KEY_R,false)
	await qa_ticks(6)
	return 0 if pinned else 1

func verify_rear_roll() -> int:
	var bad := 0
	rear_selected = true
	gameplay_camera().make_current()
	for direction in [-1.0,1.0]:
		player.skid = direction
		player.skid_time = 0.42
		var rolls: Array[float] = []
		for weight in [0.49,0.72,0.95]:
			player.sway = direction*weight
			for tick in 9:
				update_cinematic(1.0/60.0)
			rolls.append(horizon_roll(get_viewport().get_camera_3d()))
		var valid: bool = cinematic.current and gameplay_camera()==$Rear and -direction*rolls[0]>0.7 and -direction*(rolls[2]-rolls[0])>5.0
		if not automatic_rear or player.camera_roll<=0.02:
			valid = $Rear.current and rolls.all(func(value): return absf(value)<0.01)
		player.skid = 0.0
		player.sway = 0.0
		for tick in 24:
			update_cinematic(1.0/60.0)
		valid = valid and $Rear.current and absf(horizon_roll($Rear))<0.01
		print("Rear roll ",rolls," returns to baseline ",valid)
		if not valid:
			bad+=1
	rear_selected = false
	gameplay_camera().make_current()
	return bad