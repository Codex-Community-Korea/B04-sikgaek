extends Node

const REPLAY_DEVICE := 77

var p
var count := 0
var failures := 0
var max_delta := 0.0
var target: Vector3
var last_eye: Vector3

func check(ok: bool, message: String):
	if not ok:
		failures += 1
		push_error(message)

func press(code: Key):
	var event := InputEventKey.new()
	event.device = REPLAY_DEVICE
	event.physical_keycode = code
	event.pressed = true
	get_viewport().push_input(event)
	event = event.duplicate()
	event.pressed = false
	get_viewport().push_input(event)

func mouse(offset: Vector2):
	var event := InputEventMouseMotion.new()
	event.device = REPLAY_DEVICE
	event.relative = offset
	get_viewport().push_input(event)

func ticks(n: int):
	for i in n:
		await get_tree().physics_frame

func landed(foot, position, normal, supported):
	check(foot == count%2 and position.is_equal_approx(target), "Unexpected landing")
	check(supported and normal.y > 0.99 and p.impact.playing, "Contact or audio missing")
	count += 1

func check_view():
	# A point inside the frustum can still be hidden behind an oversized joint.
	var eye: Vector3 = p.eyes.global_position
	var target_point: Vector3 = p.rig.marker.global_position
	check(p.eyes.is_position_in_frustum(target_point), "Aim outside camera")
	for limb in p.rig.legs + p.rig.arms:
		for piece in limb:
			if piece is MeshInstance3D:
				var hit = piece.get_aabb().intersects_segment(piece.to_local(eye), piece.to_local(target_point))
				check(hit == null, "Limb occludes default aim")
	for leg in p.rig.legs:
		var knee = leg[3]
		var size: Vector3 = knee.global_basis.get_scale() * knee.get_aabb().size
		check(size.length() > 0.18 and size.length() < 0.36, "Knee exceeds expected size")

func run(player):
	p = player
	press(KEY_R)
	await ticks(4)
	check_view()
	var initial = p.feet.duplicate()
	var shift := InputEventKey.new()
	shift.keycode = KEY_SHIFT
	shift.device = REPLAY_DEVICE
	shift.pressed = true
	get_viewport().push_input(shift)
	mouse(Vector2(0,12))
	var fine: float = p.aim.y
	shift = shift.duplicate()
	shift.pressed = false
	get_viewport().push_input(shift)
	mouse(Vector2(0,12))
	check(fine > 0 and is_equal_approx(p.aim.y,4*fine), "Fine aim sensitivity")
	press(KEY_R)
	await ticks(3)
	for i in 2:
		press(KEY_SPACE)
		await ticks(52)
		check(p.steps == i+1 and p.next == 1-i, "Space alternation")
	press(KEY_R)
	await ticks(4)
	for i in 2:
		check(p.eyes.is_position_in_frustum(p.rig.arms[i][2].global_position), "Hand outside view")
		check(p.eyes.is_position_in_frustum(p.feet[i]), "Boot outside view")
	p.foot_landed.connect(landed)
	press(KEY_Q)
	press(KEY_E)
	await ticks(3)
	check(p.phase == 0, "Chord accepted")
	var screen_height := get_viewport().get_visible_rect().size.y
	mouse(Vector2(0,-screen_height))
	await ticks(3)
	for code in [KEY_Q,KEY_E,KEY_SPACE]:
		press(code)
		await ticks(3)
		check(p.phase == 0, "Out of range accepted")
	press(KEY_R)
	await ticks(4)
	for i in 10:
		var code := KEY_Q if i%2 == 0 else KEY_E
		var support: Vector3 = p.feet[1-i%2]
		if i > 0:
			press(KEY_E if i%2 == 0 else KEY_Q)
			await ticks(2)
			check(p.phase == 0, "Same foot accepted")
		if i > 0:
			var before: Vector3 = p.preview.position
			mouse(Vector2(-1 if i%2 == 0 else 1, 1) * screen_height * 0.025)
			await ticks(2)
			check(before.distance_to(p.preview.position) > 0.01, "Aim did not move")
		check_view()
		target = p.rig.marker.global_position - Vector3.UP * 0.004
		last_eye = p.eyes.global_position
		press(code)
		press(code)
		await ticks(2)
		mouse(Vector2(220,200))
		press(KEY_E if i%2 == 0 else KEY_Q)
		var frozen = null
		for frame in 90:
			check(p.feet[1-i%2] == support, "Support slid")
			check(p.rig.legs[1-i%2][2].global_position.is_equal_approx(support), "Boot slid")
			for limb in p.rig.arms + p.rig.legs:
				for mesh in limb:
					check(mesh.global_transform.is_finite(), "Invalid rig transform")
			max_delta = maxf(max_delta,last_eye.distance_to(p.eyes.global_position))
			last_eye = p.eyes.global_position
			if p.phase == p.Phase.SWING:
				if frozen == null:
					frozen = p.pelvis
				check(frozen == p.pelvis and count == i, "Early transfer or signal")
			if p.phase == 0:
				break
			await ticks(1)
		check(count == i+1 and p.phase == 0 and frozen != null, "Incomplete step")
		await ticks(8)
	check(max_delta < 0.05, "Camera jump")
	press(KEY_Q)
	await ticks(14)
	press(KEY_R)
	await ticks(5)
	check(p.steps == 0 and p.feet == initial and count == 10, "Reset failed")
	var result := "%d landings   /   %d failures   /   %.1f mm max camera step" % [count,failures,max_delta*1000]
	print(result)
	get_parent().get_node("HUD/Result").text = result
	if "--verify" in OS.get_cmdline_user_args():
		get_tree().quit(1 if failures else 0)
	queue_free()
