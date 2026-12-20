extends Node3D

signal foot_landed(foot: int, position: Vector3, normal: Vector3, supported: bool)

const STANDING_HEIGHT := 0.967
const StepSounds = preload("res://player/step_sound.gd")
const Boots = preload("res://player/boot_contact_bank.gd")

enum Phase { READY, LOAD, SWING, TRANSFER }
@export_flags_3d_physics var ground_mask := 1
@export var swing_seconds := 0.36
@export var transfer_seconds := 0.29
@export var compression := 0.047
@export_group("First person")
@export_range(55.0, 85.0) var look_down_degrees := 78.0
@export_range(0.15, 0.5) var eye_forward := 0.445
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
var last_aim := Vector2.ZERO
var cursor_world := Vector3.ZERO
var need_target := true
var floor_height := 0.0
var start_floor := 0.0
var impact_count := 0
var contact_voices: Array[AudioStreamPlayer3D] = []
var last_landing_audio := ""
var last_landing_family := ""
var pending := 0
var precise := false
var locked: Dictionary = {}
var start_body: Vector3
var end_body: Vector3
var long_stride := false
var facing: Basis
var spawn: Transform3D
var initialized := false

func _ready():
	spawn = global_transform
	facing = spawn.basis.orthonormalized()
	impact.stream = StepSounds.make_sound()
	Boots.prepare()
	for i in 4:
		var voice := AudioStreamPlayer3D.new()
		voice.name = "BootContact"+str(i)
		voice.unit_size = 1.62
		voice.max_distance = 12.0
		add_child(voice)
		contact_voices.append(voice)

func _exit_tree():
	if is_instance_valid(impact):
		impact.stop()
		impact.stream = null
	for voice in contact_voices:
		if is_instance_valid(voice):
			voice.stop()
			voice.stream = null

func reset():
	initialized = false
	pending = 0
	phase = Phase.READY
	next = -1
	steps = 0
	impact_count = 0
	need_target = true
	last_aim = Vector2.ZERO
	aim = Vector2.ZERO
	preview = {}
	locked = {}
	impact.stop()
	last_landing_audio = ""
	last_landing_family = ""
	for voice in contact_voices:
		voice.stop()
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
	floor_height = feet[0].y
	pelvis = spawn.origin + Vector3.UP * STANDING_HEIGHT
	eyes.global_transform = Transform3D(facing * Basis(Vector3.RIGHT, deg_to_rad(-look_down_degrees)),
		_eye_target())
	initialized = contacts[0].supported and contacts[1].supported

func _eye_target() -> Vector3:
	# Use planted locations, never the moving shoe, to stabilize lateral sway.
	var mid: Vector3 = (contacts[0].position + contacts[1].position) * 0.5
	var weight := facing.inverse() * (pelvis - mid)
	weight.x *= lateral_follow
	weight.y = floor_height + 1.60 + (pelvis.y - floor_height - STANDING_HEIGHT) * impact_follow - mid.y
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
	if absf(offset.y) > 0.005 and (absf(offset.y + 0.15) > 0.005 or offset.z < -0.405):
		return false
	return width >= 0.14 and width <= 0.49 \
		and offset.z <= -0.06 and offset.length() <= 0.84 and hit.normal.y > 0.995

func ray_contact(camera: Camera3D, pixel: Vector2) -> Dictionary:
	var origin := camera.project_ray_origin(pixel)
	var end := origin + camera.project_ray_normal(pixel)*12.0
	var query := PhysicsRayQueryParameters3D.create(origin,end,ground_mask)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return {"position": end, "normal": Vector3.ZERO, "supported": false}
	var point: Vector3 = hit.position
	var valid: bool = hit.normal.y >= 0.995
	if valid:
		# Heel, toe and both outer edges must be coplanar with the centre.
		for offset in [Vector3(0,0,-0.145), Vector3(0,0,0.145),
				Vector3(0.058,0,0), Vector3(-0.058,0,0)]:
			var sample := sample_ground(point + facing*offset)
			if not sample.supported or sample.normal.y < 0.995 or absf(sample.position.y-point.y)>0.004:
				valid = false
				break
	return {"position": point, "normal": hit.normal, "supported": valid}

func _aim():
	# Reproject the last world hit only when the mouse moves. Cutting cameras
	# cannot replace a preview, even while the eyes settle after a transfer.
	if not need_target and aim == last_aim:
		return
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return
	var size := get_viewport().get_visible_rect().size
	if need_target:
		var support := spawn.origin if next == -1 else feet[1-next]
		var lateral := 0.0 if next == -1 else (-0.24 if next == 0 else 0.24)
		var hint := support + facing * Vector3(lateral,0,-0.43)
		var below := sample_ground(hint)
		if below.supported and below.position.y < support.y - 0.1:
			hint = support + facing * Vector3(lateral,-0.15,-0.36)
		cursor_world = hint
		need_target = false
	var pixel := camera.unproject_position(cursor_world) + (aim-last_aim)*size.y
	last_aim = aim
	preview = ray_contact(camera,pixel)
	cursor_world = preview.position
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
	var dip := _absorption(elapsed / transfer_seconds) if phase == Phase.TRANSFER else 0.0
	rig.pose(pelvis, feet, facing, delta, swing, dip)
	if phase == Phase.READY:
		_aim()

func _stance(center: Vector3, height: float, include_target: bool) -> Vector3:
	center.y = height
	for i in 2:
		center.y = minf(center.y, rig.max_hip_y(center, feet[i], i, facing))
	if include_target:
		center.y = minf(center.y, rig.max_hip_y(center, locked.position, moving, facing))
	return center

func _use_long_stride(support: Vector3) -> bool:
	return support.distance_to(locked.position)>0.56

func _begin(state: Phase):
	phase = state
	elapsed = 0
	start_body = pelvis
	var support := feet[1-moving]
	if state == Phase.LOAD:
		long_stride = _use_long_stride(support)
		var center := feet[moving].lerp(support,0.84)
		if long_stride:
			center = feet[moving].lerp(support,0.70)
		if locked.position.y < support.y - 0.1:
			# Lean over the planted toe, keeping the hip within both leg lengths.
			center -= facing.z*0.096
		end_body = _stance(center,support.y+0.90,not long_stride)
	elif state == Phase.SWING and long_stride:
		end_body = support.lerp(locked.position,0.43)
		end_body.y = support.y+0.88
	elif state == Phase.TRANSFER:
		start_floor = floor_height
		end_body = _stance(support.lerp(feet[moving],0.61 if long_stride else 0.72),feet[moving].y+0.93,false)

func _absorption(t: float) -> float:
	return smoothstep(0.0,0.32,t) * (1.0-smoothstep(0.32,1.0,t))

func play_landing_contact():
	impact.global_position = locked.position
	# The old 'forest' tag identifies loose/soft stony tread, not an audio asset.
	var on_gravel: bool = locked.get("sound_surface","")=="forest"
	var wet_stone: bool = locked.get("wet",false)
	var stream: AudioStreamWAV = Boots.sample(on_gravel,impact_count)
	last_landing_family = ("gravel" if on_gravel else "stone") if stream else "fallback_rock"
	last_landing_audio = stream.resource_path if stream else "procedural_rock"
	var voice: AudioStreamPlayer3D = impact
	if stream and not contact_voices.is_empty():
		var first := posmod(impact_count,contact_voices.size())
		voice = contact_voices[first]
		# A new foot should not cut the end of the previous contact.
		for i in contact_voices.size():
			var option := contact_voices[(first+i)%contact_voices.size()]
			if not option.playing:
				voice = option
				break
		voice.stream = stream
		voice.global_position = locked.position
		voice.pitch_scale = Boots.pitch(impact_count,wet_stone)
		voice.volume_db = Boots.gain(impact_count,on_gravel,wet_stone)
	if DisplayServer.get_name()!="headless":
		voice.play()

func _advance(delta: float):
	elapsed += delta
	match phase:
		Phase.LOAD:
			var duration := 0.28 if absf(start_body.y-end_body.y)>0.06 else 0.12
			var t := minf(elapsed / duration, 1)
			pelvis = start_body.lerp(end_body, smoothstep(0, 1, t))
			if t >= 1:
				contacts[moving].supported = false
				_begin(Phase.SWING)
		Phase.SWING:
			var t := minf(elapsed / swing_seconds, 1)
			var origin: Vector3 = contacts[moving].position
			if origin.y - locked.position.y > 0.1:
				# Finish horizontal travel before lowering the heel below the lip.
				feet[moving] = origin.lerp(locked.position,smoothstep(0,0.72,t))
				feet[moving].y = lerpf(origin.y,locked.position.y,smoothstep(0.68,1.0,t))
			else:
				feet[moving] = origin.lerp(locked.position, smoothstep(0, 1, t))
			feet[moving].y += 0.105 * sin(PI*t)**2
			if long_stride:
				var center := start_body.lerp(end_body,smoothstep(0.20,1,t))
				pelvis = _stance(center,center.y,false)
			if t >= 1:
				feet[moving] = locked.position
				contacts[moving] = locked.duplicate()
				steps += 1
				next = 1-moving
				rig.landed()
				_begin(Phase.TRANSFER)
				play_landing_contact()
				impact_count += 1
				foot_landed.emit(moving, locked.position, locked.normal, locked.supported)
		Phase.TRANSFER:
			var t := minf(elapsed / transfer_seconds, 1)
			pelvis = start_body.lerp(end_body, smoothstep(0, 1, t))
			floor_height = lerpf(start_floor,feet[moving].y,smoothstep(0,1,t))
			pelvis.y -= compression * _absorption(t)
			if t >= 1:
				aim = Vector2.ZERO
				last_aim = Vector2.ZERO
				need_target = true
				_begin(Phase.READY)
