extends Node3D

signal foot_landed(foot: int, position: Vector3, normal: Vector3, supported: bool)

enum Phase { READY, LOAD, SWING, TRANSFER }
@export_flags_3d_physics var ground_mask := 1
@export var swing_seconds := 0.36
@export var transfer_seconds := 0.29
@export var compression := 0.047
@export_group("First person")
@export_range(55.0, 85.0) var look_down_degrees := 76.0
@export_range(0.15, 0.5) var eye_forward := 0.37
@export_range(5.0, 24.0) var camera_response := 12.0
@export_range(0.0, 1.0) var impact_follow := 0.38
@export_range(0.0, 1.0) var lateral_follow := 0.55

@onready var eyes: Camera3D = $Eyes
@onready var rig = $Rig
@onready var impact: AudioStreamPlayer3D = $Impact

var contacts: Array[Dictionary] = []
var feet: Array[Vector3] = []
var pelvis: Vector3
var preview: Dictionary = {}
var phase := Phase.READY
var next := -1
var moving := 0
var elapsed := 0.0
var steps := 0
var aim := Vector2.ZERO
var pending := 0
var precise := false
var locked: Dictionary = {}
var start_body: Vector3
var facing: Basis
var spawn: Transform3D
var initialized := false

func _ready():
	spawn = global_transform
	facing = spawn.basis.orthonormalized()
	impact.stream = preload("res://player/step_sound.gd").make_sound()

func reset():
	initialized = false
	pending = 0
	phase = Phase.READY
	next = -1
	steps = 0
	aim = Vector2.ZERO
	preview = {}
	locked = {}
	impact.stop()
	rig.reset_pose()

func sample_ground(point: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(
		point + Vector3.UP * 0.3, point + Vector3.DOWN * 0.3, ground_mask)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return {"position": hit.get("position", point), "normal": hit.get("normal", Vector3.ZERO),
		"supported": not hit.is_empty()}

func _initialize():
	contacts = [sample_ground(spawn * Vector3(-0.15, 0, 0)),
		sample_ground(spawn * Vector3(0.15, 0, 0))]
	feet = [contacts[0].position, contacts[1].position]
	pelvis = spawn.origin + Vector3.UP * 0.91
	eyes.global_transform = Transform3D(facing * Basis(Vector3.RIGHT, deg_to_rad(-look_down_degrees)),
		_eye_target())
	initialized = contacts[0].supported and contacts[1].supported

func _eye_target() -> Vector3:
	# Use planted locations, never the moving shoe, to stabilize lateral sway.
	var mid: Vector3 = (contacts[0].position + contacts[1].position) * 0.5
	var weight := facing.inverse() * (pelvis - mid)
	weight.x *= lateral_follow
	weight.y = 1.60 + (weight.y - 0.91) * impact_follow
	weight.z -= eye_forward
	return mid + facing * weight

func _unhandled_input(event):
	if event is InputEventKey and event.keycode == KEY_SHIFT:
		precise = event.pressed
	if event is InputEventMouseMotion and phase == Phase.READY:
		var sensitivity := 0.15 if precise else 0.45
		aim += sensitivity * event.relative / get_viewport().get_visible_rect().size.y
		aim = aim.clamp(Vector2(-0.48, -0.45), Vector2(0.48, 0.45))
	if event is InputEventKey and event.pressed and not event.echo:
		var key = event.physical_keycode if event.physical_keycode else event.keycode
		if key == KEY_R:
			reset()
		elif initialized and phase == Phase.READY and key in [KEY_Q, KEY_E, KEY_SPACE]:
			# Freeze the displayed hit on key-down. Reject chords in the same tick.
			if pending == 0:
				locked = preview.duplicate()
			if key == KEY_SPACE:
				pending |= 1 if can_step(0, locked) else 2
			else:
				pending |= 1 if key == KEY_Q else 2
			if Input.is_physical_key_pressed(KEY_Q) and Input.is_physical_key_pressed(KEY_E):
				pending = 3

func can_step(i: int, hit: Dictionary) -> bool:
	if hit.is_empty() or not hit.supported or (next != -1 and next != i):
		return false
	var offset: Vector3 = facing.inverse() * (hit.position - feet[1-i])
	var width := offset.x * (-1 if i == 0 else 1)
	return width >= 0.14 and width <= 0.42 and abs(offset.y) < 0.025 \
		and offset.z <= -0.06 and offset.length() <= 0.64 and hit.normal.y > 0.995

func _aim():
	# Relative mouse movement on the first-person image plane, even in spectator view.
	var size := get_viewport().get_visible_rect().size
	var support := spawn.origin if next == -1 else feet[1-next]
	var lateral := 0.0 if next == -1 else (-0.24 if next == 0 else 0.24)
	var center := eyes.unproject_position(support + facing * Vector3(lateral, 0, -0.43))
	var pixel := center + aim * size.y
	var ray := eyes.project_ray_normal(pixel)
	var point = Plane(Vector3.UP, support.y).intersects_ray(eyes.global_position, ray)
	preview = sample_ground(point) if point != null else {}
	var valid := can_step(0, preview) or can_step(1, preview)
	rig.show_target(preview, facing, valid, next)

func _physics_process(delta):
	if not initialized:
		_initialize()
		if not initialized:
			return
	if pending:
		var i := pending - 1
		pending = 0
		if i < 2 and can_step(i, locked):
			moving = i
			_begin(Phase.LOAD)
	if phase != Phase.READY:
		_advance(delta)
	eyes.global_position = eyes.global_position.lerp(
		_eye_target(), 1.0 - exp(-camera_response * delta))
	var swing := Vector2.ZERO
	if phase == Phase.SWING:
		swing[moving] = elapsed / swing_seconds
	var dip := sin(PI * pow(elapsed / transfer_seconds, 0.72)) if phase == Phase.TRANSFER else 0.0
	rig.pose(pelvis, feet, facing, delta, swing, dip)
	if phase == Phase.READY:
		_aim()

func _begin(state: Phase):
	phase = state
	elapsed = 0
	start_body = pelvis

func _advance(delta: float):
	elapsed += delta
	var support := feet[1-moving]
	match phase:
		Phase.LOAD:
			var t := minf(elapsed / 0.11, 1)
			var center := feet[moving].lerp(support, 0.76)
			pelvis = start_body.lerp(center + Vector3.UP * 0.90, smoothstep(0, 1, t))
			if t >= 1:
				contacts[moving].supported = false
				_begin(Phase.SWING)
		Phase.SWING:
			var t := minf(elapsed / swing_seconds, 1)
			feet[moving] = contacts[moving].position.lerp(locked.position, smoothstep(0, 1, t))
			feet[moving].y += 0.12 * sin(PI * t) * (1.0 + 0.16 * cos(PI*t))
			if t >= 1:
				feet[moving] = locked.position
				contacts[moving] = locked.duplicate()
				steps += 1
				next = 1-moving
				rig.landed()
				_begin(Phase.TRANSFER)
				impact.global_position = locked.position
				impact.play()
				foot_landed.emit(moving, locked.position, locked.normal, locked.supported)
		Phase.TRANSFER:
			var t := minf(elapsed / transfer_seconds, 1)
			var center := support.lerp(feet[moving], 0.76)
			pelvis = start_body.lerp(center + Vector3.UP * 0.91, smoothstep(0, 1, t))
			pelvis.y -= compression * sin(PI * pow(t, 0.72))
			if t >= 1:
				aim = Vector2.ZERO
				_begin(Phase.READY)
