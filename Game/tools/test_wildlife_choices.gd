extends SceneTree
const Course=preload("res://route.gd")
var bad := 0

func _initialize():
	call_deferred("run")

func check(ok: bool, label: String):
	print(("PASS " if ok else "FAIL ")+label)
	bad+=int(not ok)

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

func encounter(world, station: int, normal_id: int, edge_id: int, edge_shift: float):
	var p=world.player
	var events=world.stage_hazards
	var sequence: int=world.path.steps.find(normal_id)
	var moving: int=1-sequence%2
	var a:=contact_at(world,world.path.steps[sequence-2])
	var b:=contact_at(world,world.path.steps[sequence-1])
	var normal:=contact_at(world,normal_id)
	var edge:=contact_at(world,edge_id,edge_shift-float(world.path.stones[edge_id].point.x))
	var onward:=contact_at(world,world.path.steps[sequence+1])
	var species:=Course.wildlife_kind(station)
	set_feet(world,a,b,moving)
	check(p.can_step(moving,normal) and p.can_step(moving,edge),"two independently landable options from same real stance, kind "+str(species))
	world.crossing=station
	world.distance_m=-p.pelvis.z
	world.elapsed=Course.wildlife_warning(station)+Course.wildlife_traverse(station)*0.53
	world.update_events(0.0,world.distance_m,p.pelvis)
	events.tick(0.0,world.distance_m,world)
	check(events.wildlife_phase==2 and events.wildlife_species==species and world.wildlife_variants.current==species,"authoritative actor gates correct species")
	var safe:=edge if species==Course.BOAR else normal
	var blocked:=normal if species==Course.BOAR else edge
	check(not p.can_step(moving,blocked) and p.can_step(moving,safe),"occupied track alone rejected with safe track open "+str(species))
	set_feet(world,b,safe,1-moving)
	var old_contacts: int=events.wildlife_contacts
	for frame in 25:
		world.update_events(1.0/60.0,world.distance_m,p.pelvis)
		events.tick(1.0/60.0,world.distance_m,world)
	check(events.wildlife_contacts==old_contacts,"safe fork wait stays outside actual live body sweep "+str(species))
	world.elapsed=Course.wildlife_warning(station)+Course.wildlife_traverse(station)+0.02
	world.update_events(0.0,world.distance_m,p.pelvis)
	events.tick(0.0,world.distance_m,world)
	check(p.can_step(1-moving,onward),"safe fork connects to onward step after this animal clears "+str(species))
	set_feet(world,a,b,moving)
	check(events.wildlife_phase==0 and p.can_step(moving,blocked),"old route reopens after animal leaves "+str(species))

func run():
	var world=load("res://player/trail/MountainTrail.tscn").instantiate()
	root.add_child(world)
	await physics_frame
	world.process_mode=Node.PROCESS_MODE_DISABLED
	check(world.wildlife_variants.available(Course.SNAKE) and world.wildlife_variants.available(Course.BOAR),"both exact licensed team meshes loaded")
	if bad==0:
		encounter(world,1,96,370,-2.475735)
		encounter(world,2,108,559,0.965782)
	print("Wildlife branch failures ",bad)
	quit(0 if bad==0 else 4)
