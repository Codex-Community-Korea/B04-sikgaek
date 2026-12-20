extends Node3D

const Route = preload("res://route.gd")
const Verge = preload("res://visual/trailside.gd")
const WalkerRig = preload("res://player/rig.gd")
const WAIT_GAP := 1.36
const SHOULDER_OFFSET := 0.28
const HIKER_LANE := 0.53
const APPROACH_SPEED := 2.00
const PASS_SPEED := 1.74
const WINDOWS := [Vector2(13.0,28.0),Vector2(43.624,44.296),Vector2(53.0,67.0),Vector2(68.0,80.0)]
const PROFILES := [0,3,1,2]
const OUTFITS := [Color("407f78"), Color("a87d48"), Color("625b8d"), Color("5e803f")]
const QUEUE_SPACING := 1.04
const GROUP_LIMIT := 4
const BRUSH_DURATION := 0.45
enum State { ABSENT, APPROACH, WAIT, PASSING, CLEAR, FOLLOW }

# Each visitor keeps its own progress and gait, even after leaving the queue.
class Walker:
	var rig
	var audio := AudioStreamPlayer3D.new()
	var state := State.ABSENT
	var m := 0.0
	var side := 0.0
	var lane := 0.0
	var pace := 0.0
	var cycle := 0.0
	var stride := 0.0
	var wait := 0.0
	var profile := 0
	var brushed := false
	var twist := 0.0
	var fidget := 0.0

var pool: Array[Walker] = []
var line: Array[Walker] = []
var rustle := AudioStreamPlayer3D.new()
var next_group := 0.0
var hurry := false
var response := 0.0
var contact_side := 0.0

var route
var actor = WalkerRig.new()
var chatter = preload("res://player/trail/hiker_chatter.gd").new()
var queue_actor = WalkerRig.new()
var close_behind := false
var pending_shove := 0.0
var recovering := false
var settling := false
var rim_material := ShaderMaterial.new()
var turnout_marks: Array[MeshInstance3D] = []
var bays: Array[Dictionary] = []
var bay_cursor := 0
# Turnouts are reusable support geometry; the clock belongs to arriving groups.
var active_bay: Dictionary = {}
var wave_clock := 0.0
var waves_started := 0
var waves_retired := 0
var temperament := 0
var wildlife_waiting := false
var state := State.ABSENT
var meters := 0.0
var lateral := 0.0
var passed_count := 0
var gesture_done := false
var gesture_count := 0
var gesture_time := 0.0
var gesture_weight := 0.0
var gesture_side := 1.0
var gesture_target := Vector3.RIGHT
var brush_count := 0

signal pressure_changed(value: float)

@export var comfort_view := false
@export var mute_approach := false
var pressure := 0.0
var closing_speed := 0.0
var previous_gap := INF
var pressure_layer := CanvasLayer.new()
var pressure_rect := ColorRect.new()
var pressure_mat := ShaderMaterial.new()
const EDGE_SHADER = """
shader_type canvas_item;
uniform float intensity : hint_range(0.0,1.0) = 0.0;
uniform float direction : hint_range(-1.0,1.0) = 0.0;
void fragment() {
	float x = UV.x*2.0-1.0;
	float danger = smoothstep(0.38,0.92,intensity);
	float local = exp(-3.1*pow(abs(x-direction*0.81),2.0));
	float depth = (1.0-UV.y)/(0.045+0.102*intensity+0.073*abs(direction));
	float haze = exp(-depth*depth*1.75);
	float edge = exp(-depth*7.0);
	vec3 colour = mix(vec3(1.0,0.55,0.18),vec3(0.92,0.085,0.035),danger);
	float opacity = (haze*0.32+edge*0.33)*intensity*(local*0.86+0.14);
	COLOR = vec4(colour,opacity);
}
"""

func setup(course, player):
	route = course
	setup_pressure()
	hide()
	for i in GROUP_LIMIT:
		var walker := Walker.new()
		walker.rig = actor if i==0 else (queue_actor if i==1 else WalkerRig.new())
		add_child(walker.rig)
		walker.rig.hide()
		for piece in walker.rig.find_children("*","MeshInstance3D",true,false):
			piece.layers = 1
			if piece.material_override is StandardMaterial3D:
				var shade: Color = piece.material_override.albedo_color
				if shade.r>0.45 and shade.r>shade.g*1.6 and shade.r>shade.b*1.65:
					var cloth: StandardMaterial3D = piece.material_override.duplicate()
					cloth.albedo_color = shade.lerp(OUTFITS[i],0.83)
					piece.material_override = cloth
		if i%2==1:
			add_cap(walker.rig)
		walker.audio.stream = preload("res://player/step_sound.gd").make_sound()
		walker.audio.unit_size = 1.8
		walker.audio.max_distance = 12
		add_child(walker.audio)
		pool.append(walker)
		if i%2==1:
			var occlusion := preload("res://player/trail/hiker_occlusion.gd").new()
			add_child(occlusion)
			occlusion.bind_polish(player,[pool[i-1].rig,walker.rig])
	rustle.stream = preload("res://player/step_sound.gd").wildlife()
	rustle.pitch_scale = 1.4
	rustle.volume_db = -8
	add_child(rustle)
	add_child(chatter)
	chatter.setup(get_parent())
	setup_rim()
	for window: Vector2 in WINDOWS:
		var bay := discover_bay(window,player)
		if not bay.is_empty():
			bay.profile = PROFILES[WINDOWS.find(window)]
			bays.append(bay)
			turnout_marks.append(build_turnout_mark(bay))
	print("Courtesy bays verified against route reach geometry: ",bays.size())
	var playtest_script := preload("res://player/trail/courtesy_playtest.gd")
	var launch_args := OS.get_cmdline_user_args()
	if OS.is_debug_build() or OS.has_feature("filming_shortcuts") or "--playtest" in launch_args or playtest_script.requested_filming_stage(launch_args)>=0:
		var playtest = playtest_script.new()
		add_child(playtest)
		playtest.call_deferred("setup",self,player)

func add_cap(visitor: Node3D):
	var cap := MeshInstance3D.new()
	var cap_mesh := SphereMesh.new()
	cap_mesh.radius = 0.14
	cap_mesh.height = 0.16
	cap_mesh.radial_segments = 12
	cap_mesh.rings = 6
	cap.mesh = cap_mesh
	var dyed := StandardMaterial3D.new()
	dyed.albedo_color = Color("c49b42")
	dyed.roughness = 0.88
	cap.material_override = dyed
	visitor.body.add_child(cap)
	cap.position = Vector3(0,0.745,0.015)

func setup_pressure():
	comfort_view = comfort_view or "--quiet-hiker-view" in OS.get_cmdline_user_args()
	mute_approach = mute_approach or DisplayServer.get_name()=="headless" or "--no-hiker-audio" in OS.get_cmdline_user_args()
	var fx := Shader.new()
	fx.code = EDGE_SHADER
	pressure_mat.shader = fx
	pressure_layer.layer = 6
	add_child(pressure_layer)
	pressure_layer.add_child(pressure_rect)
	pressure_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pressure_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pressure_rect.material = pressure_mat
	pressure_rect.hide()

func set_pressure(value: float, reduced_motion := false, direction := 0.0):
	var changed := not is_equal_approx(pressure,value)
	pressure = clampf(value,0.0,1.0)
	pressure_rect.visible = pressure>0.015 and not reduced_motion
	pressure_mat.set_shader_parameter("intensity",pressure)
	pressure_mat.set_shader_parameter("direction",direction)
	rim_material.set_shader_parameter("crowd",pressure)
	if changed:
		pressure_changed.emit(pressure)

func clear_pressure(stop_audio := false):
	closing_speed = 0.0
	previous_gap = INF
	set_pressure(0.0)
	if stop_audio:
		rustle.stop()
		for walker in pool:
			walker.audio.stop()

func setup_rim():
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never;
uniform float crowd = 0.0;
void fragment() {
	float grain = fract(sin(dot(floor(UV*vec2(328.0,12.0)),vec2(12.9898,78.233)))*43758.54);
	float wear = 0.72+0.15*sin(UV.x*49.0)+0.13*sin(UV.x*81.0);
	float line = smoothstep(0.04,0.51,UV.y)*(1.0-smoothstep(0.56,0.98,UV.y));
	ALBEDO = mix(vec3(0.91,0.85,0.66),vec3(1.0,0.51,0.18),crowd);
	ALPHA = line*wear*(0.53+0.43*grain)*(0.65+0.35*crowd);
}
"""
	rim_material.shader = shader

func build_turnout_mark(bay: Dictionary) -> MeshInstance3D:
	# A worn band on the real upper face. Retain the stone's facets and shading.
	var rock = route.stones[bay.index]
	var path: PackedVector2Array = rock.boundary
	var work := SurfaceTool.new()
	work.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := path.size()*6
	for i in count:
		var face := PackedVector3Array()
		var uvs := PackedVector2Array()
		for uv in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.DOWN]:
			var index := i+int(uv.x)
			var k := floori(index/6.0)%path.size()
			var edge := path[k].lerp(path[(k+1)%path.size()],float(index%6)/6.0)
			var point: Vector3 = route.top_at(rock,rock.point+edge*lerpf(0.53,0.78,uv.y))
			if not point.is_finite():
				break
			face.append(point+Vector3.UP*0.006)
			uvs.append(Vector2(float(index)/count,uv.y))
		if face.size()==6:
			for v in 6:
				work.set_uv(uvs[v])
				work.add_vertex(face[v])
	var mark := MeshInstance3D.new()
	mark.name = "TurnoutRim"+str(bay.profile)
	mark.mesh = work.commit()
	mark.material_override = rim_material
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mark)
	mark.hide()
	return mark

func show_turnout(selected: int):
	for i in turnout_marks.size():
		turnout_marks[i].visible = i==selected

func stone_contact(idx: int, player) -> Dictionary:
	var rock = route.stones[idx]
	if rock.kind==Route.BLOCK:
		return {}
	var p: Vector3 = route.top_at(rock,rock.point)
	if not p.is_finite():
		return {}
	return player.contact({"index":idx,"point":p})

func discover_bay(window: Vector2,player) -> Dictionary:
	var best := {}
	var best_distance := 99.0
	for n in range(maxi(2,ceili(window.x/Route.SPACING)),mini(route.steps.size(),floori(window.y/Route.SPACING))):
		var planted := stone_contact(route.steps[n-1],player)
		var lifted := stone_contact(route.steps[n-2],player)
		if not planted.get("supported",false) or not lifted.get("supported",false):
			continue
		var support: Vector3 = planted.position
		var foot_sign := 1-2*(n%2)
		var ref_yaw: float = player.route_yaw(-support.z)
		var body := Basis(Vector3.UP,ref_yaw)
		for idx in route.stones.size():
			var rock = route.stones[idx]
			var ahead: float = rock.point.y+support.z
			if rock.kind!=Route.STABLE or ahead<0.08 or ahead>0.90 or absf(rock.point.x-support.x)>1.08:
				continue
			var c := stone_contact(idx,player)
			if not c.get("supported",false) or c.risk>0.39:
				continue
			var p: Vector3 = c.position
			var mean: Vector3 = (p+support)*0.5
			var side_x := mean.x-Route.center(-mean.z)
			var stone_x := p.x-Route.center(-p.z)
			var local := body.inverse()*(p-support)
			var width := local.x*foot_sign
			if absf(side_x)<SHOULDER_OFFSET or stone_x*side_x<=0.0 or local.length()>player.MAX_SPAN or width< -0.22 or local.y< -0.42 or local.y>0.235 or local.z>0.40 or (width<0.16 and absf(local.z)<0.31):
				continue
			if p.distance_to(lifted.position)<0.18:
				continue
			var score := absf(-mean.z-0.5*(window.x+window.y))*0.08 - absf(side_x)*10.0
			if score<best_distance:
				best_distance = score
				best = {"index":idx,"meters":-mean.z,"position":p,"side":signf(side_x),"step":n,"support":route.steps[n-1],"lifted":route.steps[n-2]}
	return best

func reset():
	get_parent().player.rig.hiker_turn = 0.0
	for w in line:
		w.rig.hide()
		w.state = State.ABSENT
		w.brushed = false
		w.twist = 0
	line.clear()
	active_bay = {}
	wave_clock = 0.0
	next_group = 0.0
	waves_started = 0
	waves_retired = 0
	hurry = false
	response = 0.0
	contact_side = 0.0
	pending_shove = 0.0
	recovering = false
	settling = false
	wildlife_waiting = false
	chatter.reset_encounter(true)
	brush_count = 0
	gesture_count = 0
	reset_signal()
	clear_pressure(true)
	state = State.ABSENT
	passed_count = 0
	hide()

func reset_signal():
	gesture_done = false
	gesture_time = 0.0
	gesture_weight = 0.0
	close_behind = false
	show_turnout(-1)

func set_survey(active: bool):
	if active:
		chatter.panel.hide()
		clear_pressure(true)
	visible = not active and not line.is_empty()

func player_yielded(player, bay: Dictionary, player_m: float) -> bool:
	if player.holding or player.phase!=player.Phase.READY or absf(bay.meters-player_m)>1.35:
		return false
	if not player.contacts[0].supported or not player.contacts[1].supported:
		return false
	var on_stone: bool = player.contacts[0].get("index",-1)==bay.index or player.contacts[1].get("index",-1)==bay.index
	return on_stone and ((player.feet[0].x+player.feet[1].x)*0.5-Route.center(player_m))*bay.side>=SHOULDER_OFFSET

func available_turnout(player_m: float) -> int:
	for i in bays.size():
		var b: Dictionary = bays[i]
		var lead: float = [9.1,5.3,4.4,6.0][b.profile]
		if player_m >= b.meters-lead and player_m <= b.meters+1.35:
			return i
	return -1

func active_wildlife_near(player_m: float) -> bool:
	var world = get_parent()
	if world.crossing<0 or world.stage_hazards.wildlife_phase not in [1,2]:
		return false
	var crossing_m: float = world.wildlife_distance_at(world.crossing)
	if crossing_m < 0.0:
		return false
	return absf(crossing_m-player_m)<3.25 or (state!=State.ABSENT and absf(crossing_m-meters)<3.5)

# A new pair enters above the bend, never in either visible camera.
func in_view(m: float, side: float) -> bool:
	var monitor = get_parent().rear_monitor
	var cameras := [get_viewport().get_camera_3d()]
	if monitor.visible:
		cameras.append(monitor.lens)
	var base := Route.slope(Vector2(Route.center(m)+side,m))
	for cam: Camera3D in cameras:
		if not cam or cam.global_position.distance_to(base)>cam.far+2.0:
			continue
		var box := cam.get_viewport().get_visible_rect()
		for y in [0.0,0.85,1.85]:
			var point := base+Vector3.UP*float(y)
			if cam.is_position_behind(point):
				continue
			# Scale the safety margin with the lens and resolution, including PiP.
			var pixel := cam.unproject_position(point)
			var reach := cam.unproject_position(point+cam.global_basis.x*0.8)
			if box.grow(pixel.distance_to(reach)+3.0).has_point(pixel):
				return true
	return false

func request_group():
	# Debug only: accelerate an existing approach or shorten the empty gap.
	hurry = true
	next_group = wave_clock

func arrive(player_m: float):
	if player_m>=Route.FINISH-2.0 or wave_clock<next_group or line.size()>GROUP_LIMIT-2:
		return
	for w in line:
		if w.state!=State.CLEAR:
			return
	var opening := waves_started==0 and player_m<0.65
	var start := player_m-(3.25 if opening else 5.7)
	if not opening:
		# When looking uphill, enter farther around the bend or wait off camera.
		while in_view(start,0.0) or in_view(start-1.45,0.0):
			start -= 2.0
			if start < maxf(-5.7,player_m-12.0):
				return
	var count := 0
	for j in pool.size():
		var w := pool[posmod(j+2*waves_started,GROUP_LIMIT)]
		if w.state!=State.ABSENT:
			continue
		w.state = State.APPROACH
		w.profile = (waves_started+count)%OUTFITS.size()
		w.m = start-count*1.45
		w.side = 0.0
		w.lane = 0.0
		w.wait = 0.0
		w.pace = 0.65
		w.cycle = count*1.7
		w.stride = 0.5
		w.fidget = 0.0
		w.brushed = false
		w.twist = 0.0
		w.rig.reset_pose()
		w.rig.show()
		line.append(w)
		count+=1
		if count==2:
			break
	waves_started+=1
	chatter.reset_encounter()
	reset_signal()
	show()

# Clearance is independent of the sign. Never funnel a passing lane onto
# single-file treads, stairs or the blocked side of an outcrop.
func passing_lane(w: Walker, player, d: float) -> float:
	if player.holding or player.phase!=player.Phase.READY or player.stumble or player.skid!=0 or player.return_time>0.0:
		return 0.0
	if not player.contacts[0].supported or not player.contacts[1].supported:
		return 0.0
	var offset: float = player.pelvis.x-Route.center(d)
	var marked := bay_cursor>=0 and player_yielded(player,active_bay,d)
	var impatient := w.profile==0
	if w.wait < (0.28 if impatient else 0.78):
		return 0.0
	var clear := marked or absf(offset)>=0.29
	# A hurried walker will take a partially opened gap, not force a
	# stationary player out of the middle of the trail.
	if not clear and (not impatient or w.wait<1.65 or absf(offset)<0.10):
		return 0.0
	# Keep roughly a shoulder's width even when the player gives extra room.
	var width := (HIKER_LANE if clear else 0.49)/maxf(0.8,cos(Route.heading(d)))
	var lane := offset-signf(offset)*width
	if is_zero_approx(lane):
		lane = -signf(offset)*0.001
	for along in [-0.72,0.0,0.72]:
		var m: float = d+along
		if Route.walking_profile(m)!=0:
			return 0.0
		var floor_at := Route.slope(Vector2(Route.center(m)+lane,m))
		var surface: Dictionary = route.pick(floor_at+Vector3.UP,Vector3.DOWN)
		if not surface.is_empty() and route.stones[surface.index].kind==Route.BLOCK:
			return 0.0
	return lane

func advance(w: Walker, ahead: Walker, first: bool, player, d: float, dt: float):
	var gap := d-w.m
	var limit := ahead.m-QUEUE_SPACING if ahead else INF
	var brisk := w.profile==0
	var lane := 0.0
	var speed := 0.0
	if w.state==State.CLEAR:
		speed = PASS_SPEED
		lane = w.lane*(1.0-smoothstep(1.35,3.4,-gap))
	elif w.state==State.PASSING:
		lane = w.lane
		var width: float = absf(player.pelvis.x-Route.center(d)-lane)
		if w.brushed:
			speed = PASS_SPEED
		elif gap>1.75 or (gap>0.66 and width<0.46):
			lane = 0.0
			w.state = State.WAIT
			w.wait = 0.0
			w.lane = 0.0
		elif Route.walking_profile(w.m)!=0 and gap>0.72:
			# Step off the last single-file tread before moving sideways.
			speed = 0.90
			lane = 0.0
		elif absf(w.side-lane)<0.035:
			speed = PASS_SPEED
	else:
		var stop := WAIT_GAP-0.22 if brisk else WAIT_GAP
		limit = minf(limit,d-stop)
		var room := limit-w.m
		if room>0.13 or (room>0.025 and w.state!=State.WAIT):
			w.state = State.APPROACH if room>1.45 else State.FOLLOW
			var top := APPROACH_SPEED*(1.12 if brisk else 0.97)
			if hurry:
				top = 2.85
			speed = minf(top,0.18+room*1.95)
			w.wait = 0
		else:
			w.state = State.WAIT
			w.wait += dt
			if first:
				hurry = false
				w.lane = passing_lane(w,player,d)
				if w.lane!=0.0:
					w.state = State.PASSING
					lane = w.lane
	var old := w.m
	var old_side := w.side
	w.side = move_toward(w.side,lane,dt*0.89)
	w.pace = move_toward(w.pace,speed,dt*(4.1 if speed>w.pace else 6.8))
	w.m = minf(w.m+w.pace*dt,maxf(old,limit))
	var travel := Vector2(w.m-old,w.side-old_side).length()
	if w.state==State.PASSING and w.m>d+1.35:
		w.state = State.CLEAR
		passed_count+=1
		next_group = wave_clock+[6.0,7.2,8.4][waves_started%3]
	var old_cycle := w.cycle
	w.cycle += travel*TAU/1.04
	w.stride = move_toward(w.stride,clampf(travel/dt,0.0,1.0),dt*5.0)
	var was := w.fidget
	var beat := fmod(w.wait,2.28 if brisk else 5.5)
	w.fidget = sin(PI*clampf((beat-0.85)/0.62,0,1)) if w.state==State.WAIT else 0.0
	var tap := brisk and was>0.1 and w.fidget<=0.1 and w.state==State.WAIT
	if not mute_approach and not player.stumble and (tap or floori(w.cycle/PI)>floori(old_cycle/PI)):
		w.audio.global_position = Route.slope(Vector2(Route.center(w.m)+w.side,w.m))
		w.audio.pitch_scale = (0.88 if brisk else 1.04)+0.08*posmod(floori(w.cycle/PI),2)
		w.audio.volume_db = -12 if tap else -16
		w.audio.play()

func check_contact(w: Walker,player):
	if w.state!=State.PASSING or w.brushed or player.stumble:
		return
	# Trigger once when the passer draws level, even on a generous turnout.
	var delta_pos: Vector3 = w.rig.body.global_position-player.rig.body.global_position
	var along: float = delta_pos.dot(-player.facing.z)
	if along < -0.10 and w.m < -player.pelvis.z+0.40:
		return
	var side: float = signf(delta_pos.dot(player.facing.x))
	if side==0.0:
		side = -signf(player.pelvis.x-Route.center(-player.pelvis.z))
	if side==0.0:
		side = -1.0
	w.brushed = true
	brush_count+=1
	contact_side = side
	response = BRUSH_DURATION
	w.twist = -side*response
	var room: float = absf(player.pelvis.x-Route.center(-player.pelvis.z))
	pending_shove = -side*lerpf(0.55,0.33,smoothstep(0.19,0.35,room))
	if not mute_approach:
		rustle.global_position = w.rig.body.to_global(Vector3(-side*0.195,0.428,0))
		rustle.play()

func apply_shove(player,delta: float):
	if player.stumble or player.complete:
		pending_shove = 0.0
		recovering = false
		settling = false
		return
	if recovering and player.skid==0.0:
		recovering = false
		settling = true
	# Release the last few centimetres of counterlean without accumulating
	# a new standing position on every pass. A fresh step takes precedence.
	if settling:
		if player.phase!=player.Phase.READY or player.holding or player.return_time>0.0 or player.skid!=0.0:
			settling = false
		else:
			player.pelvis = player.pelvis.move_toward(player.end_body,delta*0.32)
			settling = player.pelvis!=player.end_body
	if pending_shove==0.0:
		return
	# Let a committed step touch down first. An uncommitted foot can retract.
	if player.phase!=player.Phase.READY or player.return_time>0.0:
		return
	if player.holding:
		player.withdraw(false)
		return
	# Use the existing A/D recovery and fall thresholds. Do not move either boot.
	if player.skid==0.0:
		player.end_body = player.pelvis
		player.skid = signf(pending_shove)
		player.skid_time = 0.0
		player.sway = pending_shove
		player.wet_time_left = 0.0
		player.chain = 0
	else:
		player.sway = player.skid*maxf(absf(player.sway),minf(0.68,absf(player.sway)+0.08))
	recovering = true
	pending_shove = 0.0

func tick(delta: float, player, player_m: float):
	if not player.initialized or player.complete:
		chatter.tick(delta)
		clear_pressure(true)
		hide()
		return
	wave_clock += delta
	wildlife_waiting = active_wildlife_near(player_m)
	if wildlife_waiting:
		clear_pressure(true)
		close_behind = false
		show_turnout(-1)
		chatter.tick(delta)
		chatter.panel.hide()
		return
	bay_cursor = available_turnout(player_m)
	active_bay = bays[bay_cursor] if bay_cursor>=0 else {}
	if not player.stumble:
		arrive(player_m)
	var front: Walker
	var ahead: Walker
	var second: Walker
	for w in line:
		advance(w,ahead,front==null,player,player_m,delta)
		ahead = w
		if w.state!=State.CLEAR:
			if front==null:
				front = w
			elif second==null:
				second = w
		var peek := w.fidget*(1.0 if w.profile==0 else 0.33)
		w.rig.sway = peek*0.57
		w.twist = move_toward(w.twist,0.0,delta)
		w.rig.hiker_turn = signf(w.twist)*sin(PI*absf(w.twist)/BRUSH_DURATION)
		var facing := Basis(Vector3.UP,-Route.heading(w.m)+peek*0.28)
		plant_hiker(w.rig,w.m,w.side,w.cycle,w.stride,delta,facing,peek)
		check_contact(w,player)
	apply_shove(player,delta)
	response = maxf(0.0,response-delta)
	player.rig.hiker_turn = contact_side*sin(PI*response/BRUSH_DURATION)
	# Retire only after leaving the shot, including the PiP.
	while not line.is_empty():
		var first := line[0]
		if first.state!=State.CLEAR or first.m-player_m<6.8 or in_view(first.m,first.side):
			break
		first.rig.hide()
		first.state = State.ABSENT
		line.pop_front()
	if not front:
		if state!=State.ABSENT:
			waves_retired+=1
			reset_signal()
		state = State.ABSENT
		if recovering:
			set_pressure(0.6+0.4*absf(player.sway),comfort_view or player.camera_roll<=0.02,player.skid)
		else:
			clear_pressure()
		chatter.tick(delta)
		return
	if actor!=front.rig:
		reset_signal()
	actor = front.rig
	state = front.state
	temperament = front.profile
	meters = front.m
	lateral = front.side
	update_cues(player,player_m,front,second,delta)

func update_cues(player,player_m: float,front: Walker,second: Walker,delta: float):
	var actual_gap := player_m-meters
	var bay := active_bay
	var has_turnout := bay_cursor>=0
	var quiet_opening: bool = player.steps<2 and player_m<3.2
	var close: bool = not quiet_opening and actual_gap<4.1 and actual_gap>0.4 and state in [State.APPROACH,State.FOLLOW,State.WAIT]
	var target := 0.0
	var direction := 0.0
	if close:
		var raw_close := clampf((previous_gap-actual_gap)/maxf(delta,0.001),0.0,APPROACH_SPEED) if is_finite(previous_gap) else 0.0
		previous_gap = actual_gap
		closing_speed = lerpf(closing_speed,raw_close,1.0-exp(-5.0*delta))
		var near := 1.0-smoothstep(WAIT_GAP,4.1,actual_gap)
		var queued := second!=null and second.state==State.WAIT
		target = near*(0.27+0.12*closing_speed)
		if state==State.WAIT:
			target = near*(0.64 if queued else 0.40)+0.22*smoothstep(0.5,3.2,front.wait)
	else:
		previous_gap = INF
		closing_speed = 0.0
	if state==State.PASSING and not front.brushed:
		direction = signf(player.pelvis.x-Route.center(player_m)-front.lane)
		target = lerpf(0.96,0.55,smoothstep(0.0,1.42,actual_gap))
	if recovering or response>0.0:
		direction = player.skid if recovering else -contact_side
		target = maxf(response/BRUSH_DURATION,0.6+0.4*absf(player.sway) if recovering else 0.0)
	if player.stumble:
		clear_pressure()
	else:
		set_pressure(lerpf(pressure,target,1.0-exp(-8.0*delta)),comfort_view or player.camera_roll<=0.02,direction)
	var turnout_valid: bool = has_turnout and close and absf(bay.meters-player_m)<4.0
	close_behind = close
	show_turnout(bay_cursor if turnout_valid else -1)
	if turnout_valid and not gesture_done and actual_gap<2.4 and (temperament!=2 or state==State.WAIT):
		gesture_done = true
		gesture_count += 1
		gesture_time = 0.0
		gesture_side = bay.side
		var local_center := Route.center(bay.meters)
		var outward := Vector3(signf(bay.position.x-local_center),0.0,-0.26)
		gesture_target = outward.normalized()
	if gesture_done:
		gesture_time += delta
		var wanted := smoothstep(0.0,0.25,gesture_time)*(1.0-smoothstep(1.54,1.9,gesture_time)) if turnout_valid else 0.0
		gesture_weight = move_toward(gesture_weight,wanted,delta*5.6)
	var hip: Vector3 = actor.body.global_position
	show_bay_with_hand(Basis(Vector3.UP,-Route.heading(meters)),hip)
	chatter.tick(delta)
	if quiet_opening or player.stumble:
		return
	if state==State.WAIT and turnout_valid:
		if second and second.state==State.WAIT:
			chatter.try_event("queue",second.rig.body,second.profile)
		elif bay.profile!=0 or (gesture_done and gesture_time>5.3):
			chatter.try_event("wait",actor.body,temperament)
	elif state==State.PASSING:
		if front.brushed and response>0.0:
			chatter.try_event("brush",actor.body,temperament)
		elif not front.brushed and actual_gap>0.45 and temperament!=0:
			chatter.try_event("pass",actor.body,temperament)

func nearby() -> bool:
	return visible and close_behind

func plant_hiker(walker_rig, progress: float, side: float, cycle: float, stride: float, delta: float, facing: Basis, dip := 0.0) -> Vector3:
	var path_x := Route.center(progress)+side
	var base := Route.slope(Vector2(path_x,progress))
	var feet: Array[Vector3] = []
	var swing := Vector2.ZERO
	for foot in 2:
		var angle := cycle+foot*PI
		var lift := maxf(0.0,sin(angle))*stride
		var p := base+facing*Vector3((foot*2-1)*0.137,0,cos(angle)*stride*0.23)
		var ground: Dictionary = route.pick(p+Vector3.UP*0.75,Vector3.DOWN)
		var height := Route.height(-p.z)-Route.BED_DEPTH
		if -p.z<0.0:
			height = Verge.ground_surface(p.x-Route.center(-p.z),-p.z).y
		if not ground.is_empty() and route.stones[ground.index].kind!=Route.BLOCK:
			height = ground.point.y
		p.y = height+lift*0.12+(0.045*dip if foot==1 else 0.0)
		feet.append(p)
		swing[foot] = lift*0.5
	var hip := (feet[0]+feet[1])*0.5+Vector3.UP*(0.89+0.018*absf(sin(cycle))*stride-0.026*dip)
	for foot in 2:
		hip.y = minf(hip.y,walker_rig.max_hip_y(hip,feet[foot],foot,facing))
	walker_rig.pose(hip,feet,facing,delta,swing,dip)
	return hip

func show_bay_with_hand(facing: Basis, hip: Vector3):
	if gesture_weight<=0.001:
		return
	var i := 1 if gesture_side>0.0 else 0
	var arm: Array = actor.arms[i]
	var chest: Basis = actor.body.global_basis
	var shoulder: Vector3 = hip + chest*Vector3(gesture_side*0.195,0.428,0.0)
	var elbow_old: Vector3 = arm[3].global_position
	var wrist_old: Vector3 = arm[2].global_position
	var pointing := smoothstep(0.63,0.98,gesture_time)
	var wave := sin((gesture_time-0.18)*TAU*3.4)*smoothstep(0.12,0.24,gesture_time)*(1.0-pointing)
	var upper := facing*Vector3(0.56*gesture_side,-0.28,-0.04)
	var lower := facing*Vector3(gesture_side*(0.27+0.10*wave),0.93,-0.20)
	upper = upper.lerp(facing*Vector3(0.84*gesture_side,-0.20,-0.23),pointing)
	lower = lower.lerp(gesture_target+Vector3.DOWN*0.16,pointing)
	var elbow: Vector3 = shoulder+(elbow_old-shoulder).normalized().lerp(upper.normalized(),gesture_weight).normalized()*0.30
	var wrist: Vector3 = elbow+(wrist_old-elbow_old).normalized().lerp(lower.normalized(),gesture_weight).normalized()*0.28
	actor.segment(arm[0],shoulder,elbow,facing.x)
	actor.segment(arm[1],elbow,wrist,facing.x)
	arm[3].global_position = elbow
	arm[4].global_position = wrist
	var extend := (Vector3.UP+facing.x*gesture_side*0.14*wave).normalized().lerp(gesture_target,pointing).normalized()
	var z: Vector3 = -extend
	var x: Vector3 = (-facing.z).cross(z).normalized()
	var open_palm := Basis(x,z.cross(x).normalized(),z)
	arm[2].global_transform = Transform3D(arm[2].global_basis.orthonormalized().slerp(open_palm,gesture_weight),wrist)
