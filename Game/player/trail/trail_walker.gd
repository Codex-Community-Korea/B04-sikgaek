extends "res://player/walker.gd"

signal balance_recovered(skid_direction: float)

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
var queued_foot := -1
var queued_hit: Dictionary = {}
var rejected_aim_uv := Vector2.INF
var opening_aim_available := true
var skid := 0.0
var skid_time := 0.0
var wildlife_recoil_age := 0.0
var wildlife_recoil_side := 0.0
const DEER_RECOIL_SECONDS := 0.54
var fall_start: Array[Vector3] = []
var lead_aim := Vector2.ZERO
var chain := 0
var idle := 0.0
var fall_side := 1.0
var fall_sound := AudioStreamPlayer.new()
const FallContactSound = preload("res://player/fall_contact_sound.gd")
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
var stable_camera := false
var wind_pressure := 0.0
var wind_standing_load := 0.0
var wind_stride_carry := 0.0
var wind_planted_debt := 0.0
var wind_falter_time := 0.0
var wind_falter_sign := 0.0
var wind_falter_count := 0
var wind_peak_latched := false
var wind_counter_required := false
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
const MAX_ROUTE_TURN := 0.64
const TURN_RATE := 0.95
var body_yaw := 0.0
var step_turn := 0.0
var swing_start_yaw := 0.0
var swing_goal_yaw := 0.0

func route_yaw(meters: float) -> float:
	# An arc through visible path ahead, rather than the derivative of one rock.
	var near_m := maxf(0.0,meters-0.5)
	var far_m := minf(END+0.4,meters+2.9)
	var slope_x := Course.center(far_m)-Course.center(near_m)
	return clampf(atan2(-slope_x,maxf(0.6,far_m-near_m)),-MAX_ROUTE_TURN,MAX_ROUTE_TURN)

func update_heading(delta: float):
	if not initialized or stumble or phase==Phase.READY or return_time>0:
		return
	var current_m := maxf(0.0,-pelvis.z)
	var target := clampf(route_yaw(current_m)+step_turn,-MAX_ROUTE_TURN,MAX_ROUTE_TURN)
	var wanted := lerp_angle(body_yaw,target,1.0-exp(-8.0*delta))
	body_yaw = move_toward(body_yaw,wanted,TURN_RATE*delta)
	facing = Basis(Vector3.UP,body_yaw)

func _ready():
	super._ready()
	add_child(heartbeat)
	add_child(fall_sound)
	fall_sound.stream = FallContactSound.make()
	fall_sound.volume_db = -3.8
	fall_sound.pitch_scale = 1.0
	heartbeat.stream = preload("res://player/step_sound.gd").pulse()
	for leg in rig.legs:
		for part in [0,1,3]:
			var material: StandardMaterial3D = leg[part].material_override.duplicate()
			leg[part].material_override = material
			leg_materials.append(material)
			leg_colors.append(material.albedo_color)

func _exit_tree() -> void:
	if is_instance_valid(fall_sound):
		fall_sound.stop()
		fall_sound.stream = null
	super._exit_tree()

func reset():
	super.reset()
	wildlife_recoil_age = 0.0
	wildlife_recoil_side = 0.0
	buffered = -1
	queued_foot = -1
	queued_hit = {}
	rejected_aim_uv = Vector2.INF
	opening_aim_available = true
	skid = 0.0
	skid_time = 0.0
	lead_aim = Vector2.ZERO
	chain = 0
	idle = 0
	rig.fall = 0
	fall_sound.stop()
	rear_orbit = Vector2.ZERO
	body_yaw = 0.0
	step_turn = 0.0
	facing = Basis.IDENTITY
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
	wind_pressure = 0.0
	wind_standing_load = 0.0
	wind_stride_carry = 0.0
	wind_planted_debt = 0.0
	wind_falter_time = 0.0
	wind_falter_sign = 0.0
	wind_falter_count = 0
	wind_peak_latched = false
	wind_counter_required = false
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
	body_yaw = route_yaw(0.0)
	facing = Basis(Vector3.UP,body_yaw)
	rig.sole_yaws.assign([float(contacts[0].yaw),float(contacts[1].yaw)])
	rear_orbit.x = body_yaw
	pelvis = (feet[0]+feet[1])*0.5
	floor_height = pelvis.y
	pelvis.y += 0.91
	pelvis = fit(pelvis)
	next = 1
	eyes.global_transform = Transform3D(facing*Basis(Vector3.RIGHT,-deg_to_rad(look_down_degrees)),_eye_target())
	initialized = true

# Sole samples all use one tread and the contact plane. A lower stair cannot
# falsely count as support for a shoe placed over the current one's edge.
func stair_support(stone, point: Vector3, forward: Vector2, across: Vector2) -> float:
	var p := Vector2(point.x,-point.z)
	var samples := 0
	for row in [-0.88,-0.33,0.33,0.88]:
		for col in [-0.86,-0.30,0.30,0.86]:
			var hit: Vector3 = route.top_at(stone,p+row*forward+col*across)
			if hit.is_finite() and absf(hit.y-point.y)<=0.027:
				samples+=1
	return float(samples)/16.0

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
	var shoe_yaw := route_yaw(p.y)
	var shoe_axes := Basis(Vector3.UP,shoe_yaw)
	var forward := Vector2(-shoe_axes.z.x,shoe_axes.z.z)*0.096
	var across := Vector2(shoe_axes.x.x,-shoe_axes.x.z)*0.042
	var toe: Vector3 = route.top_at(s,p+forward)
	var heel: Vector3 = route.top_at(s,p-forward)
	var inner: Vector3 = route.top_at(s,p-across)
	var outer: Vector3 = route.top_at(s,p+across)
	var ok := toe.is_finite() and heel.is_finite() and inner.is_finite() and outer.is_finite()
	var normal := Vector3.UP
	if ok:
		normal = (outer-inner).cross(toe-heel).normalized()
		ok = normal.y > 0.70 and absf(toe.y-heel.y)<0.16 and absf(outer.y-inner.y)<0.086
	var support_share := 1.0 if ok else 0.0
	if s.trail_profile==2:
		# Outsole extends beyond the tighter four fit probes above. Foot placement
		# opens at half sole area only if the tread itself is walkable.
		support_share=stair_support(s,center,forward*1.21,across*1.32)
		normal=hit.get("normal",Vector3.UP)
		ok=normal.y>0.79 and support_share>=0.50
	var edge: float = s.edge_fraction(p)
	var risk := smoothstep(0.14,0.82,edge)*0.65
	if s.trail_profile==2:
		risk=smoothstep(0.0,0.52,1.0-support_share)*0.39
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
	var slide := 0.0
	if ok and (edge>0.60 or (edge>0.43 and absf(downhill)>0.30)):
		var outward := (center-Course.slope(s.point)).dot(shoe_axes.x)
		slide = signf(outward) if absf(outward)>0.02 else signf(downhill)
	return {"position":center,"normal":normal,"supported":ok,"index":hit.index,"slide":slide,
		"risk":risk,"downhill":downhill,"wet":s.kind == Course.WET,"yaw":shoe_yaw,
		"sound_surface":"forest" if s.kind == Course.MOSS else "rock",
		"face_normal":hit.get("normal",normal),"support_share":support_share,"visual_risk":smoothstep(0.08,0.72,risk)}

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
	var slab: Vector3 = Course.pick_gate_paving(origin,ray)
	var soil_distance: float = INF if point==null else origin.distance_squared_to(point)
	var rock_distance: float = INF if hit.is_empty() else origin.distance_squared_to(hit.point)
	if slab.is_finite() and origin.distance_squared_to(slab)<minf(soil_distance,rock_distance):
		return {"position":slab,"normal":Vector3.UP,"supported":true,"risk":0.0,"wet":false,
			"slide":0.0,"yaw":0.0,"sound_surface":"rock","gate_paving":true}
	if rock_distance<=soil_distance:
		return contact(hit)
	# Soil and the sides of outcrops cannot support a landing.
	return {"position":point,"normal":normal,"supported":false}

func can_step(i: int, hit: Dictionary) -> bool:
	if complete or looking or deer_foot_check() or wind_falter_time>0.005 or hit.is_empty() or not hit.supported or i not in [0,1] or not contacts[1-i].supported:
		return false
	var support := feet[1-i]
	var offset: Vector3 = facing.inverse() * (hit.position-support)
	if offset.length()>MAX_SPAN or hit.position.distance_to(contacts[i].position)<0.115:
		return false
	if get_parent().has_method("crossing_blocks_foot") and get_parent().crossing_blocks_foot(hit.position,hit.get("index",-1)):
		return false
	var width := offset.x*(i*2-1)
	# A shuffle, a small cross-step or a step back can save a bad approach.
	return width >= -0.22 and offset.y >= -0.42 and offset.y <= 0.235 and offset.z <= 0.40 \
		and (width >= 0.16 or absf(offset.z) >= 0.31)

func preview_foot() -> int:
	if not initialized or phase==Phase.SWING or return_time>0 or skid!=0 or not queued_hit.is_empty():
		return -1
	if holding or (phase==Phase.TRANSFER and buffered>=0):
		var selected := moving if holding else buffered
		return selected if absf(sway)<SAFE_RELEASE and can_step(selected,preview) else -1
	if can_step(next,preview):
		return next
	return 1-next if can_step(1-next,preview) else -1

func preview_legal() -> bool:
	return preview_foot()>=0

func preview_too_far() -> bool:
	if preview.is_empty() or not preview.supported:
		return false
	if holding or (phase==Phase.TRANSFER and buffered>=0):
		var selected := moving if holding else buffered
		return feet[1-selected].distance_to(preview.position)>MAX_SPAN
	return feet[0].distance_to(preview.position)>MAX_SPAN and feet[1].distance_to(preview.position)>MAX_SPAN

func show_current_marker():
	var shoe_yaw: float = preview.get("yaw",body_yaw)
	var foot := preview_foot()
	rig.show_target(preview,Basis(Vector3.UP,shoe_yaw),foot>=0 and (preview.has("index") or preview.get("gate_paving",false)),foot,route)

func gameplay_camera() -> Camera3D:
	return get_parent().gameplay_camera() if get_parent().has_method("gameplay_camera") else get_viewport().get_camera_3d()

func _aim(rebuild_marker := true):
	if complete or looking or return_time > 0 or skid!=0:
		rig.marker.hide()
		return
	var cam := gameplay_camera()
	if not cam or (not need_target and last_aim == aim and not rejected_aim_uv.is_finite()):
		return
	if need_target:
		cursor_world = feet[1-next]+facing*Vector3((next*2-1)*0.22,-0.10,-0.32)
		# Only the initial unmodified cursor receives a useful starting point.
		# It never chooses a foot, lands, corrects player motion or snaps on rejection.
		if opening_aim_available and steps==0:
			opening_aim_available = false
			var first_id: int = route.steps.front()
			var first = route.stones[first_id]
			var center: Vector3 = route.top_at(first,first.point)
			if center.is_finite() and not cam.is_position_behind(center):
				var pixel := cam.unproject_position(center)
				if get_viewport().get_visible_rect().has_point(pixel):
					var ordinary_hit := terrain(cam.project_ray_origin(pixel),cam.project_ray_normal(pixel))
					if ordinary_hit.get("index",-1)==first_id and can_step(1,ordinary_hit) and ordinary_hit.slide==0.0:
						cursor_world = center
		need_target = false
	var size := get_viewport().get_visible_rect().size
	var diff := (aim-last_aim)*size.y
	var anchor := rejected_aim_uv*size if rejected_aim_uv.is_finite() else cam.unproject_position(cursor_world)
	var pixel := anchor+diff
	if diff.length_squared()>0.0001:
		rejected_aim_uv = Vector2.INF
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
				queued_hit = {}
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
						queued_hit = {}
						if holding:
							withdraw(false)
						return
				if not initialized or looking or complete or return_time > 0 or skid!=0 or deer_foot_check() or wind_falter_time>0.005 or not queued_hit.is_empty():
					return
				var foot := 0 if key == KEY_Q else 1
				if phase != Phase.READY:
					if phase==Phase.TRANSFER or (foot==1-moving and swing_seconds-elapsed<=0.11):
						if not event.pressed and buffered==foot and phase==Phase.TRANSFER and can_step(foot,preview):
							queued_hit = preview.duplicate()
							queued_foot = foot
						buffered = foot if event.pressed else -1
					return
				if event.pressed and not holding and contacts[1-foot].supported:
					lift_foot(foot)
					show_current_marker()
				elif not event.pressed and holding and foot==moving:
					if absf(sway)>=SAFE_RELEASE:
						withdraw(true)
					elif not can_step(moving,preview):
						rejected_aim_uv = gameplay_camera().unproject_position(cursor_world)/get_viewport().get_visible_rect().size
						withdraw(false)
					else:
						commit_foot(preview)
				return
	if (skid!=0 or not queued_hit.is_empty()) and not event is InputEventKey:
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
	rear_orbit = Vector2(body_yaw,0.0)
	eyes.basis = facing*Basis(Vector3.RIGHT,-deg_to_rad(look_down_degrees))
	get_parent().position_rear()
	show_current_marker()

func commit_foot(hit: Dictionary):
	rejected_aim_uv = Vector2.INF
	holding = false
	locked = hit.duplicate()
	hover = feet[moving]
	_begin(Phase.SWING)

func lift_foot(foot := -1):
	# Carry some standing wind load into a deliberately held step, not a tap.
	wind_stride_carry=wind_standing_load*0.58
	wet_time_left = 0.0
	holding = true
	moving = next if foot<0 else foot
	held_time = 0
	rest_body = pelvis
	contacts[moving].supported = false

func _eye_target() -> Vector3:
	var natural := super._eye_target()
	if not stumble:
		return natural
	var time_down := clampf(FALL_TIME-return_time,0.0,FALL_TIME)
	var drop := smoothstep(0.13,0.74,time_down)
	if stable_camera or camera_roll<=0.02:
		# A quiet framing option still shows the hands and landing. It neither
		# lifts the viewing angle nor teleports the eye when contact is lost.
		return natural+facing*Vector3(0.055*fall_side,-0.24,-0.035)*drop
	var support_y := floor_height
	if contacts.size()==2 and not contacts[0].is_empty() and not contacts[1].is_empty():
		support_y=minf(float(contacts[0].position.y),float(contacts[1].position.y))
	var rest := Vector3(pelvis.x,support_y+0.49,pelvis.z)
	rest+=facing*Vector3(0.17*fall_side,0.0,-0.47)
	return natural.lerp(rest,drop)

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
		if skid!=0:
			catch_balance(delta)
		elif holding:
			balance_foot(delta)
		elif return_time > 0:
			settle(delta)
		elif wet_time_left > 0:
			recover_wet_impact(delta)
		else:
			sway = move_toward(sway,0,delta*2.8)
			fatigue = move_toward(fatigue,0,delta*(0.8 if phase==Phase.READY else 0.12))
		update_standing_wind(delta)
		feedback(delta)
		update_heading(delta)
	super._physics_process(delta)
	if not initialized:
		return
	if phase!=Phase.SWING:
		show_current_marker()
	var pace := chain/4.0
	eyes.fov = lerpf(eyes.fov,72.0+camera_roll*pace*3.0,1-exp(-6*delta))
	var orbit := Vector2(gaze.x,clampf(gaze.y+0.075,-0.85,0.54)) if looking else Vector2.ZERO
	rear_orbit.x = lerp_angle(rear_orbit.x,body_yaw+orbit.x,1.0-exp(-16*delta))
	rear_orbit.y = lerpf(rear_orbit.y,orbit.y,1.0-exp(-16*delta))
	var intro: float = get_parent().intro
	var pitch := lerpf(-deg_to_rad(look_down_degrees),0.135,smoothstep(0.0,1.88,intro))
	var rot := Vector3(gaze.y,gaze.x,0) if looking else Vector3(pitch,0,0)
	var wind_lean := wind_pressure*0.026
	var roll: float = -camera_roll*(sway*0.048+wind_lean)
	if stumble:
		var time_down := clampf(FALL_TIME-return_time,0.0,FALL_TIME)
		var brace := smoothstep(0.04,0.18,time_down)
		var rise := smoothstep(0.18,0.70,time_down)
		var settle_head := smoothstep(0.70,0.91,time_down)
		var still := stable_camera or camera_roll<=0.02
		var turn := (0.045 if still else 0.174)*brace*(1.0-0.45*settle_head)*camera_roll
		var cap := 0.058 if still else 0.192
		roll=clampf(roll-fall_side*turn,-cap,cap)
		if not looking:
			if still:
				rot.x=pitch+deg_to_rad(5.0)*brace*camera_roll
			else:
				# Hands remain in frame at loss of contact; the eye follows
				# the head only after the brace, then settles toward the trees.
				rot.x=lerpf(pitch+deg_to_rad(8.0)*brace,deg_to_rad(45.0),rise)-deg_to_rad(9.0)*settle_head
				rot.y=-fall_side*0.115*rise*(1.0-0.47*settle_head)
	var target := facing*Basis.from_euler(rot)*Basis(Vector3.BACK,roll)
	eyes.basis = eyes.basis.slerp(target,1.0-exp(-12.0*delta)) if intro<=0 else target
	if rejected_aim_uv.is_finite() and return_time<=0:
		_aim()

func update_standing_wind(delta: float) -> void:
	var support_safe := phase==Phase.READY and not holding and not stumble and return_time<=0.0 and skid==0.0 and not complete
	if support_safe:
		support_safe=contacts.size()==2 and contacts[0].get("supported",false) and contacts[1].get("supported",false)
	var direction := signf(wind_pressure)
	var input := float(int(right)-int(left))
	var relative := input*direction
	var aim := 0.0
	var heavy := support_safe and absf(wind_pressure)>=0.76
	wind_counter_required=heavy or wind_falter_time>0.005
	if absf(wind_pressure)<0.32:
		wind_peak_latched=false
	if support_safe and absf(wind_pressure)>0.49:
		var load := smoothstep(0.49,0.95,absf(wind_pressure))
		var leverage := 0.16 if relative<0.0 else (1.0 if relative>0.0 else 0.82)
		aim=direction*0.43*load*leverage
	if heavy and not wind_peak_latched and wind_falter_time<=0.005:
		var unsteady := 3.00+1.65*maxf(0.0,relative)
		if relative<0.0:
			wind_planted_debt=move_toward(wind_planted_debt,0.0,delta*5.4)
		else:
			wind_planted_debt=minf(1.0,wind_planted_debt+delta*unsteady)
		if wind_planted_debt>=0.98:
			wind_peak_latched=true
			wind_planted_debt=0.0
			wind_falter_time=0.52
			wind_falter_sign=direction
			wind_falter_count+=1
	else:
		wind_planted_debt=move_toward(wind_planted_debt,0.0,delta*3.3)
	if wind_falter_time>0.0:
		# A brace is a recoverable planting penalty, not another fall/foot move.
		# The signed corrective key regains readiness roughly twice as fast.
		var recover := 2.45 if input*wind_falter_sign<0.0 else 1.0
		wind_falter_time=maxf(0.0,wind_falter_time-delta*recover)
		aim=lerpf(aim,wind_falter_sign*0.43,0.58*smoothstep(0.08,0.42,wind_falter_time))
	wind_standing_load=lerpf(wind_standing_load,aim,1.0-exp(-(10.0 if absf(aim)>0.0 else 8.4)*delta))

func balance_foot(delta: float):
	held_time += delta
	var support := feet[1-moving]
	var planted: Vector3 = contacts[moving].position
	var reach := (cursor_world-support).limit_length(MAX_SPAN)
	var local_reach := facing.inverse()*reach
	var lift := smoothstep(0,LIFT_TIME,held_time)
	var load_risk: float = contacts[1-moving].risk
	var effort := smoothstep(0.46,MAX_SPAN,reach.length())
	fatigue = minf(1.0,fatigue+delta*(0.13+0.59*effort+0.17*load_risk))
	var drift := (moving*2-1)*0.20 + local_reach.x*0.51 + sin(held_time*4.2)*fatigue*0.36
	drift += contacts[1-moving].downhill*0.32
	var correction := (int(right)-int(left))*1.48
	var baseline_sway := sway+delta*(drift*(1.0+load_risk+fatigue)+correction+sway*0.38)
	var carry := wind_stride_carry*delta*1.72*smoothstep(0.20,0.32,held_time)*(1.0-smoothstep(0.48,0.63,held_time))
	var wind_push := wind_pressure*delta*0.58+carry
	# A gust can press a lifted foot, but cannot on its own push past the release limit.
	var signed_room := maxf(0.0,0.64-baseline_sway*signf(wind_push))
	wind_push = signf(wind_push)*minf(absf(wind_push),signed_room)
	sway = clampf(baseline_sway+wind_push,-1,1)
	var goal := support+reach*0.37+facing.x*(moving*2-1)*0.18
	goal.y = maxf(support.y,planted.y)+0.17+0.025*effort
	var raised := planted.lerp(goal,smoothstep(0.01,0.19,held_time))
	raised.y = lerpf(planted.y,goal.y,lift)
	feet[moving] = feet[moving].lerp(raised,1.0-exp(-22.0*delta))
	var center := support+facing*Vector3(sway*0.116+local_reach.x*0.13,0.902-fatigue*0.064,local_reach.z*0.21)
	pelvis = fit(pelvis.lerp(rest_body.lerp(center,lift),1.0-exp(-12.0*delta)))
	if absf(sway)>=1 or fatigue>=1:
		withdraw(true)

func withdraw(failed: bool):
	holding = false
	chain = 0
	buffered = -1
	queued_hit = {}
	stumble = failed
	if failed:
		fall_start = feet.duplicate()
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
		var buckle := smoothstep(0.02,0.29,fall_t)
		var land := smoothstep(0.24,0.60,fall_t)
		var recoil := sin(PI*smoothstep(0.52,0.75,fall_t))*0.045
		pelvis = return_body + facing*Vector3(fall_side*(0.10*buckle+0.22*land),-0.22*buckle-0.43*land+recoil,-0.18*land)
		for i in 2:
			var start := 0.11 if i==moving else 0.23
			var k := smoothstep(start,start+0.31,fall_t)
			var drag := 0.22 if i==moving else 0.13
			feet[i] = fall_start[i] + facing*Vector3(fall_side*drag*k,0.085*sin(PI*k),(-0.14 if i==moving else 0.17)*k)
		if fall_t>=0.49 and fall_t-delta<0.49:
			# Authored shoulder/body contact, not a physics collision or foot plant.
			if DisplayServer.get_name() != "headless":
				var damp: bool = locked.get("wet",false)
				fall_sound.volume_db = -4.5 if damp else -3.8
				fall_sound.pitch_scale = 0.97 if damp else 1.0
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
		need_target = not rejected_aim_uv.is_finite()
		fatigue *= 0.35

func through_gate() -> bool:
	var center: float = Course.center(Course.GATE_DISTANCE)
	for foot in feet:
		if -foot.z < Course.GATE_DISTANCE or absf(foot.x-center)>Course.GATE_HALF_WIDTH:
			return false
	return true

func catch_balance(delta: float):
	skid_time += delta
	var counter := (int(left)-int(right))*skid
	sway += skid*delta*(0.48-2.05*counter)
	if phase!=Phase.READY:
		sway = skid*clampf(sway*skid,0.24,0.94)
		return
	var lean := facing*Vector3(sway*0.16,-absf(sway)*0.075,0)
	pelvis = fit(pelvis.lerp(end_body+lean,1.0-exp(-15.0*delta)))
	if sway*skid<=0.18:
		balance_recovered.emit(skid)
		skid = 0.0
		need_target = true
		complete = through_gate()
	elif absf(sway)>=1:
		skid = 0.0
		withdraw(true)

func deer_foot_check() -> bool:
	# Keep an already committed step, but allow a beat to catch balance.
	return wildlife_recoil_age>0.13

func brush_deer(side: float) -> void:
	wildlife_recoil_age = DEER_RECOIL_SECONDS
	wildlife_recoil_side = signf(side)
	chain = 0
	buffered = -1
	queued_foot = -1
	queued_hit = {}
	if holding and phase==Phase.READY:
		withdraw(false)

func deer_recoil() -> float:
	var age := DEER_RECOIL_SECONDS-wildlife_recoil_age
	return smoothstep(0.0,0.08,age)*(1.0-smoothstep(0.11,DEER_RECOIL_SECONDS,age)) if wildlife_recoil_age>0.0 else 0.0

func feedback(delta: float):
	wildlife_recoil_age = maxf(0.0,wildlife_recoil_age-delta)
	var brush := deer_recoil()
	var brush_time := DEER_RECOIL_SECONDS-wildlife_recoil_age
	rig.brush_side = wildlife_recoil_side if skid==0.0 and not stumble else 0.0
	rig.brush_lift = brush if rig.brush_side!=0.0 else 0.0
	rig.brush_answer = smoothstep(0.09,0.23,brush_time)*(1.0-smoothstep(0.25,DEER_RECOIL_SECONDS,brush_time)) if rig.brush_side!=0.0 else 0.0
	var two_planted := initialized and phase==Phase.READY and not holding and return_time<=0.0 and not stumble and skid==0.0
	two_planted = two_planted and contacts[0].get("supported",false) and contacts[1].get("supported",false)
	var ground_brace := smoothstep(0.12,0.77,absf(wind_pressure)) if two_planted else 0.0
	if stable_camera or camera_roll<=0.02:
		ground_brace *= 0.56
	rig.storm_brace = lerpf(rig.storm_brace,ground_brace,1.0-exp(-15.0*delta)) if delta>0.0 else ground_brace
	rig.balance_direction = skid
	rig.brace_pulse = 0.25*sin(PI*smoothstep(0.0,0.32,skid_time)) if skid!=0 else 0.0
	var danger := maxf(fatigue,absf(sway))
	rig.strain = lerpf(rig.strain, (0.32+danger*0.68) if holding or stumble else 0.0,1-exp(-10*delta))
	rig.sway = sway + wind_standing_load*0.72 + sin(held_time*26)*danger*danger*0.055 + wind_pressure*0.16 + wildlife_recoil_side*brush*0.53
	var counter_scene = get_parent()
	var rear_target := 0.0
	var active_view := get_viewport().get_camera_3d()
	var actual_rear: bool = counter_scene.rear_selected or (
		counter_scene.automatic_rear and counter_scene.camera_blend>=0.72 and active_view==counter_scene.cinematic
	)
	# Exaggerate only the chest silhouette; posture never changes feet or camera.
	if actual_rear and not looking and not stumble:
		var correction: int = int(right)-int(left)
		var shown_drift := signf(skid) if skid!=0.0 else (signf(sway) if holding and absf(wind_pressure)>0.27 else 0.0)
		if shown_drift!=0.0:
			var magnitude := smoothstep(0.20,0.90,absf(sway))
			var wrong := shown_drift*float(correction)>0.0
			var right_way := shown_drift*float(correction)<0.0
			var limit := 43.0 if wrong else (16.0 if right_way else 35.0)
			var motion_scale := 0.60 if stable_camera or camera_roll<=0.02 else 1.0
			rear_target = -shown_drift * deg_to_rad(lerpf(13.0,limit,magnitude)) * motion_scale
			rig.brace_pulse += 0.27*magnitude if wrong else 0.0
	rig.rear_counter_lean = lerpf(rig.rear_counter_lean,rear_target,1.0-exp(-10.0*delta)) if delta>0.0 else rear_target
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
		var sole_facing: Basis = facing
		if rig.sole_yaws.size()==2:
			sole_facing = Basis(Vector3.UP,rig.sole_yaws[i])
		var ankle_shift: Vector3 = Basis(Quaternion(Vector3.UP,rig.soles[i]))*sole_facing*rig.ANKLE-facing*rig.ANKLE
		at.y = minf(at.y,rig.max_hip_y(at,feet[i]+ankle_shift,i,facing)-0.01)
	return at

func _begin(state: Phase):
	super._begin(state)
	if state == Phase.SWING:
		var support := feet[1-moving]
		var goal: Vector3 = locked.position
		var stride: Vector3 = goal-contacts[moving].position
		var along := -stride.z
		step_turn = 0.0
		if along>0.28:
			var curve_yaw := route_yaw(-goal.z)
			var chosen_yaw := atan2(-stride.x,along)
			step_turn = clampf(angle_difference(curve_yaw,chosen_yaw),-0.14,0.14)*0.40
		swing_start_yaw = rig.sole_yaws[moving]
		swing_goal_yaw = locked.get("yaw",body_yaw)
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
		aim = lead_aim if buffered>=0 else Vector2.ZERO
		last_aim = Vector2.ZERO
		lead_aim = Vector2.ZERO
		fatigue = minf(0.72,fatigue*0.4+locked.risk*0.32+stretch*0.12)
		# TRANSFER starts once, on contact. Water never drains a planted foot.
		skid = locked.get("slide",0.0)
		if skid!=0:
			chain = 0
			buffered = -1
			wet_time_left = 0.0
			sway = skid*0.45
			skid_time = 0.0
		elif locked.wet:
			fatigue = minf(1.0,fatigue+WET_IMPACT)
			sway = clampf(sway+(moving*2-1)*WET_IMPACT,-1.0,1.0)
			wet_time_left = WET_DELAY+WET_RECOVERY
		var support := feet[1-moving]
		var center := support.lerp(feet[moving],0.72-0.12*stretch)
		center.y = feet[moving].y+0.91
		end_body = fit(center)
		complete = skid==0 and through_gate()
		_aim()
	elif state == Phase.READY:
		# Transfer already exposed the next target. Keep its exact world hit.
		need_target = false
		if not queued_hit.is_empty() and can_step(queued_foot,queued_hit):
			lift_foot(queued_foot)
			commit_foot(queued_hit)
		elif buffered>=0 and not complete and contacts[1-buffered].supported:
			lift_foot(buffered)
		queued_hit = {}
		queued_foot = -1
		buffered = -1

func _advance(delta: float):
	if phase==Phase.TRANSFER and skid!=0:
		var shift := facing.x*skid*0.052*smoothstep(0.0,0.36,skid_time)
		var projected: Vector3 = locked.position+shift
		var point: Vector3 = route.top_at(route.stones[locked.index],Vector2(projected.x,-projected.z))
		if point.is_finite():
			var sample := contact({"index":locked.index,"point":point})
			if sample.supported and point.distance_to(feet[1-moving])<=MAX_SPAN:
				feet[moving] = point
				contacts[moving] = sample
				rig.soles[moving] = sample.normal
				end_body = fit(end_body)
	if phase == Phase.SWING:
		var t := minf((elapsed+delta)/swing_seconds,1.0)
		var k := smoothstep(0,1,t)
		rig.soles[moving] = start_normal.slerp(landing_normal,k)
		rig.sole_yaws[moving] = lerp_angle(swing_start_yaw,swing_goal_yaw,k)
		var origin := hover
		var arc := sin(PI*t)**2
		var pos: Vector3 = origin.lerp(locked.position,k)
		pos.y = lerpf(origin.y,locked.position.y,smoothstep(0.28,1,t)) + (0.032+0.04*stretch)*arc
		pos += facing.x*(moving*2-1)*0.062*arc
		feet[moving] = pos
		pelvis = fit(load_center.lerp(swing_end,smoothstep(0.22,1,t)))
		if t < 1.0:
			elapsed += delta
			return
	# The base controller owns the single impact event and recovery.
	super._advance(delta)
