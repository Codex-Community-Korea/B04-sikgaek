extends SceneTree

const Course = preload("res://route.gd")

func _initialize():
	run.call_deferred()

func foothold(player, step_index):
	var route = player.route
	var i = route.steps[step_index]
	var stone = route.stones[i]
	var contact = player.contact({"index":i,"point":route.top_at(stone,stone.point)})
	assert(contact.supported)
	return contact

func run():
	var scene = preload("res://player/trail/MountainTrail.tscn").instantiate()
	root.add_child(scene)
	var player = scene.player
	player._initialize()
	var first = scene.path.steps.find_custom(func(i): return scene.path.stones[i].kind==Course.WET)
	assert(first>1)
	# Start two footholds before the first wet landing, then use the real swing.
	player.next = 1-first%2
	for j in [first-2,first-1]:
		var foot = 1-j%2
		player.contacts[foot] = foothold(player,j)
		player.feet[foot] = player.contacts[foot].position
		player.rig.soles[foot] = player.contacts[foot].normal
	player.pelvis = (player.feet[0]+player.feet[1])*0.5+Vector3.UP*0.91
	player.lift_foot()
	player.locked = foothold(player,first)
	assert(player.locked.wet and is_zero_approx(player.locked.risk))
	player.rig.show_target(player.locked,player.facing,true,player.moving)
	player.holding = false
	player.hover = player.feet[player.moving]
	player._begin(player.Phase.SWING)
	player._advance(player.swing_seconds*0.9)
	assert(player.wet_time_left==0 and player.fatigue==0)
	player._advance(player.swing_seconds*0.11)
	var peak = player.fatigue
	assert(is_equal_approx(peak,player.WET_IMPACT+player.stretch*0.12))
	assert(is_equal_approx(absf(player.sway),player.WET_IMPACT))
	for tick in range(1,76):
		player._physics_process(1.0/60)
		if tick==9:
			assert(is_equal_approx(player.fatigue,peak))
		if tick==30:
			assert(player.fatigue>0 and player.fatigue<peak*0.5)
		if tick>=48:
			assert(is_zero_approx(player.fatigue) and is_zero_approx(player.sway))
	assert(player.impact_count==1 and player.wet_time_left==0)
	assert(is_zero_approx(player.contacts[1-player.next].risk))
	print("PASS: single wet impact, 0.15 s delay, recovery by 0.8 s, no standing penalty")
	quit()
