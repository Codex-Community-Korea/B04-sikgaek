extends SceneTree

const Course = preload("res://route.gd")
var failures := 0

func _initialize():
	call_deferred("run")

func expect(ok: bool, message: String):
	print(("OK " if ok else "FAIL ")+message)
	failures += int(not ok)

func run():
	var world = load("res://player/trail/MountainTrail.tscn").instantiate()
	root.add_child(world)
	world.process_mode = Node.PROCESS_MODE_DISABLED
	var visual = world.deer.get_node_or_null("WaterDeerVisual")
	var controller = world.water_deer_visual
	expect(visual!=null and controller.mixer!=null,"licensed teammate GLB is the active visual, not fallback")
	if visual==null or controller.mixer==null:
		quit(1)
		return
	var skeletons: Array[Node] = visual.find_children("*","Skeleton3D",true,false)
	expect(skeletons.size()==1 and (skeletons[0] as Skeleton3D).get_bone_count()>8,"skinned quadruped imported with bones")
	var meshes: Array[Node] = visual.find_children("*","MeshInstance3D",true,false)
	expect(meshes.size()>=1,"actual team mesh imported")
	expect(visual.find_children("*","CollisionObject3D",true,false).is_empty(),"visual team model adds no route collider")
	var at: float = Course.CROSSINGS[0]
	world.crossing=0
	world.distance_m=at-1.2
	var camera_before := root.get_camera_3d()
	var samples: Array[Vector2] = []
	for item in [Vector2(0.20,0),Vector2(0.78,1),Vector2(1.12,2),Vector2(1.60,1)]:
		world.elapsed=Course.DEER_WARNING*minf(item.x/0.55,1.0)+Course.DEER_TRAVERSE*clampf((item.x-0.55)/1.30,0.0,1.0)
		world.update_events(0.0,world.distance_m,Course.slope(Vector2(Course.center(world.distance_m),world.distance_m)))
		world.stage_hazards.tick(0.0,world.distance_m,world)
		var clip: StringName = [&"Alert",&"Run",&"Leap"][int(item.y)]
		expect(world.deer.visible and controller.mixer.current_animation==clip and root.get_camera_3d()==camera_before,
			"same visible crossing actor uses "+String(clip)+" in-place without switching camera")
		samples.append(Vector2(world.deer.position.x,world.deer.position.z))
	expect(samples[0].x<samples[1].x and samples[1].x<samples[2].x and samples[2].x<samples[3].x and samples[3].y-samples[0].y>1.6,
		"actual course slot, same crossing direction")
	world.elapsed=Course.DEER_WARNING+Course.DEER_TRAVERSE+0.02
	world.update_events(0.0,world.distance_m,Vector3.ZERO)
	world.stage_hazards.tick(0.0,world.distance_m,world)
	expect(not world.deer.visible and not controller.mixer.is_playing() and world.stage_hazards.wildlife_phase==0,
		"after clear model and animation exit, same gameplay state")
	print("Water deer failures ",failures)
	quit(0 if failures==0 else 1)
