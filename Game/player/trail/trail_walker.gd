extends "res://player/walker.gd"

const Course = preload("res://route.gd")
const MAX_SPAN := 1.04
const END := Course.COUNT*Course.SPACING
const LIFT_TIME := 0.083
const FALL_TIME := 1.02
const WET_IMPACT := 0.40
const WET_DELAY := 0.15
const WET_RECOVERY := 0.65
var wet_time_left := 0.0
var buffered := -1
var lead_aim := Vector2.ZERO
var chain := 0
var idle := 0.0
var fall_side := 1.0
var fall_sound := AudioStreamPlayer.new()
var rear_orbit := Vector2.ZERO
const SAFE_RELEASE := 0.8
var holding := false
var last_foot_key := 0
var last_foot_frame := -1
var held_time := 0.0
var return_time := 0.0
var stumble := false
var rest_body: Vector3
var return_body: Vector3
var hover: Vector3
var left := false
var right := false
var sway := 0.0
var fatigue := 0.0
var camera_roll := 1.0
var heartbeat := AudioStreamPlayer.new()
var beat_time := 0.0
var leg_materials: Array[StandardMaterial3D] = []
var leg_colors: Array[Color] = []
var route
var complete := false
var looking := false
var gaze := Vector2.ZERO
var load_center: Vector3
var start_normal: Vector3
var landing_normal: Vector3
var swing_end: Vector3
var stretch := 0.0

func _ready():
	super._ready()
	add_child(heartbeat)
	add_child(fall_sound)
	fall_sound.stream = impact.stream
	fall_sound.pitch_scale = 0.48
	heartbeat.stream = preload("res://player/step_sound.gd").pulse()
	for leg in rig.legs:
		for part in [0,1,3]:
			var material: StandardMaterial3D = leg[part].material_override.duplicate()
			leg[part].material_override = material
			leg_materials.append(material)
			leg_colors.append(material.albedo_color)

func reset():
	super.reset()
	buffered = -1
	lead_aim = Vector2.ZERO
	chain = 0
	idle = 0
	rig.fall = 0
	fall_sound.stop()
	rear_orbit = Vector2.ZERO
	eyes.fov = 72
	get_parent().started = -1.0
	get_parent().finish = -1.0
	holding = false
	last_foot_frame = -1
	held_time = 0
	return_time = 0
	stumble = false
	left = false
	right = false
	precise = false
	sway = 0
	fatigue = 0
	wet_time_left = 0
	beat_time = 0
	heartbeat.stop()
	rig.strain = 0
	rig.sway = 0
	feedback(0)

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
	if s.kind == Course.BLOCK:
		return {"position":hit.point,"normal":hit.normal,"supported":false}
	var center: Vector3 = hit.point
	var p := Vector2(center.x,-center.z)
	# Fit a sole to the actual scan. Small rocks can support the ball and heel
	# even when the rubber lip projects a few centimetres beyond the edge.
	var toe: Vector3 = route.top_at(s,p+Vector2(0,0.096))
	var heel: Vector3 = route.top_at(s,p-Vector2(0,0.096))
	var inner: Vector3 = route.top_at(s,p-Vector2(0.042,0))
	var outer: Vector3 = route.top_at(s,p+Vector2(0.042,0))
	var ok := toe.is_finite() and heel.is_finite() and inner.is_finite() and outer.is_finite()
	var normal := Vector3.UP
	if ok:
		normal = (outer-inner).cross(toe-heel).normalized()
		ok = normal.y > 0.70 and absf(toe.y-heel.y)<0.16 and absf(outer.y-inner.y)<0.086
	var risk := smoothstep(0.14,0.82,s.edge_fraction(p))*0.65
	var downhill := 0.0
	if ok and s.cut_slope != 0.0:
		# Only load the cut if some of the shoe is actually over it.
		var side := signf(s.cut_slope)
		if (p.x-s.point.x)*side+0.042 > s.cut_start:
			var cross_grade := side*normal.x/normal.y
			downhill = side*smoothstep(0.10,0.62,cross_grade)
			risk += absf(downhill)*0.48
	if s.kind == Course.LOOSE or s.kind == Course.MOSS:
		risk += 0.55
	return {"position":center,"normal":normal,"supported":ok,"index":hit.index,
		"risk":risk,"downhill":downhill,"wet":s.kind == Course.WET,
		"face_normal":hit.get("normal",normal),"visual_risk":smoothstep(0.08,0.72,risk)}

func terrain(origin: Vector3, ray: Vector3) -> Dictionary:
	var hit: Dictionary = route.pick(origin,ray)
	# Match the half-metre strips of the Map ground mesh, nearest first.
	var point = null
	var normal := Vector3.UP
	var first := floori(-origin.z*2)
	var direction := 1 if ray.z <= 0 else -1
	for offset in range(ceili(END*2)+4):
		var d0 := (first+direction*offset)*0.5
		if d0 < -1.0 or d0 > END+0.5:
			break
		var y := Course.height(d0)-Course.BED_DEPTH
		var grade := (Course.height(d0+0.5)-Course.BED_DEPTH-y)*2
		normal = Vector3(0,1,grade).normalized()
		var candidate = Plane(normal,Vector3(0,y,-d0)).intersects_ray(origin,ray)
		if candidate != null and -candidate.z >= d0-0.00001 and -candidate.z <= d0+0.50001:
			point = candidate
			break
	if point == null or (not hit.is_empty() and origin.distance_to(hit.point) <= origin.distance_to(point)):
		return contact(hit)
	# Soil and the sides of outcrops cannot support a landing.
	return {"position":point,"normal":normal,"supported":false}

func can_step(i: int, hit: Dictionary) -> bool:
	if complete or looking or hit.is_empty() or not hit.supported or i != next:
		return false
	var support := feet[1-i]
	var offset: Vector3 = hit.position-support
	if offset.length()>MAX_SPAN or hit.position.distance_to(contacts[i].position)<0.115:
		return false
	var width := offset.x*(i*2-1)
	# A shuffle, a small cross-step or a step back can save a bad approach.
	return width >= -0.22 and offset.y >= -0.42 and offset.y <= 0.235 and offset.z <= 0.40 \
		and (width >= 0.16 or absf(offset.z) >= 0.31)

func preview_legal() -> bool:
	return initialized and phase != Phase.SWING and return_time<=0 and (not holding or absf(sway)<SAFE_RELEASE) and can_step(next,preview)

func show_current_marker():
	rig.show_target(preview,facing,preview_legal() and preview.has("index"),next,route)

func _aim(rebuild_marker := true):
	if complete or looking or return_time > 0:
		rig.marker.hide()
		return
	var cam := get_viewport().get_camera_3d()
	if not cam or (not need_target and last_aim == aim):
		return
	if need_target:
		cursor_world = feet[1-next]+Vector3((next*2-1)*0.22,-0.10,-0.32)
		need_target = false
	var size := get_viewport().get_visible_rect().size
	var pixel := cam.unproject_position(cursor_world)+(aim-last_aim)*size.y
	pixel = pixel.clamp(Vector2.ZERO,size-Vector2.ONE)
	last_aim = aim
	var origin := cam.project_ray_origin(pixel)
	var ray := cam.project_ray_normal(pixel)
	preview = terrain(origin,ray)
	cursor_world = origin+ray*2.0 if preview.is_empty() else preview.position
	if rebuild_marker:
		show_current_marker()
	elif not preview_legal() or preview.get("index",-1)!=rig.marker_piece:
		rig.marker.hide()

func _unhandled_input(event):
	if event is InputEventKey:
		var key = event.physical_keycode if event.physical_keycode else event.keycode
		if event.echo:
			return
		match key:
			KEY_A: left = event.pressed
			KEY_D: right = event.pressed
			KEY_SPACE:
				buffered = -1
				if holding and event.pressed:
					withdraw(false)
				return
			KEY_Q,KEY_E:
				if event.pressed:
					var frame := Engine.get_physics_frames()
					var chord: bool = frame == last_foot_frame and last_foot_key != key
					last_foot_key = key
					last_foot_frame = frame
					if chord:
						buffered = -1
						if holding:
							withdraw(false)
						return
				if not initialized or looking or complete or return_time > 0:
					return
				var foot := 0 if key == KEY_Q else 1
				if phase != Phase.READY:
					if foot == 1-moving and (phase == Phase.TRANSFER or swing_seconds-elapsed <= 0.11):
						buffered = foot if event.pressed else -1
					return
				if (0 if key == KEY_Q else 1) != next:
					if holding and event.pressed and held_time < 0.05:
						withdraw(false)
					return
				if event.pressed and not holding:
					lift_foot()
				elif not event.pressed and holding:
					if absf(sway) >= SAFE_RELEASE:
						withdraw(true)
					elif not can_step(next,preview):
						withdraw(false)
					else:
						holding = false
						locked = preview.duplicate()
						hover = feet[moving]
						_begin(Phase.SWING)
				return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and not holding and phase == Phase.READY and return_time == 0:
		if event.pressed and not looking:
			looking = true
			gaze = Vector2(0,-0.075)
			rig.marker.hide()
		elif not event.pressed:
			end_look()
		return
	if looking and event is InputEventMouseMotion:
		gaze -= event.relative*0.003
		gaze.y = clampf(gaze.y,-1.49,1.38)
		return
	if event is InputEventMouseMotion and phase == Phase.SWING and buffered>=0:
		lead_aim += event.relative*(0.16 if precise else 0.6)/get_viewport().get_visible_rect().size.y
		return
	if event is InputEventMouseMotion and phase in [Phase.READY,Phase.TRANSFER] and return_time == 0:
		aim += event.relative*(0.16 if precise else 0.6)/get_viewport().get_visible_rect().size.y
		# Cast with the displayed camera before the next weight shift moves it.
		if initialized and not need_target:
			_aim(false)
		return
	super._unhandled_input(event)

func end_look():
	if not looking:
		return
	# A motion event may follow button-up before the next physics tick.
	looking = false
	gaze = Vector2.ZERO
	rear_orbit = Vector2.ZERO
	eyes.basis = Basis(Vector3.RIGHT,-deg_to_rad(look_down_degrees))
	get_parent().position_rear()
	show_current_marker()

func lift_foot():
	# Carry any remaining imbalance into the next stride.
	wet_time_left = 0.0
	holding = true
	moving = next
	held_time = 0
	rest_body = pelvis
	contacts[moving].supported = false

func _eye_target() -> Vector3:
	return super._eye_target()+Vector3(0.18*fall_side,-0.74,-0.29)*absf(rig.fall)

func recover_wet_impact(delta: float):
	var before := minf(wet_time_left,WET_RECOVERY)
	wet_time_left = maxf(0.0,wet_time_left-delta)
	var remaining := minf(wet_time_left/before,1.0)
	fatigue *= remaining
	sway *= remaining

func _physics_process(delta):
	if initialized:
		if phase == Phase.READY and not holding:
			idle += delta
			if idle > 0.42:
				chain = 0
		if holding:
			balance_foot(delta)
		elif return_time > 0:
			settle(delta)
		elif wet_time_left > 0:
			recover_wet_impact(delta)
		else:
			sway = move_toward(sway,0,delta*2.8)
			fatigue = move_toward(fatigue,0,delta*(0.8 if phase==Phase.READY else 0.12))
		feedback(delta)
	super._physics_process(delta)
	if not initialized:
		return
	if phase!=Phase.SWING:
		show_current_marker()
	var pace := chain/4.0
	eyes.fov = lerpf(eyes.fov,72.0+camera_roll*pace*3.0,1-exp(-6*delta))
	var orbit := Vector2(gaze.x,clampf(gaze.y+0.075,-0.85,0.54)) if looking else Vector2.ZERO
	rear_orbit.x = lerp_angle(rear_orbit.x,orbit.x,1.0-exp(-16*delta))
	rear_orbit.y = lerpf(rear_orbit.y,orbit.y,1.0-exp(-16*delta))
	var intro: float = get_parent().intro
	var pitch := lerpf(-deg_to_rad(look_down_degrees),0.135,smoothstep(0.0,1.88,intro))
	var rot := Vector3(gaze.y,gaze.x,0) if looking else Vector3(pitch,0,0)
	var roll: float = -camera_roll*(sway*0.048+rig.fall*0.91)
	if stumble:
		# Lose footing, catch a glimpse of the sky, then settle after impact.
		var t := FALL_TIME-return_time
		var sky := smoothstep(0.09,0.49,t)-0.12*smoothstep(0.54,0.74,t)
		rot.x = lerpf(pitch,1.18,sky*camera_roll)
		rot.y = -fall_side*0.38*sky*camera_roll
	var target := Basis.from_euler(rot)*Basis(Vector3.BACK,roll)
	eyes.basis = eyes.basis.slerp(target,1.0-exp(-12.0*delta)) if intro<=0 else target

func balance_foot(delta: float):
	held_time += delta
	var support := feet[1-moving]
	var planted: Vector3 = contacts[moving].position
	var reach := (cursor_world-support).limit_length(MAX_SPAN)
	var lift := smoothstep(0,LIFT_TIME,held_time)
	var load_risk: float = contacts[1-moving].risk
	var effort := smoothstep(0.46,MAX_SPAN,reach.length())
	fatigue = minf(1.0,fatigue+delta*(0.13+0.59*effort+0.17*load_risk))
	var drift := (moving*2-1)*0.20 + reach.x*0.51 + sin(held_time*4.2)*fatigue*0.36
	drift += contacts[1-moving].downhill*0.32
	var correction := (int(right)-int(left))*1.48
	sway = clampf(sway+delta*(drift*(1.0+load_risk+fatigue)+correction+sway*0.38),-1,1)
	var goal := support+reach*0.37+Vector3((moving*2-1)*0.18,0,0)
	goal.y = maxf(support.y,planted.y)+0.17+0.025*effort
	var raised := planted.lerp(goal,smoothstep(0.01,0.19,held_time))
	raised.y = lerpf(planted.y,goal.y,lift)
	feet[moving] = feet[moving].lerp(raised,1.0-exp(-22.0*delta))
	var center := support+Vector3(sway*0.116+reach.x*0.13,0.902-fatigue*0.064,reach.z*0.21)
	pelvis = fit(pelvis.lerp(rest_body.lerp(center,lift),1.0-exp(-12.0*delta)))
	if absf(sway)>=1 or fatigue>=1:
		withdraw(true)

func withdraw(failed: bool):
	holding = false
	chain = 0
	buffered = -1
	stumble = failed
	fall_side = signf(sway) if absf(sway)>0.15 else moving*2-1
	return_time = FALL_TIME if failed else 0.16
	hover = feet[moving]
	return_body = pelvis
	rig.marker.hide()

func settle(delta: float):
	return_time = maxf(0,return_time-delta)
	if stumble:
		var fall_t := FALL_TIME-return_time
		var drop := smoothstep(0.02,0.55,fall_t)
		rig.fall = fall_side*drop
		pelvis = fit(return_body+Vector3(0.29*fall_side,-0.59,-0.27)*drop)
		feet[moving] = hover.lerp(contacts[moving].position,drop)
		if fall_t>=0.49 and fall_t-delta<0.49:
			if DisplayServer.get_name() != "headless":
				fall_sound.play()
		if return_time == 0:
			reset()
		return
	var t := 1.0-return_time/0.16
	feet[moving] = hover.lerp(contacts[moving].position,smoothstep(0,0.68,t))
	pelvis = return_body.lerp(rest_body,smoothstep(0,1,t))
	pelvis = fit(pelvis)
	sway = move_toward(sway,0,delta*6.5)
	if return_time == 0:
		stumble = false
		feet[moving] = contacts[moving].position
		pelvis = rest_body
		contacts[moving].supported = true
		need_target = true
		fatigue *= 0.35

func feedback(delta: float):
	var danger := maxf(fatigue,absf(sway))
	rig.strain = lerpf(rig.strain, (0.32+danger*0.68) if holding or stumble else 0.0,1-exp(-10*delta))
	rig.sway = sway + sin(held_time*26)*danger*danger*0.055
	for j in leg_materials.size():
		var support := (j < 3 and moving == 1) or (j >= 3 and moving == 0)
		var heat := smoothstep(0.19,0.91,danger) if support and (holding or stumble) else 0.0
		var mat := leg_materials[j]
		mat.albedo_color = mat.albedo_color.lerp(leg_colors[j].lerp(Color("fa482d"),heat),1-exp(-18.0*delta) if delta>0 else 1.0)
	beat_time -= delta
	if holding and danger > 0.44 and beat_time <= 0:
		beat_time = lerpf(0.86,0.36,danger)
		heartbeat.volume_db = lerpf(-19,-6,danger)
		if DisplayServer.get_name() != "headless":
			heartbeat.play()

func fit(at: Vector3) -> Vector3:
	for i in 2:
		var ankle_shift: Vector3 = Basis(Quaternion(Vector3.UP,rig.soles[i]))*rig.ANKLE-rig.ANKLE
		at.y = minf(at.y,rig.max_hip_y(at,feet[i]+ankle_shift,i,facing)-0.01)
	return at

func _begin(state: Phase):
	super._begin(state)
	if state == Phase.SWING:
		var support := feet[1-moving]
		var goal: Vector3 = locked.position
		stretch = smoothstep(0.48,MAX_SPAN,goal.distance_to(support))
		var clean: bool = held_time<0.56 and absf(sway)<0.46 and locked.risk<0.76
		chain = mini(4,chain+1) if clean else 0
		idle = 0
		var speed := 1.0-0.055*chain
		# A predictable beat across normal strides, extra settling on poor footing.
		swing_seconds = lerpf(0.21,0.275,stretch)*speed
		transfer_seconds = lerpf(0.18,0.168,stretch)*speed+locked.risk*0.065
		compression = lerpf(0.042,0.026,chain/4.0)
		impact.pitch_scale = (0.84 if not locked.has("index") else 0.99)+chain*0.018+(moving*2-1)*0.029
		start_normal = contacts[moving].normal
		landing_normal = locked.normal
		load_center = pelvis
		swing_end = support.lerp(goal,0.38+0.13*stretch)
		swing_end.y = support.y+0.865
	elif state == Phase.TRANSFER:
		need_target = true
		aim = lead_aim if buffered==next else Vector2.ZERO
		last_aim = Vector2.ZERO
		lead_aim = Vector2.ZERO
		fatigue = minf(0.72,fatigue*0.4+locked.risk*0.32+stretch*0.12)
		# TRANSFER starts once, on contact. Water never drains a planted foot.
		if locked.wet:
			fatigue = minf(1.0,fatigue+WET_IMPACT)
			sway = clampf(sway+(moving*2-1)*WET_IMPACT,-1.0,1.0)
			wet_time_left = WET_DELAY+WET_RECOVERY
		var support := feet[1-moving]
		var center := support.lerp(feet[moving],0.72-0.12*stretch)
		center.y = feet[moving].y+0.91
		end_body = fit(center)
		complete = -maxf(feet[0].z,feet[1].z) >= END-0.20
		_aim()
	elif state == Phase.READY:
		# Transfer already exposed the next target. Keep its exact world hit.
		need_target = false
		if buffered == next and not complete:
			lift_foot()
		buffered = -1

func _advance(delta: float):
	if phase == Phase.SWING:
		var t := minf((elapsed+delta)/swing_seconds,1.0)
		var k := smoothstep(0,1,t)
		rig.soles[moving] = start_normal.slerp(landing_normal,k)
		var origin := hover
		var arc := sin(PI*t)**2
		var pos: Vector3 = origin.lerp(locked.position,k)
		pos.y = lerpf(origin.y,locked.position.y,smoothstep(0.28,1,t)) + (0.032+0.04*stretch)*arc
		pos.x += (moving*2-1)*0.062*arc
		feet[moving] = pos
		pelvis = fit(load_center.lerp(swing_end,smoothstep(0.22,1,t)))
		if t < 1.0:
			elapsed += delta
			return
	# The base controller owns the single impact event and recovery.
	super._advance(delta)
