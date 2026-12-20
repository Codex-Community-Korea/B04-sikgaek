extends SceneTree

const Course = preload("res://route.gd")

func _initialize():
	run.call_deferred()

func run():
	var scene = preload("res://inspect.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	var counts = [[0,0,0,0,0],[0,0,0,0,0],[0,0,0,0,0]]
	for stone in scene.path.stones:
		counts[Course.section(stone.point.y)][stone.kind] += 1
		assert(scene.path.top_at(stone,stone.point).is_finite())
		assert(stone.kind != Course.WET or stone.point.y >= Course.STORM)
	print("Stable, loose, wet, moss, leaves: ", counts)
	assert(Course.pitch(35) < -deg_to_rad(26))
	assert(Course.pitch(42) > -deg_to_rad(10))
	for zone in 3:
		var total = counts[zone].reduce(func(a,b): return a+b)
		for kind in 5:
			assert(absf(float(counts[zone][kind])/total-Course.MIX[zone][kind]/20.0)<0.04)
	var hits = 0
	var samples = 0
	for row in range(1,1176):
		var d = row*0.1
		for lane in range(-11,12):
			var origin = Course.slope(Vector2(Course.center(d)+lane*0.1,d))+Vector3.UP
			if not scene.path.pick(origin,Vector3.DOWN).is_empty():
				hits += 1
			samples += 1
	print("Stone coverage: ",100.0*hits/samples,"%")
	assert(hits>samples*0.90)
	var encounters = 0
	scene.automatic = true
	for tick in 2100:
		var before = scene.deer.visible
		scene._process(0.1)
		if scene.deer.visible and not before:
			encounters += 1
			assert(Course.section(scene.distance_m) == 1)
		assert(scene.rain.emitting == (scene.distance_m >= Course.STORM))
	assert(encounters == 3)
	assert(scene.distance_m == Course.FINISH and not scene.automatic)
	scene.distance_m = 0
	scene._process(0.1)
	assert(not scene.rain.visible and not scene.deer.visible)
	print("PASS: 210 seconds, 3 crossings, storm, finish, reset")
	quit()
