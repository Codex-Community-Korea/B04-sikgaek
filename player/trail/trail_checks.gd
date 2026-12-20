extends RefCounted

var scene
var player
var fails := 0
var landings := 0

func check(ok: bool, message: String):
	if not ok:
		print("FAIL: ",message)
		fails += 1

func press(key: Key, down := true):
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = down
	scene.get_viewport().push_input(event)

func ticks(count: int):
	for i in count:
		await scene.get_tree().physics_frame

func look(down: bool):
	var button := InputEventMouseButton.new()
	button.button_index = MOUSE_BUTTON_RIGHT
	button.pressed = down
	scene.get_viewport().push_input(button)

func aim_at(point: Vector3):
	var cam: Camera3D = scene.get_viewport().get_camera_3d()
	var e := InputEventMouseMotion.new()
	e.relative = (cam.unproject_position(point)-cam.unproject_position(player.cursor_world))/0.6
	scene.get_viewport().push_input(e)

func run(trail) -> int:
	scene = trail
	player = scene.player
	player.foot_landed.connect(on_contact)
	var origin: Vector3 = player.feet[1]
	var other: Vector3 = player.feet[0]
	var camera: Camera3D = scene.get_viewport().get_camera_3d()
	var initial := camera.global_basis
	var saved: Vector3 = player.cursor_world
	var target := Vector3(0.64,-0.129,0)
	var first_move := InputEventMouseMotion.new()
	first_move.relative = (camera.unproject_position(target)-camera.unproject_position(saved))/0.6
	look(true)
	var turn := InputEventMouseMotion.new()
	turn.relative = Vector2(680,-110)
	scene.get_viewport().push_input(turn)
	await ticks(20)
	check(player.looking and initial.z.dot(camera.global_basis.z)<0.7,"free look")
	look(false)
	check(not player.looking and initial.z.dot(camera.global_basis.z)>0.999 and saved==player.cursor_world,"look return")
	press(KEY_E)
	scene.get_viewport().push_input(first_move)
	check(player.holding and player.cursor_world.distance_to(target)<0.005,"instant re-aim "+str(player.cursor_world))
	press(KEY_E,false)
	await ticks(38)
	press(KEY_Q)
	press(KEY_E)
	await ticks(14)
	check(not player.holding,"reverse chord")
	press(KEY_E,false)
	press(KEY_Q,false)
	press(KEY_E)
	press(KEY_E,false)
	await ticks(18)
	check(player.steps == 0 and player.feet[1]==origin and landings==0,"tap")
	press(KEY_E)
	press(KEY_Q)
	await ticks(20)
	check(not player.holding and player.feet[1]==origin,"chord")
	press(KEY_Q,false)
	press(KEY_E,false)
	press(KEY_E)
	await ticks(18)
	aim_at(Vector3(0,-0.9,-3))
	await ticks(1)
	press(KEY_E,false)
	await ticks(20)
	check(player.steps==0 and player.feet[1]==origin and landings==0,"invalid drop")

	press(KEY_E)
	await ticks(15)
	aim_at(Vector3(0.64,-0.129,0))
	await ticks(19)
	var before: float = player.sway
	press(KEY_A)
	await ticks(9)
	press(KEY_A,false)
	check(before>0.15 and player.sway<before and player.feet[0]==other,"counterweight")
	press(KEY_SPACE)
	press(KEY_SPACE,false)
	press(KEY_E,false)
	await ticks(19)
	check(player.steps==0 and player.feet[1]==origin,"withdraw")

	# Holding too long fails even if countersteering keeps the bead centred.
	press(KEY_E)
	aim_at(Vector3(0.64,-0.129,0))
	for frame in 410:
		if not player.holding:
			break
		press(KEY_A,player.sway>0.04)
		await ticks(1)
	check(player.stumble and player.fatigue>=1 and absf(player.sway)<0.2 and landings==0,"exhaustion")
	press(KEY_A,false)
	press(KEY_E,false)
	await ticks(38)
	check(-player.eyes.global_basis.z.y>0.6 and scene.fade<0.1,"sky before blackout")
	await ticks(28)

	press(KEY_E)
	await ticks(12)
	press(KEY_D)
	await ticks(39)
	check(player.stumble and player.feet[0]==other,"overbalance")
	press(KEY_D,false)
	press(KEY_E,false)
	await ticks(66)
	check(not player.stumble and player.feet[1]==origin and player.contacts[1].supported and landings==0,"recover")

	press(KEY_E)
	await ticks(14)
	press(KEY_ESCAPE)
	check(scene.settings.visible and scene.get_tree().paused,"pause")
	var elapsed: float = scene.time
	scene.settings.change_relief(0.4)
	check(is_equal_approx(scene.path.palette[0].get_shader_parameter("detail"),0.4),"relief")
	scene.settings.change_relief(0.55)
	await ticks(3)
	check(scene.time==elapsed,"clock paused")
	press(KEY_ESCAPE,false)
	press(KEY_ESCAPE)
	press(KEY_ESCAPE,false)
	press(KEY_E,false)
	await ticks(17)
	check(not scene.get_tree().paused and not player.holding and player.feet[1]==origin,"resume")

	press(KEY_E)
	await ticks(13)
	var ground := Vector3(0.64,-0.129,0)
	aim_at(ground)
	await ticks(1)
	var good: bool = player.can_step(1,player.preview) and not player.preview.has("index")
	check(good and player.cursor_world.distance_to(ground)<0.005,"lateral earth "+str(player.preview))
	press(KEY_V)
	press(KEY_V,false)
	await ticks(1)
	check(player.cursor_world.distance_to(ground)<0.005,"hold through camera cut")
	press(KEY_E,false)
	press(KEY_V)
	press(KEY_V,false)
	aim_at(Vector3(0,-0.3,-0.9))
	while player.phase == player.Phase.SWING and player.swing_seconds-player.elapsed>0.08:
		await ticks(1)
	press(KEY_Q)
	await ticks(7)
	check(player.feet[1].distance_to(ground)<0.005 and player.feet[0]==other and landings==1 and player.impact_count==1,"lateral impact")
	await ticks(19)
	check(player.holding and player.moving==0,"buffer through impact")
	press(KEY_A)
	await ticks(44)
	check(player.stumble and player.steps==1,"fall after advancing")
	press(KEY_A,false)
	press(KEY_Q,false)
	await ticks(70)
	check(player.steps==0 and player.feet[1]==origin and scene.started<0 and player.chain==0 and landings==1,"fall at distance resets run")
	press(KEY_E)
	await ticks(11)
	aim_at(ground)
	press(KEY_E,false)
	await ticks(45)
	press(KEY_Q)
	await ticks(13)
	press(KEY_R)
	press(KEY_R,false)
	press(KEY_Q,false)
	await ticks(5)
	check(player.feet[1]==origin and not player.holding and player.steps==0 and scene.started<0,"reset during lift")
	player.foot_landed.disconnect(on_contact)
	print("Trail input checks: ",fails," failures")
	return fails

func on_contact(_foot, _point, _normal, _supported):
	landings += 1
