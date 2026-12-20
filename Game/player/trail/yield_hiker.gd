extends Node3D

const Route = preload("res://route.gd")
const Verge = preload("res://visual/trailside.gd")
const WalkerRig = preload("res://player/rig.gd")
const WAIT_GAP := 1.36
const BRUSH_GAP := 0.70
const SHOULDER_OFFSET := 0.28
const HIKER_LANE := 0.53
const APPROACH_SPEED := 2.00
const PASS_SPEED := 1.74
const WINDOWS := [Vector2(13.0,28.0),Vector2(43.624,44.296),Vector2(53.0,67.0),Vector2(68.0,80.0)]
const PROFILES := [0,3,1,2]
const EARLY_WOODS_PROFILE := 3
const WOODS_CUE_END_M := 46.40
const OUTFITS := [Color("407f78"), Color("a87d48"), Color("625b8d"), Color("5e803f")]
const PASS_SIDE_MIN := 0.64
const QUEUE_SPACING := 1.04
const QUEUE_WAKE_S := 0.75
enum State { ABSENT, APPROACH, WAIT, PASSING, CLEAR, PAUSED_AT_TURNOUT }

var route
var actor = WalkerRig.new()
var chatter = preload("res://player/trail/hiker_chatter.gd").new()
var queue_actor = WalkerRig.new()
var queue_m := 0.0
var queue_lateral := 0.0
var queue_gait := 0.0
var queue_clock := 0.0
var queue_wait_age := 0.0
var queue_fidget := 0.0
var queue_passes := 0
var queue_crossed := false
var signal_mark := MeshInstance3D.new()
var turnout_marks: Array[MeshInstance3D] = []
var bays: Array[Dictionary] = []
var bay_cursor := 0
# Turnouts are reusable support geometry; the clock belongs to arriving groups.
var active_bay: Dictionary = {}
var wave_clock := 0.0
var wave_ready := 0.0
var waves_started := 0
var waves_retired := 0
var temperament := 0
var observed_still_s := 0.0
var last_player_meter := INF
var wildlife_waiting := false
var opening_group := false
var state := State.ABSENT
var meters := 0.0
var lateral := 0.0
var gait := 0.0
var clock := 0.0
var passed_count := 0
var gesture_done := false
var gesture_count := 0
var gesture_time := 0.0
var gesture_weight := 0.0
var gesture_side := 1.0
var gesture_target := Vector3.RIGHT
var brush_done := false
var brush_count := 0
var brush_time := 0.0
var brush_target := Vector3.ZERO
var brush_strength := 0.0
var checked_lane_wait := 0.0
var active_lane := 0.0
var last_pass_automatic := false
var coat_materials: Array[StandardMaterial3D] = []
var coat_colors: Array[Color] = []

signal pressure_changed(value: float)

@export var comfort_view := false
@export var mute_approach := false
var pressure := 0.0
var closing_speed := 0.0
var previous_gap := INF
var pressure_layer := CanvasLayer.new()
var pressure_rect := ColorRect.new()
var pressure_mat := ShaderMaterial.new()
var foot_audio: Array[AudioStreamPlayer3D] = []
const EDGE_SHADER = """
shader_type canvas_item;
uniform float intensity : hint_range(0.0,1.0) = 0.0;
uniform float droplets : hint_range(0.0,1.0) = 0.0;
float bead(vec2 pos, vec2 center) {
	vec2 q = (pos-center)*vec2(85.0,49.0);
	return 1.0-smoothstep(0.22,1.0,length(q));
}
void fragment() {
	vec2 p = UV;
	float side = smoothstep(0.67,1.0,abs(p.x*2.0-1.0));
	float up = smoothstep(0.70,1.0,1.0-p.y);
	float bead_mask = bead(p,vec2(0.075,0.13))+bead(p,vec2(0.103,0.086))+bead(p,vec2(0.913,0.122));
	float edge = clamp(side*0.085+up*0.04,0.0,0.11)*intensity;
	float sweat = bead_mask*0.22*droplets;
	COLOR = vec4(mix(vec3(0.10,0.14,0.15),vec3(0.82,0.93,0.91),sweat*2.3),clamp(edge+sweat,0.0,0.24));
}
"""

func setup(course, player):
	route = course
	setup_pressure()
	hide()
	add_child(actor)
	for piece in actor.find_children("*","MeshInstance3D",true,false):
		piece.layers = 1
		if piece.material_override is StandardMaterial3D:
			var original: StandardMaterial3D = piece.material_override
			var shade := original.albedo_color
			if shade.r>0.45 and shade.r>shade.g*1.6 and shade.r>shade.b*1.65:
				var mat := original.duplicate() as StandardMaterial3D
				mat.albedo_color = shade.lerp(Color("407f78"),0.82)
				piece.material_override = mat
				coat_materials.append(mat)
				coat_colors.append(shade)
	setup_queue_actor()
	add_child(chatter)
	chatter.setup(get_parent())
	build_signal_marker()
	for window: Vector2 in WINDOWS:
		var bay := discover_bay(window,player)
		if not bay.is_empty():
			bay.profile = PROFILES[WINDOWS.find(window)]
			bays.append(bay)
			turnout_marks.append(build_turnout_mark(bay))
	print("Courtesy bays verified against route reach geometry: ",bays.size())
	if OS.is_debug_build() or "--playtest" in OS.get_cmdline_user_args():
		var playtest = load("res://player/trail/courtesy_playtest.gd").new()
		add_child(playtest)
		playtest.call_deferred("setup",self,player)

func setup_queue_actor() -> void:
	queue_actor.name = "TrailingHiker"
	add_child(queue_actor)
	for piece in queue_actor.find_children("*","MeshInstance3D",true,false):
		piece.layers = 1
		if piece.material_override is StandardMaterial3D:
			var shade: Color = piece.material_override.albedo_color
			if shade.r>0.45 and shade.r>shade.g*1.6 and shade.r>shade.b*1.65:
				var cloth: StandardMaterial3D = piece.material_override.duplicate()
				cloth.albedo_color = shade.lerp(Color("ad6833"),0.85)
				piece.material_override = cloth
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
	queue_actor.body.add_child(cap)
	cap.position = Vector3(0,0.745,0.015)
	queue_actor.hide()

func reset_queue() -> void:
	queue_actor.hide()
	queue_wait_age = 0.0
	queue_fidget = 0.0
	queue_lateral = 0.0
	queue_gait = 0.0
	queue_clock = 0.0
	queue_crossed = false

func tick_queue(delta: float, player, player_m: float, bay: Dictionary, passing_lane: float) -> void:
	# The rough single-file section can build an actual queue, not a timer penalty.
	if bay.profile!=0 and not opening_group:
		return
	var grounded_wait: bool = state==State.WAIT and absf(bay.meters-player_m)<3.8 and not player.holding and not player.stumble and player.phase==player.Phase.READY and player.contacts[0].supported and player.contacts[1].supported
	queue_wait_age = queue_wait_age+delta if grounded_wait else 0.0
	if not queue_actor.visible:
		if queue_wait_age<QUEUE_WAKE_S:
			return
		queue_m = maxf(0.0,meters-2.70)
		queue_actor.show()
	var passing: bool = state in [State.PASSING,State.CLEAR]
	var desired_lane: float = passing_lane if passing and queue_m>bay.meters-3.25 else 0.0
	if opening_group and player.steps<2:
		desired_lane = queue_lateral
	queue_lateral = move_toward(queue_lateral,desired_lane,1.0*delta)
	var leave_space: float = meters-QUEUE_SPACING
	if passing and absf(queue_m-player_m)<1.3:
		var player_offset: float = player.pelvis.x-Route.center(player_m)
		if absf(queue_lateral-player_offset)<0.58 and queue_m<player_m:
			leave_space = minf(leave_space,player_m-0.89)
	var old_m := queue_m
	queue_m = move_toward(queue_m,maxf(queue_m,leave_space),delta*1.67)
	var speed := (queue_m-old_m)/maxf(0.001,delta)
	queue_gait = move_toward(queue_gait,clampf(speed,0.0,1.0),delta*4.4)
	queue_clock += (queue_m-old_m)*TAU/0.96
	var stopped := grounded_wait and speed<0.08
	var age := queue_wait_age-1.72
	queue_fidget = sin(PI*clampf(age/0.68,0.0,1.0)) if stopped else 0.0
	queue_actor.sway = queue_fidget*0.53
	var look := 0.18*queue_fidget
	var facing := Basis(Vector3.UP,-Route.heading(queue_m)+look)
	plant_hiker(queue_actor,queue_m,queue_lateral,queue_clock,queue_gait,delta,facing,queue_fidget)
	if passing and queue_m>player_m+1.40 and not queue_crossed:
		queue_crossed = true
		queue_passes += 1

func setup_pressure():
	comfort_view = comfort_view or "--quiet-hiker-view" in OS.get_cmdline_user_args()
	mute_approach = mute_approach or "--no-hiker-audio" in OS.get_cmdline_user_args()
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
	var sound := preload("res://player/step_sound.gd").make_sound()
	for _i in 2:
		var foot_source := AudioStreamPlayer3D.new()
		foot_source.stream = sound
		foot_source.volume_db = -20
		foot_source.unit_size = 1.8
		foot_source.max_distance = 12
		add_child(foot_source)
		foot_audio.append(foot_source)

func set_pressure(value: float, reduced_motion := false):
	var changed := not is_equal_approx(pressure,value)
	pressure = clampf(value,0.0,1.0)
	pressure_rect.visible = pressure>0.015 and not reduced_motion
	pressure_mat.set_shader_parameter("intensity",pressure)
	pressure_mat.set_shader_parameter("droplets",smoothstep(0.52,1.0,pressure))
	if changed:
		pressure_changed.emit(pressure)

func clear_pressure(stop_audio := false):
	closing_speed = 0.0
	previous_gap = INF
	set_pressure(0.0)
	if stop_audio:
		for source in foot_audio:
			source.stop()
func build_signal_marker():
	var beacon := SphereMesh.new()
	beacon.radius = 0.06
	beacon.height = 0.155
	beacon.radial_segments = 4
	beacon.rings = 2
	var signal_material := StandardMaterial3D.new()
	signal_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	signal_material.albedo_color = Color("94d7cf")
	signal_mark.mesh = beacon
	signal_mark.material_override = signal_material
	signal_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(signal_mark)
	signal_mark.hide()

func build_turnout_mark(bay: Dictionary) -> MeshInstance3D:
	# Mark the actual selected stone. Vertices individually follow its collision mesh.
	var rock = route.stones[bay.index]
	var origin := Vector2(bay.position.x,-bay.position.z)
	var direction := Vector2(bay.side,0.0)
	var work := SurfaceTool.new()
	work.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := 0
	for lane in [-0.085,0.040]:
		var tip := origin+direction*(float(lane)+0.062)
		var wing_center := origin+direction*float(lane)
		for along in [-0.105,0.105]:
			var end := wing_center+Vector2(0.0,float(along))
			var edge := (tip-end).orthogonal().normalized()*0.021
			var points := [end-edge,end+edge,tip+edge,end-edge,tip+edge,tip-edge]
			var face := PackedVector3Array()
			for point: Vector2 in points:
				var sampled: Vector3 = route.top_at(rock,point)
				if sampled.is_finite():
					face.append(sampled+Vector3.UP*0.011)
			if face.size()!=6:
				continue
			for p: Vector3 in face:
				work.add_vertex(p)
			count += face.size()
	var mark := MeshInstance3D.new()
	mark.name = "TurnoutPaint"+str(bay.profile)
	if count>0:
		work.generate_normals()
		mark.mesh = work.commit()
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.albedo_color = Color("e3ff46")
	paint.emission_enabled = true
	paint.emission = Color("d2ff22")
	paint.emission_energy_multiplier = 1.05
	mark.material_override = paint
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
	reset_queue()
	active_bay = {}
	wave_clock = 0.0
	wave_ready = 0.0
	waves_started = 0
	waves_retired = 0
	temperament = 0
	observed_still_s = 0.0
	last_player_meter = INF
	wildlife_waiting = false
	opening_group = false
	chatter.reset_encounter(true)
	queue_passes = 0
	brush_done = false
	brush_count = 0
	brush_time = 0.0
	brush_strength = 0.0
	gesture_done = false
	gesture_count = 0
	gesture_time = 0.0
	gesture_weight = 0.0
	clear_pressure(true)
	bay_cursor = 0
	state = State.ABSENT
	passed_count = 0
	active_lane = 0.0
	checked_lane_wait = 0.0
	last_pass_automatic = false
	gait = 0.0
	clock = 0.0
	hide()
	signal_mark.hide()
	show_turnout(-1)

func set_survey(active: bool):
	if active:
		chatter.panel.hide()
		clear_pressure(true)
	visible = not active and state!=State.ABSENT

func player_yielded(player, bay: Dictionary, player_m: float) -> bool:
	if player.holding or player.phase!=player.Phase.READY or absf(bay.meters-player_m)>1.35:
		return false
	if not player.contacts[0].supported or not player.contacts[1].supported:
		return false
	return (player.contacts[0].get("index",-1)==bay.index or player.contacts[1].get("index",-1)==bay.index) and 		((player.feet[0].x+player.feet[1].x)*0.5-Route.center(player_m))*bay.side>=SHOULDER_OFFSET

func dress(profile: int):
	for i in coat_materials.size():
		coat_materials[i].albedo_color = coat_colors[i].lerp(OUTFITS[profile],0.82)

# Try an actual parallel lane only when a stopped player's torso and grounded
# boots are clear of it. Sample three separated real stone footholds.
func proactive_lane(player, bay: Dictionary, player_m: float) -> float:
	if bay.profile != 1 or absf(player_m-bay.meters)>1.10 or Route.walking_profile(player_m)!=0:
		return 0.0
	if player.holding or player.phase!=player.Phase.READY or player.stumble:
		return 0.0
	if not player.contacts[0].supported or not player.contacts[1].supported:
		return 0.0
	var body_x: float = player.pelvis.x - Route.center(player_m)
	for side in [-bay.side,bay.side]:
		for width in [0.68,0.87]:
			var lane: float = side*width
			if absf(body_x-lane)<PASS_SIDE_MIN:
				continue
			var clean := true
			for march in [-0.38,0.05,0.44]:
				var d := player_m+float(march)
				var x: float = Route.center(d)+lane
				var grounded := false
				for delta_x in [0.0,-0.12,0.12]:
					var at := Route.slope(Vector2(x+float(delta_x),d))
					var hit: Dictionary = route.pick(at+Vector3.UP*0.75,Vector3.DOWN)
					if not hit.is_empty() and hit.normal.y>0.70 and route.stones[hit.index].kind==Route.STABLE:
						grounded = true
						break
				if not grounded:
					clean = false
					break
			if clean:
				return lane
	return 0.0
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
	var crossing_m: float = Route.CROSSINGS[world.crossing]
	return absf(crossing_m-player_m)<3.25 or (state!=State.ABSENT and absf(crossing_m-meters)<3.5)

func tick(delta: float, player, player_m: float):
	if not player.initialized or player.complete:
		chatter.tick(delta)
		clear_pressure(true)
		hide()
		return
	wave_clock += delta
	wildlife_waiting = active_wildlife_near(player_m)
	var still: bool = player.phase==player.Phase.READY and not player.holding and not player.stumble and (not is_finite(last_player_meter) or absf(player_m-last_player_meter)<delta*0.20)
	last_player_meter = player_m
	observed_still_s = observed_still_s+delta if still else 0.0
	if state==State.ABSENT:
		# No invisible respawn of an active actor. An empty slot accepts one new group.
		var at_opening: bool = waves_started==0 and player_m<0.65 and player.steps==0 and not player.stumble
		if not at_opening and (player_m<17.61 or player_m>Route.FINISH-2.4 or wave_clock<wave_ready or wildlife_waiting or player.stumble):
			return
		opening_group = at_opening
		bay_cursor = available_turnout(player_m)
		active_bay = bays[bay_cursor] if bay_cursor>=0 else {"profile":-1,"meters":float(Route.FINISH)+3.0,"side":0.0,"index":-1}
		var home_profile: int = active_bay.profile if active_bay.profile>=0 else 0
		temperament = posmod(home_profile+waves_started,OUTFITS.size())
		if not opening_group:
			waves_started += 1
		meters = -1.95 if opening_group else maxf(0.0,player_m-(4.60 if active_bay.profile==EARLY_WOODS_PROFILE else 5.8))
		lateral = 0.29 if opening_group else 0.0
		if opening_group:
			queue_m = meters-QUEUE_SPACING
			queue_lateral = -0.34
			queue_actor.show()
		gait = 0.0
		active_lane = 0.0
		checked_lane_wait = 0.0
		last_pass_automatic = false
		dress(temperament)
		brush_done = false
		brush_time = 0.0
		brush_strength = 0.0
		chatter.reset_encounter()
		gesture_done = false
		gesture_time = 0.0
		gesture_weight = 0.0
		state = State.APPROACH
		show()
	if active_bay.index<0 and state in [State.APPROACH,State.WAIT]:
		var newly_reached := available_turnout(player_m)
		if newly_reached>=0:
			bay_cursor = newly_reached
			active_bay = bays[bay_cursor]
	var bay := active_bay
	var has_turnout: bool = bay.index>=0
	if opening_group and waves_started==0 and has_turnout:
		waves_started = 1
	var quiet_opening: bool = opening_group and (player.steps<2 or player_m<3.2)
	if wildlife_waiting:
		# A nearby animal actually entering the path pauses walkers in place.
		# Their route, identity and queued spacing never get replaced by the cue.
		clear_pressure(true)
		signal_mark.hide()
		show_turnout(-1)
		gesture_weight = move_toward(gesture_weight,0.0,5.6*delta)
		brush_strength = 0.0
		gait = move_toward(gait,0.0,4.4*delta)
		pose(delta)
		chatter.tick(delta)
		chatter.panel.hide()
		return
	var gap := player_m-meters
	var yielded: bool = has_turnout and player_yielded(player,bay,player_m)
	# Only the narrow-path hiker checks in closer after a full open-hand signal.
	var checkin: bool = bay.profile==0 and temperament==0 and observed_still_s>0.36 and gesture_done and absf(bay.meters-player_m)<3.8 and not yielded and not player.stumble and not player.holding and player.phase==player.Phase.READY and player.contacts[0].supported and player.contacts[1].supported
	var natural_gap: float = 1.88 if quiet_opening else [WAIT_GAP,1.28,1.56,1.44][temperament]
	var wait_gap: float = BRUSH_GAP if checkin and gesture_time>1.90 else natural_gap
	var passing_lane: float = active_lane if active_lane != 0.0 else -bay.side*HIKER_LANE
	var desired_lane := passing_lane if state==State.PASSING or state==State.CLEAR or state==State.PAUSED_AT_TURNOUT else 0.0
	if quiet_opening:
		desired_lane = lateral
	lateral = move_toward(lateral,desired_lane,delta*0.85)
	var before := meters
	match state:
		State.APPROACH,State.WAIT:
			if gap>wait_gap+0.03:
				state = State.APPROACH
				var pace: float = lerpf(1.02,APPROACH_SPEED,smoothstep(WAIT_GAP,4.55,gap))*[1.0,1.13,0.93,1.06][temperament]
				# A closer check-in uses a careful half-step, never a lunge.
				if wait_gap<WAIT_GAP and gap<WAIT_GAP+0.12:
					pace = 0.66
				meters = move_toward(meters,maxf(meters,player_m-wait_gap),delta*pace)
			else:
				state = State.WAIT
				checked_lane_wait = maxf(0.0,checked_lane_wait-delta)
				if yielded:
					active_lane = -bay.side*(0.68 if bay.profile==EARLY_WOODS_PROFILE else HIKER_LANE)
					state = State.PASSING
					clear_pressure(true)
				elif has_turnout and checked_lane_wait<=0.0:
					checked_lane_wait = 0.29
					active_lane = proactive_lane(player,bay,player_m)
					if active_lane!=0.0:
						last_pass_automatic = true
						state = State.PASSING
						clear_pressure(true)
			# A patient walker pauses on the real shoulder after the player leaves
			# the meeting, so it cannot consume every downstream encounter.
			if has_turnout and player_m>bay.meters+2.35 and state in [State.APPROACH,State.WAIT]:
				active_lane = bay.side*HIKER_LANE
				state = State.PAUSED_AT_TURNOUT
				clear_pressure(true)
		State.PASSING:
			var player_offset: float = player.pelvis.x-Route.center(player_m)
			if absf(lateral-passing_lane)<0.04 and (gap>0.82 or absf(player_offset-lateral)>(PASS_SIDE_MIN if last_pass_automatic else 0.58) or gap< -0.95):
				meters += delta*PASS_SPEED*(1.12 if last_pass_automatic else 1.0)
			if meters>player_m+1.40:
				passed_count+=1
				state = State.CLEAR
		State.CLEAR:
			meters += delta*PASS_SPEED*(1.12 if last_pass_automatic else 1.0)
			if meters>player_m+7.0 or meters>bay.meters+14.0:
				retire()
				return
		State.PAUSED_AT_TURNOUT:
			# Do not snap backwards: stop near whichever part of the turnout we reached.
			meters = move_toward(meters,maxf(meters,bay.meters+0.65),delta*0.90)
			if player_m>bay.meters+7.0:
				retire()
				return
	if meters>=Route.FINISH:
		retire()
		return
	var speed := (meters-before)/maxf(0.001,delta)
	gait = move_toward(gait,clampf(speed,0.0,1.0),delta*4.4)
	var previous_clock := clock
	clock += maxf(0.0,meters-before)*TAU/0.96
	var actual_gap := player_m-meters
	if quiet_opening or yielded or state not in [State.APPROACH,State.WAIT] or player.stumble:
		clear_pressure()
	else:
		var raw_close := clampf((previous_gap-actual_gap)/maxf(delta,0.001),0.0,APPROACH_SPEED) if is_finite(previous_gap) else 0.0
		previous_gap = actual_gap
		closing_speed = lerpf(closing_speed,raw_close,1.0-exp(-5.0*delta))
		# Pressure derives from proximity and the current approach, not elapsed time.
		var nearness := 1.0-smoothstep(WAIT_GAP,4.9,actual_gap)
		var target := 0.58*nearness if state==State.WAIT else minf(1.0,nearness*(0.76+0.31*closing_speed/APPROACH_SPEED))
		set_pressure(lerpf(pressure,target,1.0-exp(-4.0*delta)),comfort_view or player.camera_roll<=0.02)
	if not quiet_opening and not mute_approach and not player.stumble and (bay.profile!=EARLY_WOODS_PROFILE or player_m<WOODS_CUE_END_M) and speed>0.12 and floori(clock/PI)>floori(previous_clock/PI):
		var source: AudioStreamPlayer3D = foot_audio[posmod(floori(clock/PI),2)]
		source.global_position = Route.slope(Vector2(Route.center(meters)+lateral,meters))
		source.pitch_scale = 0.90 if source==foot_audio[0] else 1.02
		source.play()
	var close: bool = not quiet_opening and (bay.profile!=EARLY_WOODS_PROFILE or player_m<WOODS_CUE_END_M) and actual_gap<4.10 and actual_gap>0.40 and state in [State.APPROACH,State.WAIT]
	var turnout_valid: bool = has_turnout and close and absf(bay.meters-player_m)<4.0
	signal_mark.visible = close
	show_turnout(bay_cursor if turnout_valid else -1)
	if turnout_valid and not gesture_done and actual_gap<2.4 and (temperament!=2 or observed_still_s>0.30):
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
	if checkin and not brush_done and state==State.WAIT and actual_gap<=BRUSH_GAP+0.03:
		var player_offset: float = player.pelvis.x-Route.center(player_m)
		if absf(player_offset-lateral)<0.24:
			brush_target = player.pelvis + Vector3.UP*0.41 + Vector3(bay.side*0.15,0,0.11)
			brush_time = 0.0
			brush_done = true
			brush_count += 1
	if brush_done:
		brush_time += delta
		var touch := smoothstep(0.0,0.16,brush_time)*(1.0-smoothstep(0.22,0.47,brush_time))
		brush_strength = touch if checkin and state==State.WAIT and actual_gap<0.79 else 0.0
	pose(delta)
	tick_queue(delta,player,player_m,bay,passing_lane)
	chatter.tick(delta)
	if not quiet_opening and not player.stumble:
		if turnout_valid and state==State.WAIT:
			if queue_actor.visible and meters-queue_m <= QUEUE_SPACING+0.12:
				chatter.try_event("queue",queue_actor.body,temperament)
			elif bay.profile!=0 or (gesture_done and gesture_time>5.3):
				chatter.try_event("wait",actor.body,temperament)
		elif state==State.PASSING and absf(actual_gap)<2.0:
			chatter.try_event("pass",actor.body,temperament)

func retire():
	reset_queue()
	chatter.reset_encounter()
	clear_pressure(true)
	state = State.ABSENT
	active_bay = {}
	opening_group = false
	waves_retired += 1
	# Vary cadence deterministically; the clock never forces an outcome.
	wave_ready = wave_clock + [7.0,8.1,8.9][posmod(waves_retired-1,3)]
	hide()

func nearby() -> bool:
	return visible and signal_mark.visible

func pose(delta: float):
	var facing := Basis(Vector3.UP,-Route.heading(meters))
	var hip := plant_hiker(actor,meters,lateral,clock,gait,delta,facing)
	show_bay_with_hand(facing,hip)
	brush_shoulder(facing,hip)
	signal_mark.global_position = hip+Vector3.UP*0.89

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

func brush_shoulder(facing: Basis, hip: Vector3):
	if brush_strength<=0.001:
		return
	var hand_side := -1.0 if (brush_target-hip).dot(facing.x)<0.0 else 1.0
	var arm: Array = actor.arms[1 if hand_side>0.0 else 0]
	var shoulder: Vector3 = hip + actor.body.global_basis*Vector3(hand_side*0.195,0.428,0.0)
	var current_wrist: Vector3 = arm[2].global_position
	var to_target: Vector3 = (brush_target-shoulder).normalized()
	var hint: Vector3 = (facing.x*hand_side+Vector3.DOWN*0.6).normalized()
	var knee: Vector3 = (hint-to_target*hint.dot(to_target)).normalized()
	var goal: Vector3 = brush_target-to_target*0.09
	var wrist: Vector3 = shoulder+(current_wrist.lerp(goal,brush_strength)-shoulder).limit_length(0.577)
	var reach: float = shoulder.distance_to(wrist)
	if reach<0.03:
		return
	var along: Vector3 = (wrist-shoulder)/reach
	var midpoint: float = (0.30*0.30-0.28*0.28+reach*reach)/(2.0*reach)
	var elbow: Vector3 = shoulder+along*midpoint+knee*sqrt(maxf(0.0,0.30*0.30-midpoint*midpoint))
	actor.segment(arm[0],shoulder,elbow,facing.x)
	actor.segment(arm[1],elbow,wrist,facing.x)
	arm[3].global_position = elbow
	arm[4].global_position = wrist
	var z: Vector3 = -(wrist-elbow).normalized()
	var x: Vector3 = Vector3.UP.cross(z).normalized()
	arm[2].global_transform = Transform3D(Basis(x,z.cross(x).normalized(),z),wrist)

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


