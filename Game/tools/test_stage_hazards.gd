extends SceneTree

const Course = preload("res://route.gd")
var failures := 0

func _initialize():
	call_deferred("run")

func check(value: bool, label: String):
	print(("OK " if value else "FAIL ")+label)
	failures += int(not value)

func plant_fixture(scene, n: int):
	var player = scene.player
	player.reset()
	player._initialize()
	player.rig.sole_yaws.clear()
	player.rig.sole_yaws.resize(2)
	for j in [n-2,n-1]:
		var i: int = scene.path.steps[j]
		var stone = scene.path.stones[i]
		var foot: int = 1-j%2
		var point: Vector3 = scene.path.top_at(stone,stone.point)
		var contact: Dictionary = player.contact({"index":i,"point":point})
		check(contact.supported,"fixture actual support "+str(i))
		player.contacts[foot] = contact
		player.feet[foot] = contact.position
		player.rig.soles[foot] = contact.normal
		player.rig.sole_yaws[foot] = contact.yaw
	player.next = 1-n%2
	player.pelvis = (player.feet[0]+player.feet[1])*0.5+Vector3.UP*0.90
	player.body_yaw = player.route_yaw(-player.pelvis.z)
	player.facing = Basis(Vector3.UP,player.body_yaw)

func wildlife(scene):
	var player = scene.player
	var event = scene.stage_hazards
	var d: float = Course.CROSSINGS[0]
	var slot := roundi(d/Course.SPACING)-1
	plant_fixture(scene,slot)
	var id: int = scene.path.steps[slot]
	var stone = scene.path.stones[id]
	var p: Vector3 = scene.path.top_at(stone,stone.point)
	var point: Dictionary = player.contact({"index":id,"point":p})
	var foot: int = player.next
	check(player.can_step(foot,point),"wildlife step is legal without wildlife")
	scene.crossing = -1
	scene.distance_m = d-3.15
	scene.update_events(1.0/60.0,d-3.3,player.pelvis)
	event.tick(1.0/60.0,d-3.3,scene)
	var waiting: float = event.crossing_time(1.0/60.0,scene)
	check(scene.crossing==0 and event.wildlife_phase==0 and event.rustle_count==0 and is_zero_approx(waiting),"distant deer quietly waits on its verge with no false warning")
	scene.distance_m = d-1.22
	check(event.crossing_time(1.0/60.0,scene)==0.0 and event.rustle_count==0,"near stationary pair does not provoke deer")
	player.lift_foot(foot)
	var ready: float = event.crossing_time(1.0/60.0,scene)
	scene.update_events(ready,scene.distance_m,player.pelvis)
	event.tick(ready,scene.distance_m,scene)
	check(ready>0.0 and event.wildlife_phase==1 and event.rustle_count==1 and event.find_children("*","Label3D",true,false).is_empty(),"actual foot lift begins the committed warning")
	player.withdraw(false)
	var crossing_o: float = Course.center(d)
	var t := clampf((p.x-crossing_o+2.4)/4.8,0.02,0.98)
	scene.elapsed = Course.DEER_WARNING+Course.DEER_TRAVERSE*t
	scene.update_events(0.0,scene.distance_m,player.pelvis)
	event.tick(0.0,scene.distance_m,scene)
	check(event.wildlife_phase==2 and event.blocks_foot(event.wildlife_point),"visible crossing transiently rejects the actual occupied footprint")
	check(not event.blocks_foot(event.wildlife_point+Vector3(0.65,0.0,0.0)) and not event.blocks_foot(event.wildlife_point+Vector3.UP) and not player.stumble and player.steps==0,"adjacent or distinct-height alignment is left alone")
	scene.elapsed = Course.DEER_WARNING+Course.DEER_TRAVERSE+0.02
	scene.update_events(0.0,scene.distance_m,player.pelvis)
	event.tick(0.0,scene.distance_m,scene)
	check(event.wildlife_phase==0 and player.can_step(foot,point),"same landing reopens when animal moves on")
	check(event.wildlife_contacts==0,"safe warning, standing outside sweep and clear cause no physical contact")
	check(Course.CROSSINGS.size()==4 and Course.deer_warning(1)>=0.80 and Course.deer_warning(2)<=1.00,"four spaced encounters with short but readable warning")
	check(Course.deer_lane(0,0.0).y-Course.deer_lane(0,1.0).y>2.4,"fixed diagonal heads toward the approach, not a sideways prop")
	for here in Course.CROSSINGS:
		for bay in scene.courtesy.bays:
			check(absf(here-bay.meters)>2.0,"crossing %.2fm kept apart from courtesy bay %.2fm"%[here,bay.meters])
	# Wait on genuinely supported route stones as the same actor sweeps the lane.
	plant_fixture(scene,slot+1)
	scene.crossing = 0
	scene.distance_m = d
	scene.elapsed = Course.DEER_WARNING
	scene.update_events(0.0,d,player.pelvis)
	event.tick(0.0,d,scene)
	var before: Array = player.feet.duplicate()
	for i in 73:
		scene.update_events(1.0/60.0,d,player.pelvis)
		event.tick(1.0/60.0,d,scene)
	check(event.wildlife_contacts==1 and player.deer_foot_check(),"greedy stance inside the live sweep briefly locks another step")
	check(player.feet==before and not player.stumble and player.skid==0.0,"deer cannot move supported feet or force a fall")
	for i in 36:
		player.feedback(1.0/60.0)
	check(is_zero_approx(player.wildlife_recoil_age) and not player.deer_foot_check(),"brace automatically settles and true step input unlocks")
	event.clear()
	check(event.wildlife_contacts==0 and event.prior_deer==Vector3.INF,"reset removes old sweep and contact counter")

func gust_sample(scene, oppose: bool) -> float:
	plant_fixture(scene,139)
	var p = scene.player
	var event = scene.stage_hazards
	event.clear()
	scene.distance_m = 78.72
	event.tick(1.0/60.0,78.65,scene)
	check(event.gust_phase==1 and event.gust_side<0.0 and is_zero_approx(p.wind_pressure) and scene.rain.direction.x<0.0,
		"leftward rain warning before any force")
	for i in 50:
		event.tick(1.0/60.0,scene.distance_m,scene)
	check(event.gust_phase==2,"predictable warning ends after about 0.83s")
	for i in 26:
		event.tick(1.0/60.0,scene.distance_m,scene)
	check(p.wind_pressure< -0.85 and not p.stumble and absf(p.sway)<0.01 and p.feet[0]==p.contacts[0].position and p.feet[1]==p.contacts[1].position,
		"full gust leaves planted feet safe")
	var idx: int = scene.path.steps[139]
	var stone = scene.path.stones[idx]
	p.cursor_world = scene.path.top_at(stone,stone.point)
	p.lift_foot()
	if oppose:
		p.right = true
	for i in 16:
		event.tick(1.0/60.0,scene.distance_m,scene)
		p.balance_foot(1.0/60.0)
	var signed_sway: float = p.sway * event.gust_side
	check(not p.stumble,"first gust is recoverable, not random fall")
	return signed_sway

func run():
	var scene = load("res://player/trail/MountainTrail.tscn").instantiate()
	root.add_child(scene)
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	wildlife(scene)
	var unopposed := gust_sample(scene,false)
	var opposed := gust_sample(scene,true)
	print("Signed held-foot sway into gust: ",unopposed," -> ",opposed)
	check(unopposed-opposed>0.26,"opposing input materially relieves held-foot pressure")
	var event = scene.stage_hazards
	event.clear()
	scene.distance_m = 91.52
	event.tick(1.0/60.0,91.48,scene)
	check(event.gust_phase==1 and event.gust_side>0 and scene.rain.direction.x>0,"second location mirrors direction")
	scene.distance_m = 101.75
	event.tick(1.0/60.0,101.72,scene)
	check(event.gust_phase==0 and is_zero_approx(event.pressure),"gust ends before stair segment")
	print("Stage fixture failures ",failures)
	quit(0 if failures==0 else 1)
