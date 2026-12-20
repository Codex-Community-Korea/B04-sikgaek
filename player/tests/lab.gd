extends Node3D

@export var step_down := false
@onready var player = $Player

func _ready():
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if "--verify" in OS.get_cmdline_user_args() or ProjectSettings.get_setting("flat_walk/autotest", false):
		call_deferred("verify")
	if "--side" in OS.get_cmdline_user_args() or ProjectSettings.get_setting("flat_walk/side", false):
		$Side.make_current()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("b7cbc9")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("ecf6ff")
	env.ambient_light_energy = 0.43
	player.eyes.environment = env
	$Side.environment = env
	$Rear.environment = env
	if "--rear" in OS.get_cmdline_user_args():
		$Rear.make_current()
	if step_down:
		player.rig.block($Ground,$Ground/CollisionShape3D.shape.size,"7c7967",Vector3.ZERO)
		player.rig.block($Lower,$Lower/CollisionShape3D.shape.size,"476360",Vector3.ZERO)
		player.rig.block($Wall,$Wall/CollisionShape3D.shape.size,"995a40",Vector3.ZERO)
		return
	var floor_size: Vector3 = $Ground/CollisionShape3D.shape.size
	var rig = player.rig
	rig.block($Ground, floor_size, "455956", Vector3.ZERO)
	for z in range(-20,4):
		for x in range(-6,6):
			var tint := "425551" if (x+z)%2 == 0 else "495e59"
			rig.block(self, Vector3(0.995,0.002,0.995), tint, Vector3(x+0.5,0,z+0.5))
		for side in [-1,1]:
			rig.block(self,Vector3(0.022,0.003,1),"efcf88",Vector3(side*0.85,0.001,z+0.5))
			for j in 4:
				rig.block(self,Vector3(0.11 if j == 0 else 0.05,0.003,0.012),
					"f6e7c0",Vector3(side*0.77,0.001,z+0.25*j))
			if z%2 == 0:
				rig.block(self,Vector3(0.12,0.86,0.12),"284348",Vector3(side*2,0.43,z))
				rig.block(self,Vector3(0.124,0.1,0.124),"efa956",Vector3(side*2,0.74,z))
	for side in [-1,1]:
		rig.block(self,Vector3(0.08,0.08,24),"425c5a",Vector3(side*2,0.86,-8))

func verify():
	if has_node("Check"):
		return
	$HUD/Result.text = "Running input checks..."
	var test = preload("res://player/tests/check_step.gd").new() if step_down else preload("res://player/tests/check_walk.gd").new()
	test.name = "Check"
	add_child(test)
	test.run(player)

func _input(event):
	if has_node("Check") and event.device != $Check.REPLAY_DEVICE and event is InputEventMouseMotion:
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_T:
				call_deferred("verify")
			KEY_V:
				if $Rear.current:
					player.eyes.make_current()
				else:
					$Rear.make_current()
			KEY_B:
				if $Side.current:
					player.eyes.make_current()
				else:
					$Side.make_current()
			KEY_ESCAPE:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED

func _physics_process(_delta):
	# Parent runs before the player. Set both observer cameras before the
	# first aim ray, including the first physics tick after a restart.
	var center: Vector3 = player.pelvis if player.initialized else player.spawn.origin + Vector3.UP*player.STANDING_HEIGHT
	center += Vector3(0,0,-0.15)
	$Side.global_position = center + Vector3(3.0,0.52,0.74)
	$Side.look_at(center)
	$Rear.global_position = center + Vector3(2.42,1.44,1.16)
	$Rear.look_at(center - Vector3.UP*0.07)

func _process(_delta):
	if not player.initialized:
		return
	var hint := "Q / E"
	if player.phase != player.Phase.READY:
		hint = ["", "LOAD", "SWING", "TRANSFER"][player.phase]
	elif player.can_step(0, player.preview) and not player.can_step(1, player.preview):
		hint = "Q   LEFT"
	elif player.can_step(1, player.preview) and not player.can_step(0, player.preview):
		hint = "E   RIGHT"
	elif not player.can_step(0, player.preview) and not player.can_step(1, player.preview):
		hint = "OUT OF REACH"
	$HUD/Hint.text = "%s    /    %02d    ·    %s\nQ  Left    E  Right    Space  Step    Shift  Fine aim\nV  Rear    B  Side    R  Reset    T  Test    Esc  Mouse" % ["STEP  15 cm" if step_down else "FLAT WALK",player.steps,hint]
