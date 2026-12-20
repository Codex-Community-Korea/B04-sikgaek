extends "res://player/tests/check_walk.gd"

var audio_before := 0
var expected := 0

func landed(foot, position, normal, supported):
	check(foot == expected and position.is_equal_approx(target), "Landing differs from displayed target")
	check(supported and normal.y > 0.995 and p.impact.playing, "Missing contact or sound")
	count += 1

func aim_at(point: Vector3):
	var cam := get_viewport().get_camera_3d()
	var delta := cam.unproject_position(point)-cam.unproject_position(p.cursor_world)
	mouse(delta/0.45)
	await ticks(3)

func restart():
	press(KEY_R)
	await ticks(5)

func reject(point: Vector3, kind: String):
	await restart()
	await aim_at(point)
	check(not p.preview.supported, kind+" accepted")
	if kind == "Wall":
		check(absf(p.preview.normal.y)<0.01 and p.preview.normal.length()>0.9,"Ray missed wall")
	elif kind == "Void":
		check(p.preview.normal == Vector3.ZERO,"Ray missed void")
	else:
		check(p.preview.normal.y>0.995,"Edge ray missed top")
	for key in [KEY_Q,KEY_E,KEY_SPACE]:
		press(key)
		await ticks(2)
		check(p.phase == 0 and count == 0 and p.impact_count == 0, kind+" triggered step")

func descend(index: int, cuts: bool):
	expected = index
	var start_count := count
	audio_before = p.impact_count
	target = p.rig.marker.global_position
	check(p.rig.marker.visible and p.can_step(index,p.preview),"Missing step preview")
	check(absf(target.y+0.15)<0.001,"Wrong surface")
	var support: Vector3 = p.feet[1-index]
	var bottom := 10.0
	var air := false
	var contacted := false
	var before_contact := 0.0
	var initial_eye: float = p.eyes.global_position.y
	press(KEY_Q if index==0 else KEY_E)
	mouse(Vector2(-80,35))
	for frame in 100:
		await ticks(1)
		check(p.feet[1-index] == support, "Sliding support on stair")
		for leg in p.rig.legs:
			for j in 2:
				check(absf(leg[j].global_basis.y.length()-0.032-p.rig.LINK)<0.0001, "Stretched leg")
		if p.phase == p.Phase.SWING:
			check(count == start_count and p.impact_count == audio_before,"Early impact")
			if not air:
				air = true
				before_contact = p.pelvis.y
				if cuts:
					press(KEY_V)
					mouse(Vector2(125,-160))
			check(p.pelvis.y == before_contact,"Body led foot")
			var shoe: Transform3D = p.rig.legs[index][2].global_transform
			for z in [-0.144,0.0,0.144]:
				var tip := shoe*Vector3(0,0,z)
				check(tip.y >= -0.001 or tip.z < -0.18,"Shoe clipped upper tread")
		if p.phase == p.Phase.TRANSFER:
			if not contacted:
				contacted = true
				check(p.impact_count == audio_before+1 and count == start_count+1,"Impact count")
				if cuts:
					press(KEY_V)
			bottom = minf(bottom,p.pelvis.y)
		if p.phase == p.Phase.READY:
			break
	await ticks(12)
	check(air and contacted and p.phase==0,"Incomplete descent")
	check(count == start_count+1 and p.impact_count==audio_before+1,"Repeated impact")
	check(p.feet[index].is_equal_approx(target),"Unlocked foot")
	if index==0:
		check(bottom < before_contact-0.035 and p.pelvis.y < before_contact,"No weight transfer down")
		check(absf(initial_eye-p.eyes.global_position.y-0.15)<0.022,"Wrong eye height")

func run(player):
	p = player
	if not p.eyes.current:
		p.eyes.make_current()
	await restart()
	p.foot_landed.connect(landed)
	await reject(Vector3(-0.48,0.16,-0.5),"Wall")
	await reject(Vector3(1.04,-0.15,-0.55),"Void")
	await reject(Vector3(0,0,-0.11),"Toe")
	await reject(Vector3(0,-0.15,-0.25),"Heel")
	await restart()
	press(KEY_Q)
	await ticks(22)
	check(p.phase == p.Phase.SWING,"Restart timing")
	await restart()
	check(p.steps==0 and count==0 and p.impact_count==0 and p.feet[0].y > -0.001,"Restart in air")
	var original: Vector3 = p.preview.position
	await descend(0,false)
	await descend(1,false)
	await restart()
	press(KEY_V)
	await ticks(3)
	check(get_parent().get_node("Rear").current and p.preview.position == original,"Idle cut changed aim")
	await descend(0,true)
	check(p.feet[0].is_equal_approx(original),"Rear and first person differ")
	await restart()
	await aim_at(Vector3(-0.048,-0.15,-0.372))
	check(p.preview.position.distance_to(Vector3(-0.048,-0.15,-0.372))<0.003,"Rear camera ray")
	await descend(0,false)
	press(KEY_B)
	await ticks(2)
	check(get_parent().get_node("Side").current,"Debug view")
	p.eyes.make_current()
	await restart()
	var result := "Step down: %d landings / %d failures" % [count,failures]
	print(result)
	get_parent().get_node("HUD/Result").text = result
	if "--verify" in OS.get_cmdline_user_args():
		get_tree().quit(1 if failures else 0)
	queue_free()
