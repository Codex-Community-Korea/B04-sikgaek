extends Node3D

const Course = preload("res://player/trail/team/route.gd")
var path = Course.new()
var time := 0.0
var started := -1.0
var finish := -1.0
var intro := 0.0
var cursor := Control.new()
@onready var player = $Player

func _ready():
	path.build(self)
	add_child(preload("res://player/trail/woods.gd").new())
	player.route = path
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		intro = 2.5
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Malgun Gothic","Noto Sans CJK KR"])
	font.font_weight = 600
	$HUD/Hint.add_theme_font_override("font",font)
	$HUD/Hint.add_theme_constant_override("line_spacing",6)
	cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$HUD.add_child(cursor)
	cursor.draw.connect(draw_cursor)
	if "--rear" in OS.get_cmdline_user_args():
		$Rear.make_current()
	if "--verify" in OS.get_cmdline_user_args():
		call_deferred("verify")

func draw_cursor():
	if not player.initialized or player.looking or intro>0 or player.phase!=0 or player.complete:
		return
	var cam := get_viewport().get_camera_3d()
	if cam.is_position_behind(player.cursor_world):
		return
	var at := cam.unproject_position(player.cursor_world)
	var valid: bool = player.can_step(player.next,player.preview)
	if not valid:
		cursor.draw_arc(at,6,0,TAU,24,Color(0,0,0,0.65),3,true)
		cursor.draw_arc(at,6,0,TAU,24,Color("f5c184"),1.5,true)
	else:
		cursor.draw_circle(at,2,Color.WHITE)

func _process(_delta):
	cursor.queue_redraw()

func _input(event):
	if intro>0 and (event is InputEventKey or event is InputEventMouseButton):
		intro = 0
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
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
			KEY_ESCAPE:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE else Input.MOUSE_MODE_VISIBLE

func _physics_process(delta):
	time += delta
	intro = maxf(0.0,intro-delta)
	if not player.initialized:
		return
	var center: Vector3 = player.pelvis + Vector3(0,-0.04,-0.20)
	$Rear.global_position = center + Vector3(1.24,1.88,1.68)
	$Rear.look_at(center)
	# Never rotate a rock underneath a planted foot or a committed preview.
	var fixed := {}
	for hit in player.contacts+[player.preview,player.locked]:
		if hit.has("index"):
			var rock = path.stones[hit.index]
			fixed[rock] = rock.node.basis
	path.update_motion(time)
	for rock in fixed:
		rock.node.basis = fixed[rock]
	if started < 0 and player.phase != 0:
		started = time
	if player.complete and finish < 0:
		finish = time
	var remaining := maxf(0.0,player.END+player.feet[1-player.next].z)
	var action := "Q   왼발" if player.next == 0 else "E   오른발"
	if player.phase==0 and not player.can_step(player.next,player.preview):
		action = "발 디딜 곳을 찾으세요"
	var run_time := maxf(0,time-started) if started>=0 else 0.0
	$HUD/Hint.text = "하산     /     %.1f m     ·     %02d:%02d     ·     %s" % [remaining,int(run_time/60),int(run_time)%60,action]
	if player.steps < 2:
		$HUD/Hint.text += "\n마우스  조준     우클릭  둘러보기     V  시점     R  재시작"
	if player.looking or intro>0:
		$HUD/Hint.text = ""
	if player.complete:
		$HUD/Hint.text = "하산 완료    /    %.1f초    ·    %d걸음      R  다시 걷기" % [finish-started,player.steps]

func verify():
	for tick in 5:
		await get_tree().physics_frame
	var longest := 0.0
	var max_link := 0.0
	var max_hand := 0.0
	var max_eye := 0.0
	var prev_eye: Vector3 = player.eyes.global_position
	var failures := 0
	for n in path.steps.size():
		var s = path.stones[path.steps[n]]
		var top: Vector3 = path.top_at(s,s.point)
		var cam: Camera3D = get_viewport().get_camera_3d()
		var e := InputEventMouseMotion.new()
		e.relative = (cam.unproject_position(top)-cam.unproject_position(player.cursor_world))/0.6
		get_viewport().push_input(e)
		for k in 2:
			await get_tree().physics_frame
		var i: int = 1-n%2
		var other: Vector3 = player.feet[1-i]
		longest = maxf(longest,top.distance_to(other))
		if not player.can_step(i,player.preview) or player.preview.position.distance_to(top)>0.005:
			print("Rejected ",n," delta ",top-other," hit ",player.preview, " target ",top)
			failures += 1
			break
		var key := InputEventKey.new()
		key.physical_keycode = KEY_Q if i==0 else KEY_E
		key.pressed = true
		get_viewport().push_input(key)
		key = key.duplicate()
		key.pressed = false
		get_viewport().push_input(key)
		for tick in 80:
			await get_tree().physics_frame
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
	if not player.complete or player.impact_count!=41 or max_link>0.434 or max_hand<0.15:
		failures+=1
	print("Trail ",path.stones.size()," rocks / ",player.steps," steps / max span ",longest," / failures ",failures)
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
