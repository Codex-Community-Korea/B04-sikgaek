extends "res://map_world.gd"

var started := -1.0
var finish := -1.0
var intro := 0.0
var cursor := Control.new()
var flash := 0.0
var contact_point := Vector3.ZERO
var fade := 0.0
const Flyover = preload("res://player/trail/route_flyover.gd")
var tour = Flyover.new()
var checkpoints := Label.new()
@onready var player = $Player

func _ready():
	build_map()
	build_shoulder_stones()
	player.eyes.environment = sky
	$Rear.environment = sky
	player.eyes.make_current()
	player.route = path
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
	checkpoints.offset_left = -375.0
	checkpoints.offset_top = 20.0
	checkpoints.offset_bottom = 51.0
	update_checkpoints(0.0,false)
	cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$HUD.add_child(cursor)
	cursor.draw.connect(draw_cursor)
	if "--rear" in OS.get_cmdline_user_args():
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
	var section := 3 if meters>=Course.FINISH else Course.section(meters)
	var names := PackedStringArray()
	for i in Flyover.SECTIONS.size():
		var icon := "●" if i==section else ("✓" if i<section else "○")
		names.append(icon+" "+Flyover.SECTIONS[i])
	checkpoints.text = "   /   ".join(names)
	if viewing:
		checkpoints.text += "\n경로 보기   %.1f / %.1f m" % [meters,Course.FINISH]

func toggle_tour():
	if tour.active:
		tour.close()
		player.process_mode = Node.PROCESS_MODE_INHERIT
		player.show_current_marker()
		update_checkpoints(distance_m,false)
		return
	if not player.initialized or player.phase!=player.Phase.READY or player.holding or player.return_time>0 or player.looking:
		return
	tour.start(distance_m,get_viewport().get_camera_3d(),self)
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

func draw_cursor():
	var screen := get_viewport().get_visible_rect()
	if fade > 0:
		cursor.draw_rect(screen,Color(0.035,0.021,0.015,fade))
	if tour.active or not player.initialized or player.looking or intro>0 or player.return_time>0:
		return
	var cam := get_viewport().get_camera_3d()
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
		if player.preview.has("index") and player.preview.supported and player.preview.position.distance_to(player.feet[1-player.next])>player.MAX_SPAN:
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

func _process(_delta):
	cursor.queue_redraw()

func _input(event):
	if intro>0 and (event is InputEventKey or event is InputEventMouseButton):
		intro = 0
	if event is InputEventKey and event.pressed and not event.echo:
		var key: Key = event.physical_keycode if event.physical_keycode else event.keycode
		if key==KEY_F8:
			toggle_tour()
			get_viewport().set_input_as_handled()
			return
		if tour.active:
			match key:
				KEY_ESCAPE: toggle_tour()
				KEY_SPACE: tour.automatic = not tour.automatic
				KEY_1: tour.seek(0)
				KEY_2: tour.seek(1)
				KEY_3: tour.seek(2)
				KEY_END: tour.seek(3)
			get_viewport().set_input_as_handled()
			return
		match key:
			KEY_ESCAPE:
				get_tree().quit()
			KEY_V:
				if player.looking:
					return
				if $Rear.current:
					player.eyes.make_current()
				else:
					$Rear.make_current()
			KEY_R:
				started = -1.0
				finish = -1.0

func position_rear():
	var center: Vector3 = player.pelvis + Vector3(0,-0.04,-0.20)
	var offset := Vector3(1.24,1.88,1.68)
	var orbit: Vector2 = player.rear_orbit
	var pitch := clampf(atan2(offset.y,Vector2(offset.x,offset.z).length())-orbit.y,0.15,1.46)
	offset = Vector3(0,sin(pitch),cos(pitch)).rotated(Vector3.UP,atan2(offset.x,offset.z)+orbit.x)*offset.length()
	$Rear.global_position = center + offset
	$Rear.look_at(center)

func _physics_process(delta):
	if tour.active:
		tour.tick(delta,Input.get_axis("ui_down","ui_up"))
		update_checkpoints(tour.position_m,true)
		$HUD/Hint.text = "경로 테스트 · 진행 기록 없음\n↑/↓ 탐색   Space 재생/정지   1/2/3 구간   End 도착   F8 돌아가기"
		return
	time += delta
	flash = maxf(0,flash-5*delta)
	fade = smoothstep(0.71,0.98,player.FALL_TIME-player.return_time) if player.stumble else maxf(0,fade-4*delta)
	intro = maxf(0.0,intro-delta)
	if not player.initialized:
		return
	var previous = distance_m
	distance_m = clampf(-player.pelvis.z,0,Course.FINISH)
	update_events(delta,previous,player.pelvis)
	update_checkpoints(Course.FINISH if player.complete else distance_m,false)
	position_rear()
	# Never rotate a rock underneath a planted foot or a committed preview.
	var fixed := {}
	for hit in player.contacts+[player.preview,player.locked]:
		if hit.has("index"):
			var rock = path.stones[hit.index]
			fixed[rock] = rock.node.basis
	path.update_motion(time)
	for rock in fixed:
		rock.node.basis = fixed[rock]
	if started < 0 and (player.phase != 0 or player.holding):
		started = time
	if player.complete and finish < 0:
		finish = time
	var remaining := maxf(0.0,player.END+player.feet[1-player.next].z)
	var key := "Q" if player.next == 0 else "E"
	var action := key + ("  왼발 들기" if player.next == 0 else "  오른발 들기")
	if player.holding:
		if not player.can_step(player.next,player.preview):
			action = "다른 곳을 조준하세요"
		elif player.held_time < player.LIFT_TIME:
			action = "발 드는 중"
		else:
			var surface := "흙길" if not player.preview.has("index") else ("불안정한 돌" if player.preview.risk>0.43 else "바위")
			action = surface+"   ·   "+key+" 떼기"
		if player.fatigue > 0.82:
			action = "지지발이 지칩니다"
		if absf(player.sway) > 0.5:
			action = "A  왼쪽으로 버티기" if player.sway>0 else "D  오른쪽으로 버티기"
	elif player.return_time > 0:
		action = "넘어짐   ·   출발점으로" if player.stumble else "발 회수"
	elif player.phase != 0:
		action = key+"  다음 발" if player.phase == player.Phase.TRANSFER else ""
	if player.steps>=2 and not player.stumble and absf(player.sway)<0.5 and player.fatigue<0.82:
		# Keep alternating cues readable without cycling through phase names.
		if player.phase==player.Phase.SWING:
			key = "E" if player.moving==0 else "Q"
		action = key + ("   ●" if player.holding or player.buffered>=0 else "   ○")
	if player.wet_time_left>0:
		action = "젖은 돌  ·  균형 회복 중   "+key
	var run_time := maxf(0,time-started) if started>=0 else 0.0
	$HUD/Hint.text = "하산     /     %.1f m     ·     %02d:%02d     ·     %s" % [remaining,int(run_time/60),int(run_time)%60,action]
	$HUD/Hint.modulate.a = 1.0-fade
	if player.steps < 2:
		$HUD/Hint.text += "\nQ / E 누른 채 조준 → 떼서 딛기     A / D 균형     Space 회수\n우클릭 둘러보기     V 시점     R 재시작     Esc 종료"
	if player.looking or intro>0:
		$HUD/Hint.text = ""
	if player.complete:
		$HUD/Hint.text = "하산 완료    /    %.1f초    ·    %d걸음      R  다시 걷기" % [finish-started,player.steps]

func verify():
	for tick in 5:
		await get_tree().physics_frame
	var failures := await verify_flyover()
	failures += verify_same_stone_slope()
	failures += await verify_quick_tap()
	var continuous := "--flow" in OS.get_cmdline_user_args()
	var longest := 0.0
	var max_link := 0.0
	var max_hand := 0.0
	var max_eye := 0.0
	var prev_eye: Vector3 = player.eyes.global_position
	for n in path.steps.size():
		var i: int = 1-n%2
		var other: Vector3 = player.feet[1-i]
		var key := InputEventKey.new()
		key.physical_keycode = KEY_Q if i==0 else KEY_E
		key.pressed = true
		if not continuous or n==0:
			get_viewport().push_input(key)
		elif not player.holding:
			failures += 1
		for k in (6 if continuous else 13):
			await get_tree().physics_frame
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
	if not player.complete or player.impact_count!=path.steps.size() or max_link>0.434 or max_hand<0.15:
		failures+=1
	print("Trail ",path.stones.size()," rocks / ",player.steps," steps / max span ",longest," / failures ",failures," seconds ",finish-started)
	print("Longest leg link ",max_link," hand separation ",max_hand," eye step ",max_eye)
	var restart := InputEventKey.new()
	restart.physical_keycode = KEY_R
	restart.pressed = true
	get_viewport().push_input(restart)
	for tick in 24:
		await get_tree().physics_frame
	if player.complete or player.steps!=0 or player.next!=1 or player.impact_count!=0 or started!=-1.0:
		failures+=1
	print("After restart: ",failures," failures")
	get_tree().quit(1 if failures else 0)


func verify_flyover() -> int:
	var feet_before: Array[Vector3] = player.feet.duplicate()
	var cam_before := get_viewport().get_camera_3d()
	var distance_before: float = distance_m
	var toggle := InputEventKey.new()
	toggle.physical_keycode = KEY_F8
	toggle.pressed = true
	get_viewport().push_input(toggle)
	for i in 10:
		await get_tree().physics_frame
	var passed: bool = tour.active and tour.position_m>distance_before and get_viewport().get_camera_3d()==tour
	for i in range(1,4):
		var key := InputEventKey.new()
		key.physical_keycode = [KEY_1,KEY_2,KEY_3,KEY_END][i]
		key.pressed = true
		get_viewport().push_input(key)
		passed = passed and is_equal_approx(tour.position_m,Flyover.BOUNDARIES[i])
	get_viewport().push_input(toggle)
	await get_tree().physics_frame
	passed = passed and not tour.active and distance_m==distance_before and player.feet==feet_before and player.steps==0 and started<0 and get_viewport().get_camera_3d()==cam_before
	print("Flyover reaches 39.2 / 72.8 / 117.6m; preserves live spawn and clock: ",passed)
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
			player.show_current_marker()
			var ok: bool = signf(direction.x)==side and face.risk>center.risk
			print("Same stone ",idx," center/cut sole angle ",rad_to_deg(Vector3.UP.angle_to(center.normal))," / ",rad_to_deg(Vector3.UP.angle_to(face.normal)),"; signed downhill ",center.downhill," / ",face.downhill,"; cue ",direction)
			return 0 if ok else 1
	print("No valid comparison for center and cut side on same rock")
	return 1

func verify_quick_tap() -> int:
	var rock = path.stones[path.steps[0]]
	var aim_world: Vector3 = path.top_at(rock,rock.point)
	var cam := get_viewport().get_camera_3d()
	var input := InputEventMouseMotion.new()
	input.relative = (cam.unproject_position(aim_world)-cam.unproject_position(player.cursor_world))/0.6
	get_viewport().push_input(input)
	for tick in 2:
		await get_tree().physics_frame
	var valid: bool = player.preview_legal() and player.rig.marker.visible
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