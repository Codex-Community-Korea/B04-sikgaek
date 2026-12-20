extends "res://player/walker.gd"

const Course = preload("res://player/trail/team/route.gd")
const MAX_SPAN := 1.04
const END := Course.COUNT*Course.SPACING
var route
var complete := false
var looking := false
var gaze := Vector2.ZERO
var stance_begin: Vector3
var load_center: Vector3
var start_normal: Vector3
var landing_normal: Vector3
var swing_end: Vector3
var load_time := 0.13
var stretch := 0.0

func _initialize():
	if not route:
		return
	complete = false
	looking = false
	gaze = Vector2.ZERO
	contacts.clear()
	for id in route.start:
		var s = route.stones[id]
		var hit = route.pick(Course.slope(s.point)+Vector3.UP, Vector3.DOWN)
		contacts.append(contact(hit))
	feet = [contacts[0].position,contacts[1].position]
	rig.soles = [contacts[0].normal,contacts[1].normal]
	pelvis = (feet[0]+feet[1])*0.5
	floor_height = pelvis.y
	pelvis.y += 0.91
	pelvis = fit(pelvis)
	next = 1
	eyes.global_transform = Transform3D(facing*Basis(Vector3.RIGHT,-deg_to_rad(look_down_degrees)),_eye_target())
	initialized = true

func contact(hit: Dictionary) -> Dictionary:
	if hit.is_empty():
		return {}
	var s = route.stones[hit.index]
	var center: Vector3 = hit.point
	var p := Vector2(center.x,-center.z)
	# Fit a sole to the actual scan. Small rocks can support the ball and heel
	# even when the rubber lip projects a few centimetres beyond the edge.
	var toe: Vector3 = route.top_at(s,p+Vector2(0,0.096))
	var heel: Vector3 = route.top_at(s,p-Vector2(0,0.096))
	var left: Vector3 = route.top_at(s,p-Vector2(0.042,0))
	var right: Vector3 = route.top_at(s,p+Vector2(0.042,0))
	var ok := toe.is_finite() and heel.is_finite() and left.is_finite() and right.is_finite()
	var normal := Vector3.UP
	if ok:
		normal = (right-left).cross(toe-heel).normalized()
		ok = normal.y > 0.70 and absf(toe.y-heel.y)<0.16 and absf(right.y-left.y)<0.086
	return {"position":center,"normal":normal,"supported":ok,"index":hit.index}

func can_step(i: int, hit: Dictionary) -> bool:
	if complete or looking or hit.is_empty() or not hit.supported or i != next:
		return false
	var support := feet[1-i]
	var offset: Vector3 = hit.position-support
	if hit.index == contacts[1-i].index or offset.length()>MAX_SPAN:
		return false
	var width := offset.x*(i*2-1)
	return width >= 0.085 and offset.y >= -0.35 and offset.y <= 0.105 and offset.z <= 0.10 \
		and hit.position.z < feet[i].z-0.07

func _aim():
	if complete or looking:
		rig.marker.hide()
		return
	var cam := get_viewport().get_camera_3d()
	if not cam or (not need_target and last_aim == aim):
		return
	if need_target:
		var d := minf(END,-feet[1-next].z + Course.SPACING)
		cursor_world = Course.slope(Vector2(Course.center(d)+(next*2-1)*0.21,d))
		need_target = false
	var size := get_viewport().get_visible_rect().size
	var pixel := cam.unproject_position(cursor_world)+(aim-last_aim)*size.y
	pixel = pixel.clamp(Vector2.ZERO,size-Vector2.ONE)
	last_aim = aim
	var origin := cam.project_ray_origin(pixel)
	var ray := cam.project_ray_normal(pixel)
	var hit: Dictionary = route.pick(origin,ray)
	preview = contact(hit)
	cursor_world = origin+ray*2.0 if preview.is_empty() else preview.position
	rig.show_target(preview,facing,can_step(next,preview),next)

func _unhandled_input(event):
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and eyes.current:
		looking = event.pressed
		if looking:
			gaze = Vector2(0,-0.075)
			rig.marker.hide()
		else:
			need_target = true
			aim = Vector2.ZERO
			last_aim = aim
	if looking and event is InputEventMouseMotion:
		gaze -= event.relative*0.003
		gaze = gaze.clamp(Vector2(-1.35,-1.36),Vector2(1.35,1.24))
		return
	if event is InputEventMouseMotion and phase == Phase.READY:
		aim += event.relative*(0.16 if precise else 0.6)/get_viewport().get_visible_rect().size.y
		return
	super._unhandled_input(event)

func _physics_process(delta):
	super._physics_process(delta)
	if not initialized:
		return
	var intro: float = get_parent().intro
	var pitch := lerpf(-deg_to_rad(look_down_degrees),0.135,smoothstep(0.0,1.88,intro))
	var rot := Vector3(gaze.y,gaze.x,0) if looking else Vector3(pitch,0,0)
	eyes.basis = eyes.basis.slerp(Basis.from_euler(rot),1.0-exp(-12.0*delta)) if intro<=0 else Basis.from_euler(rot)

func fit(at: Vector3) -> Vector3:
	for i in 2:
		var ankle_shift: Vector3 = Basis(Quaternion(Vector3.UP,rig.soles[i]))*rig.ANKLE-rig.ANKLE
		at.y = minf(at.y,rig.max_hip_y(at,feet[i]+ankle_shift,i,facing)-0.01)
	return at

func _use_long_stride(_support: Vector3) -> bool:
	# The trail uses continuous reach-dependent timing for every step.
	return false

func _begin(state: Phase):
	super._begin(state)
	if state == Phase.LOAD:
		var support := feet[1-moving]
		var goal: Vector3 = locked.position
		stretch = smoothstep(0.48,MAX_SPAN,goal.distance_to(support))
		load_time = lerpf(0.105,0.16,stretch)
		swing_seconds = lerpf(0.31,0.48,stretch)
		transfer_seconds = lerpf(0.21,0.29,stretch)
		start_normal = contacts[moving].normal
		landing_normal = locked.normal
		stance_begin = pelvis
		load_center = feet[moving].lerp(support,0.79)
		load_center.y = support.y+0.905
		load_center = fit(load_center)
		swing_end = support.lerp(goal,0.38+0.13*stretch)
		swing_end.y = support.y+0.865
	elif state == Phase.TRANSFER:
		var support := feet[1-moving]
		var center := support.lerp(feet[moving],0.72-0.12*stretch)
		center.y = feet[moving].y+0.91
		end_body = fit(center)
		complete = -maxf(feet[0].z,feet[1].z) >= END-0.20

func _advance(delta: float):
	if phase == Phase.LOAD:
		elapsed += delta
		var t := minf(1.0,elapsed/load_time)
		pelvis = stance_begin.lerp(load_center,smoothstep(0,1,t))
		if t >= 1:
			contacts[moving].supported = false
			_begin(Phase.SWING)
		return
	if phase == Phase.SWING:
		var t := minf((elapsed+delta)/swing_seconds,1.0)
		var k := smoothstep(0,1,t)
		rig.soles[moving] = start_normal.slerp(landing_normal,k)
		var origin: Vector3 = contacts[moving].position
		var arc := sin(PI*t)**2
		var pos: Vector3 = origin.lerp(locked.position,k)
		pos.y = lerpf(origin.y,locked.position.y,smoothstep(0.28,1,t)) + (0.135+0.06*stretch)*arc
		pos.x += (moving*2-1)*0.062*arc
		feet[moving] = pos
		pelvis = fit(load_center.lerp(swing_end,smoothstep(0.22,1,t)))
		if t < 1.0:
			elapsed += delta
			return
	# The base controller owns the single impact event and recovery.
	super._advance(delta)
