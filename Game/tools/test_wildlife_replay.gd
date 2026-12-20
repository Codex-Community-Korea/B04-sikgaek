extends SceneTree
# Replay from matched real supports using the normal F7 scene and foot input.
const Course = preload("res://route.gd")
var world
var walker
var fixture
var failures := 0

func _initialize():
	call_deferred("run")

func check(ok: bool, label: String):
	print(("PASS " if ok else "FAIL ")+label)
	failures += int(not ok)

func hit(id: int, x:=NAN) -> Dictionary:
	var stone=world.path.stones[id]
	var point=world.path.top_at(stone,stone.point if is_nan(x) else Vector2(x,stone.point.y))
	return walker.contact(world.path.pick(point+Vector3.UP*0.38,Vector3.DOWN))

func pose(station: int, n: int):
	var steps=world.path.steps
	fixture.stage_pose(hit(steps[n-2]),hit(steps[n-1]),hit(steps[n]),1-n%2)
	walker.steps=n
	world.opening_feedback=0
	world.crossing=station
	world.elapsed=0.0

func fork(station: int, action: String):
	var boar:=station==2
	var n:=106 if boar else 94
	var normal:=hit(world.path.steps[n])
	var edge:=hit(559,0.965782) if boar else hit(370,-2.475735)
	var safe:=edge if boar else normal
	var danger:=normal if boar else edge
	pose(station,n)
	var start=walker.feet.duplicate()
	var events=world.stage_hazards
	var label:=("boar " if boar else "snake ")+action
	if action=="wait":
		await world.qa_ticks(160)
		check(world.crossing==-1 and walker.feet==start and events.wildlife_contacts==0 and walker.steps==n,label)
		return
	var target:=safe if action=="dodge" else danger
	var when:=Course.wildlife_warning(station)+Course.wildlife_traverse(station)*0.46
	if action=="contact":
		when=Course.wildlife_warning(station)-0.15
	await world.qa_ticks(roundi(when*60))
	world.qa_aim(target.position)
	await world.qa_ticks(2)
	world.qa_key(KEY_E)
	await world.qa_ticks(2)
	print("age ",world.elapsed," aim ",walker.preview.get("index",-1)," pos ",walker.preview.get("position")," desired ",target.position," slide ",walker.preview.get("slide")," occupied ",events.occupied_stone)
	check(walker.holding and walker.preview.get("index",-1)==target.index,label+" aimed")
	if action!="contact":
		check(events.occupied_stone==danger.index and walker.can_step(1,safe) and not walker.can_step(1,danger),label+" exclusive block")
	world.qa_key(KEY_E,false)
	var recoil:=false
	for frame in 110:
		await physics_frame
		if walker.deer_foot_check() and not recoil:
			recoil=true
			world.qa_key(KEY_E)
			check(not walker.holding,label+" input lock")
			world.qa_key(KEY_E,false)
	print("end ",walker.contacts[1].get("index")," steps ",walker.steps," contacts ",events.wildlife_contacts," recoil ",recoil)
	check(not walker.stumble and not walker.deer_foot_check() and world.crossing==-1,label+" clear")
	if action=="dodge":
		check(not recoil and events.wildlife_contacts==0 and walker.steps==n+1 and walker.contacts[1].index==safe.index,label)
	elif action=="contact":
		check(recoil and events.wildlife_contacts==1 and walker.steps==n+1 and walker.contacts[1].index==danger.index,label)
	else:
		check(recoil and events.wildlife_contacts==0 and walker.steps==n and walker.feet==start,label)

func deer():
	pose(0,86)
	var start=walker.feet.duplicate()
	await world.qa_ticks(70)
	check(world.elapsed==0 and world.stage_hazards.wildlife_phase==0,"deer waits for lift")
	world.qa_key(KEY_E)
	await world.qa_ticks(2)
	check(world.stage_hazards.wildlife_phase==1,"deer warns on lift")
	world.qa_key(KEY_SPACE)
	world.qa_key(KEY_SPACE,false)
	world.qa_key(KEY_E,false)
	await world.qa_ticks(140)
	check(world.crossing==-1 and walker.feet==start and world.stage_hazards.wildlife_contacts==0,"deer safe withdrawal")

func run():
	AudioServer.set_bus_mute(0,true)
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	world=current_scene
	walker=world.player
	await world.qa_ticks(8)
	for child in world.courtesy.get_children():
		if child.has_method("prepare_stage"):
			fixture=child
	world.automatic_rear=false
	walker.stable_camera=true
	world.intro=0
	world.qa_key(KEY_F7)
	world.qa_key(KEY_F7,false)
	check(fixture.panel.visible,"F7 menu")
	fixture.prepare_stage(1)
	check(fixture.last_stage==1 and not paused,"forest stage")
	await deer()
	for station in [1,2]:
		for action in ["wait","dodge","blocked","contact"]:
			await fork(station,action)
	print("Wildlife replay failures ",failures)
	quit(0 if failures==0 else 1)
