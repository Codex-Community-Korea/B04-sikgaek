extends SceneTree

const Course = preload("res://route.gd")

func _initialize():
	run.call_deferred()

func check_cuts(path):
	var walker = preload("res://player/trail/trail_walker.gd").new()
	walker.route = path
	var flat := 0
	var cuts := [0,0]
	var landings := [0,0]
	for i in path.stones.size():
		var stone = path.stones[i]
		if not stone.active or stone.trail_profile!=0:
			continue
		if stone.kind != Course.STABLE:
			assert(stone.cut_slope == 0)
			continue
		var center = walker.contact({"index":i,"point":path.top_at(stone,stone.point)})
		assert(center.downhill == 0)
		if stone.cut_slope == 0:
			flat += 1
			continue
		var side := signf(stone.cut_slope)
		var direction := 0 if side < 0 else 1
		cuts[direction] += 1
		var p = stone.point + Vector2(side*(stone.cut_start+0.035),0)
		var top = path.top_at(stone,p)
		if not top.is_finite():
			continue
		var edge = walker.contact({"index":i,"point":top})
		if edge.supported and absf(edge.downhill)>0.1:
			assert(edge.downhill*side>0 and edge.risk>center.risk)
			assert(top.y<center.position.y)
			landings[direction] += 1
	print("Ordinary stones: ",flat," uncut, left/right cuts ",cuts,", supported slope samples ",landings)
	assert(flat>0 and landings[0]>0 and landings[1]>0)
	walker.fall_sound.free()
	walker.heartbeat.free()
	walker.free()

func run():
	var scene = preload("res://inspect.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	check_cuts(scene.path)
	var blocks = 0
	var counts = [[0,0,0,0],[0,0,0,0],[0,0,0,0]]
	for stone in scene.path.stones:
		if not stone.active or stone.trail_profile!=0:
			continue
		if stone.kind==Course.BLOCK:
			blocks += 1
			assert(absf(stone.point.x-Course.center(stone.point.y))>1.0)
			for vertex in stone.node.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				var local = stone.node.basis*vertex
				assert(stone.edge_fraction(stone.point+Vector2(local.x,-local.z))<1.0)
			var hit = scene.path.pick(Course.slope(stone.point)+Vector3.UP*2,Vector3.DOWN)
			assert(not hit.is_empty() and scene.path.stones[hit.index]==stone)
			continue
		counts[Course.section(stone.point.y)][stone.kind] += 1
		assert(scene.path.top_at(stone,stone.point).is_finite())
		assert(stone.kind != Course.WET or stone.point.y >= Course.STORM)
	assert(blocks==Course.OUTCROPS.size())
	print("Stable, loose, wet, moss / blocks: ", counts, " / ",blocks)
	# Ordinary procedural stones use weighted cells. Crafted narrower slab
	# geometry and contact have their own test_trail_sections.gd gate.
	for s in scene.path.stones:
		if not s.active or s.trail_profile!=0:
			continue
		for other in scene.path.stones:
			if not other.active or other.trail_profile!=0:
				continue
			var delta = other.point-s.point
			if other==s or delta.length_squared()>6.25:
				continue
			var weight = 0.52 if s.kind==Course.BLOCK else (-0.52 if other.kind==Course.BLOCK else 0.0)
			for v in s.boundary:
				assert(2*v.dot(delta)<delta.length_squared()+weight)
	assert(Course.pitch(35) < -deg_to_rad(26))
	assert(Course.pitch(42) > -deg_to_rad(10))
	for zone in 3:
		var total = counts[zone].reduce(func(a,b): return a+b)
		for kind in 4:
			assert(absf(float(counts[zone][kind])/total-Course.MIX[zone][kind]/20.0)<0.04)
	var hits = 0
	var samples = 0
	for row in range(1,1176):
		var d = row*0.1
		if Course.walking_profile(d-0.58)!=0 or Course.walking_profile(d+0.58)!=0:
			continue
		for lane in range(-11,12):
			var origin = Course.slope(Vector2(Course.spine(d)+lane*0.1,d))+Vector3.UP
			if not scene.path.pick(origin,Vector3.DOWN).is_empty():
				hits += 1
			samples += 1
	print("Stone coverage: ",100.0*hits/samples,"%")
	assert(hits>samples*0.72 and hits<samples*0.93)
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
