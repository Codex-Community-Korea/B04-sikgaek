extends SceneTree
# Optional renderer test: godot --path Game --script res://tools/test_wildlife_choices.gd
const Course = preload("res://route.gd")
var failures := 0
func _initialize():
	call_deferred("run")
func verify(ok:bool, label:String):
	print("DUAL ",ok," ",label)
	failures+=int(not ok)
func at(world, station:int, fraction:float) -> void:
	world.distance_m=Course.CROSSINGS[station]
	world.crossing=station
	world.elapsed=Course.wildlife_warning(station)+Course.wildlife_traverse(station)*fraction
	world.update_events(0.0,world.distance_m,world.player.pelvis)
	world.stage_hazards.tick(0.0,world.distance_m,world)
func sample(world, station:int, miss:bool) -> void:
	var event=world.stage_hazards
	var p=world.player
	event.clear()
	p.reset()
	p._initialize()
	# Real imported actor, same stage/animation at each sample. Isolate moving sole from pelvis.
	p.pelvis=Vector3(99,20,99)
	p.feet.assign([Vector3(99,20,99),Vector3(98,20,99)])
	at(world,station,0.48)
	var center:Vector3=world.deer.global_position
	var frame:=Basis(Vector3.UP,world.deer.rotation.y)
	var lead:Vector3=frame*Vector3(0.8,0,0.55 if miss else 0.0)
	p.feet[0]=center+lead
	at(world,station,0.48)
	p.feet[0]=center+frame*Vector3(-0.80,0,0.55 if miss else 0.0)
	var crossing:=-1 if miss else 1
	at(world,station,0.50)
	verify(event.wildlife_contacts==maxi(crossing,0),"relative moving sole / near miss "+str([station,miss,event.wildlife_contacts]))
	at(world,station,0.50)
	verify(event.wildlife_contacts==maxi(crossing,0),"no duplicate "+str([station,miss]))
func contact_at(world, id: int, dx:=0.0) -> Dictionary:
	var rock=world.path.stones[id]
	var point: Vector3=world.path.top_at(rock,rock.point+Vector2(dx,0.0))
	return world.player.contact(world.path.pick(point+Vector3.UP*0.38,Vector3.DOWN))

func set_feet(world, a: Dictionary, b: Dictionary, foot: int):
	var p=world.player
	p.reset()
	p._initialize()
	p.contacts.assign([a,b] if foot==0 else [b,a])
	p.feet.assign([p.contacts[0].position,p.contacts[1].position])
	p.rig.soles.assign([p.contacts[0].normal,p.contacts[1].normal])
	p.rig.sole_yaws.assign([float(p.contacts[0].yaw),float(p.contacts[1].yaw)])
	p.pelvis=(p.feet[0]+p.feet[1])*0.5+Vector3.UP*0.90
	p.body_yaw=p.route_yaw(-p.pelvis.z)
	p.facing=Basis(Vector3.UP,p.body_yaw)

func encounter(world) -> void:
	var p=world.player
	var event=world.stage_hazards
	event.clear()
	var sequence: int=world.path.steps.find(Course.BOAR_CENTER_STONE)
	var moving: int=1-sequence%2
	var a:=contact_at(world,world.path.steps[sequence-2])
	var b:=contact_at(world,world.path.steps[sequence-1])
	set_feet(world,a,b,moving)
	var near: Array[Dictionary] = []
	var far: Array[Dictionary] = []
	for dx: float in [-0.22,-0.18,-0.09,0.0,0.09,0.18,0.22]:
		var center:=contact_at(world,108,dx)
		if p.can_step(moving,center):
			near.append(center)
	for dx: float in [-0.22,-0.18,-0.09,0.0,0.09,0.18,0.22]:
		var edge:=contact_at(world,559,dx)
		if p.can_step(moving,edge):
			far.append(edge)
	verify(not near.is_empty() and not far.is_empty(),"two independently legal paths before entering the animal lane")
	var blocked: Dictionary = {}
	var safe: Dictionary = {}
	print("candidate counts ",near.size(),"/",far.size())
	for fraction: float in [0.54,0.50,0.58,0.62,0.68,0.46,0.42,0.32]:
		at(world,2,fraction)
		for opt in near:
			if event.blocks_foot(opt.position,opt.index):
				blocked=opt
				break
		for opt in far:
			if p.can_step(moving,opt) and opt.position.x>0.90:
				safe=opt
				break
		if not blocked.is_empty() and not safe.is_empty():
			break
	verify(not blocked.is_empty() and not safe.is_empty(),"physical volume rejects center and leaves the separate supported path open")
	if blocked.is_empty() or safe.is_empty():
		return
	verify(not p.can_step(moving,blocked),"actual Q/E validator rejects currently occupied target")
	# A currently open target can still be crossed later by the animal. For
	# conservative waiting, check an actual earlier pair of reachable supports.
	var wait_a:=contact_at(world,world.path.steps[sequence-4])
	var wait_b:=contact_at(world,world.path.steps[sequence-3])
	set_feet(world,wait_a,wait_b,moving)
	verify(p.contacts[0].supported and p.contacts[1].supported,"both early waiting boots are on real terrain")
	event.clear()
	at(world,2,0.0)
	var feet_before: Array = p.feet.duplicate()
	for frame in 84:
		world.update_events(1.0/60.0,world.distance_m,p.pelvis)
		event.tick(1.0/60.0,world.distance_m,world)
	verify(event.wildlife_contacts==0 and p.feet==feet_before,"grounded waiting stance remains quiet over a complete traverse")
	world.elapsed=Course.wildlife_warning(2)+Course.wildlife_traverse(2)+0.02
	world.update_events(0.0,world.distance_m,p.pelvis)
	event.tick(0.0,world.distance_m,world)
	set_feet(world,a,b,moving)
	verify(event.wildlife_phase==0 and p.can_step(moving,blocked),"physical center target reopens when boar leaves")

func run():
	var world=load("res://player/trail/MountainTrail.tscn").instantiate()
	root.add_child(world)
	await physics_frame
	world.process_mode=Node.PROCESS_MODE_DISABLED
	var old:float=Course.CROSSINGS[1]-3.25
	world.distance_m=old+0.08
	world.crossing=-1
	world.update_events(1.0/60.0,old,world.player.pelvis)
	verify(world.crossing==-1 and not world.deer.visible and not world.wildlife_variants.available(Course.SNAKE),"former snake trigger and rig removed")
	var positions:Array[Vector3]=[]
	var angles:Array[float]=[]
	for t in [0.0,0.2,0.4,0.6,0.8,0.99]:
		at(world,2,t)
		positions.append(world.deer.global_position)
		angles.append(world.deer.rotation.y)
	verify(world.wildlife_variants.available(Course.BOAR) and world.wildlife_variants.current==Course.BOAR,"actual boar rig")
	var forward:=Basis(Vector3.UP,angles[0])*Vector3.RIGHT
	for i in range(1,positions.size()):
		var movement:=positions[i]-positions[i-1]
		movement.y=0
		verify(absf(angle_difference(angles[0],angles[i]))<0.005 and movement.normalized().dot(forward)>0.995,"boar forward heading "+str(i))
	for i in [0,2]:
		sample(world,i,false)
		sample(world,i,true)
	encounter(world)
	print("TOTAL FAIL ",failures)
	world.queue_free()
	await process_frame
	quit(0 if failures==0 else 2)

