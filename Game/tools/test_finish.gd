extends SceneTree

# Exercise tutorial input, respawn and the last two steps without walking the full trail.
const Course = preload("res://route.gd")
var failures := 0

func _initialize():
	run.call_deferred()

func check(ok: bool, description: String):
	if not ok:
		failures += 1
		push_error(description)

func key(code: Key, pressed: bool, ctrl := false):
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.ctrl_pressed = ctrl
	event.pressed = pressed
	root.push_input(event)

func tap(code: Key, ctrl := false):
	key(code,true,ctrl)
	key(code,false,ctrl)

func walk_to(index: int, code: Key):
	var walker = current_scene.player
	walker.preview = current_scene.courtesy.stone_contact(current_scene.path.steps[index],walker)
	walker.cursor_world = walker.preview.position
	var before: int = walker.steps
	tap(code)
	for i in 45:
		await physics_frame
	check(walker.steps==before+1,"Landing on step "+str(index))

func check_tutorial(trail):
	var walker = trail.player
	var guide = trail.tutorial
	check(guide.current_key()=="E","Initial right foot")
	key(KEY_E,true)
	tap(KEY_SPACE)
	key(KEY_E,false)
	for i in 15:
		await physics_frame
	check(guide.current_key()=="E" and walker.steps==0,"Cancelled step")
	for n in 4:
		await walk_to(n,KEY_E if n%2==0 else KEY_Q)
		check(guide.current_key()==["Q","E","Q",""][n],"Guide after landing "+str(n+1))
	for side in [1,1,1,-1,-1,-1]:
		var code := KEY_A if side>0 else KEY_D
		var label := "A" if side>0 else "D"
		var before: int = guide.recovered[label]
		walker.skid = float(side)
		walker.skid_time = 0.0
		walker.sway = side*0.45
		walker.end_body = walker.pelvis
		check(guide.current_key()==(label if before<2 else ""),"Counter direction "+label)
		key(code,true)
		await physics_frame
		check(guide.recovered[label]==before,"Holding a key alone does not count")
		for i in 22:
			await physics_frame
		key(code,false)
		check(walker.skid==0 and guide.recovered[label]==mini(2,before+1),"Recovery "+label)

func run():
	change_scene_to_file("res://player/trail/MountainTrail.tscn")
	await scene_changed
	var trail = current_scene
	var screen = trail.finish_view
	var walker = trail.player
	trail.intro = 0
	for i in 5:
		await physics_frame
	check(walker.initialized and walker.eyes.current and not screen.layer.visible,"Direct start")
	await check_tutorial(trail)
	trail.started = trail.time
	walker.lift_foot()
	walker.withdraw(true)
	for i in 80:
		await physics_frame
	check(trail.started>=0 and trail._ending_falls==1,"Fall count and timer survive respawn")
	check(trail.tutorial.retired and trail.tutorial.current_key()=="","No tutorial after respawn")
	trail.time = trail.started+132.25
	for i in 2:
		var stone = trail.path.stones[trail.path.steps[-2+i]]
		walker.feet[i] = trail.path.top_at(stone,stone.point)
		if i==0:
			check(not walker.through_gate(),"One foot is not enough")
	walker.pelvis = (walker.feet[0]+walker.feet[1])*0.5+Vector3.UP*0.91
	walker.complete = walker.through_gate()
	check(walker.complete,"Both feet passed between posts")
	for i in 120:
		await physics_frame
	check(screen.lens.current and screen.layer.visible and screen.action.disabled,"Results with disabled menu")
	print("Summary ",trail.get_run_summary()," ",screen.clock.text," ",screen.falls.text)
	check(screen.clock.text=="02:12" and screen.falls.text=="1회","Records exclude cutscene")
	for arm in walker.rig.arms:
		check(arm[2].global_position.y>walker.rig.body.global_position.y+0.8,"Raised hand")
	check(walker.rig.body.global_position.z < -Course.FINISH-3.0,"Runner passed gate")
	tap(KEY_R)
	for i in 5:
		await physics_frame
	check(walker.initialized and walker.visible and walker.eyes.current and not screen.layer.visible,"Second start")
	check(trail.get_run_summary().is_empty() and trail._ending_falls==0 and trail.started<0,"Records reset")
	check(trail.tutorial.current_key()=="","R after respawn leaves tutorial off")
	tap(KEY_5,true)
	for i in 8:
		await physics_frame
	check(trail.get_node("Rear").current,"Gate preview")
	for i in 77:
		await physics_frame
	check(walker.eyes.current and trail.distance_m>116 and not walker.complete and walker.preview_legal(),"Ctrl+5 staged near gate")
	tap(KEY_Q)
	for i in 45:
		await physics_frame
	check(walker.steps==1 and not walker.complete,"First gate step")
	check(walker.preview_legal() and walker.rig.marker.visible,"Next footprint visible without moving mouse")
	# Aim beyond the last two rocks, directly at the first row of paving.
	var gate: Vector3 = trail.get_node("HanokGate").position
	var goal := gate+Vector3(0.20,-0.013,-0.86)
	var outside := goal+Vector3.RIGHT*Course.GATE_HALF_WIDTH
	check(not walker.terrain(outside+Vector3.UP,Vector3.DOWN).get("supported",false),"Outside gate posts")
	var far_hit: Dictionary = walker.terrain(goal+Vector3.UP+Vector3.FORWARD,Vector3.DOWN)
	check(not walker.can_step(1,far_hit),"Paving respects stride limit")
	var aim := InputEventMouseMotion.new()
	aim.relative = (walker.eyes.unproject_position(goal)-walker.eyes.unproject_position(walker.cursor_world))/0.6
	root.push_input(aim)
	for i in 2:
		await physics_frame
	check(walker.preview_foot()==1 and walker.rig.marker.visible,"Paving shows a right footprint")
	check(walker.rig.marker.global_position.distance_to(goal)<0.01,"Marker follows paving height")
	tap(KEY_E)
	for i in 165:
		await physics_frame
	check(walker.feet[1].distance_to(goal)<0.01,"Landed on the marked paving")
	check(walker.complete and screen.layer.visible and screen.action.disabled,"Shortcut reaches results")
	tap(KEY_5,true)
	for i in 8:
		await physics_frame
	check(not walker.complete and not screen.layer.visible and walker.can_process(),"Replay from results")
	print("Finish flow failures: ",failures)
	quit(1 if failures else 0)
