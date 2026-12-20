extends Node3D

const Route = preload("res://route.gd")
const WalkerRig = preload("res://player/rig.gd")
const WAIT_GAP := 1.36
const SHOULDER_OFFSET := 0.28
const HIKER_LANE := 0.53
const APPROACH_SPEED := 2.00
const PASS_SPEED := 1.74
const WINDOWS := [Vector2(13.0,28.0),Vector2(53.0,67.0)]
enum State { ABSENT, APPROACH, WAIT, PASSING, CLEAR }

var route
var actor = WalkerRig.new()
var signal_mark := Label3D.new()
var side_mark := Label3D.new()
var bays: Array[Dictionary] = []
var bay_cursor := 0
var state := State.ABSENT
var meters := 0.0
var lateral := 0.0
var gait := 0.0
var clock := 0.0
var passed_count := 0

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
	configure_label(signal_mark,"!",66)
	configure_label(side_mark,"양보 자리",38)
	for window: Vector2 in WINDOWS:
		var bay := discover_bay(window,player)
		if not bay.is_empty():
			bays.append(bay)
	print("Courtesy bays verified against route reach geometry: ",bays.size())
	if OS.is_debug_build() or "--playtest" in OS.get_cmdline_user_args():
		var playtest = load("res://player/trail/courtesy_playtest.gd").new()
		add_child(playtest)
		playtest.call_deferred("setup",self,player)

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
func configure_label(label: Label3D, caption: String, font_size: int):
	label.text = caption
	label.font_size = font_size
	label.outline_size = 9
	label.pixel_size = 0.0048
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.modulate = Color("f7e3ad")
	label.no_depth_test = false
	label.hide()
	add_child(label)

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
	clear_pressure(true)
	bay_cursor = 0
	state = State.ABSENT
	passed_count = 0
	gait = 0.0
	clock = 0.0
	hide()
	signal_mark.hide()
	side_mark.hide()

func set_survey(active: bool):
	if active:
		clear_pressure(true)
	visible = not active and state!=State.ABSENT

func player_yielded(player, bay: Dictionary, player_m: float) -> bool:
	if player.holding or player.phase!=player.Phase.READY or absf(bay.meters-player_m)>1.35:
		return false
	if not player.contacts[0].supported or not player.contacts[1].supported:
		return false
	return (player.contacts[0].get("index",-1)==bay.index or player.contacts[1].get("index",-1)==bay.index) and 		((player.feet[0].x+player.feet[1].x)*0.5-Route.center(player_m))*bay.side>=SHOULDER_OFFSET

func tick(delta: float, player, player_m: float):
	if bay_cursor>=bays.size() or not player.initialized or player.complete:
		clear_pressure(true)
		hide()
		return
	var bay: Dictionary = bays[bay_cursor]
	if state==State.ABSENT:
		var lead := 9.1 if bay_cursor==0 else 3.8
		if player_m<bay.meters-lead:
			return
		if player_m>bay.meters+2.0:
			bay_cursor+=1
			return
		meters = maxf(0.0,player_m-5.8)
		lateral = 0.0
		gait = 0.0
		state = State.APPROACH
		show()
	var gap := player_m-meters
	var yielded := player_yielded(player,bay,player_m)
	var passing_lane: float = -bay.side*HIKER_LANE
	var desired_lane := passing_lane if state==State.PASSING or state==State.CLEAR else 0.0
	lateral = move_toward(lateral,desired_lane,delta*0.85)
	var before := meters
	match state:
		State.APPROACH,State.WAIT:
			if gap>WAIT_GAP+0.03:
				state = State.APPROACH
				var pace := lerpf(1.02,APPROACH_SPEED,smoothstep(WAIT_GAP,4.55,gap))
				meters = move_toward(meters,player_m-WAIT_GAP,delta*pace)
			else:
				state = State.WAIT
				if yielded:
					state = State.PASSING
					clear_pressure(true)
			# Ignoring is safe; the hiker never fades while waiting nearby.
			if player_m>bay.meters+5.5 and gap>3.6:
				retire()
				return
		State.PASSING:
			var player_offset: float = player.pelvis.x-Route.center(player_m)
			if absf(lateral-passing_lane)<0.04 and (gap>0.82 or absf(player_offset-lateral)>0.58 or gap< -0.95):
				meters += delta*PASS_SPEED
			if meters>player_m+1.40:
				passed_count+=1
				state = State.CLEAR
		State.CLEAR:
			meters += delta*PASS_SPEED
			if meters>player_m+7.0 or meters>bay.meters+14.0:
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
	if yielded or state not in [State.APPROACH,State.WAIT] or player.stumble:
		clear_pressure()
	else:
		var raw_close := clampf((previous_gap-actual_gap)/maxf(delta,0.001),0.0,APPROACH_SPEED) if is_finite(previous_gap) else 0.0
		previous_gap = actual_gap
		closing_speed = lerpf(closing_speed,raw_close,1.0-exp(-5.0*delta))
		# Pressure derives from proximity and the current approach, not elapsed time.
		var nearness := 1.0-smoothstep(WAIT_GAP,4.9,actual_gap)
		var target := 0.58*nearness if state==State.WAIT else minf(1.0,nearness*(0.76+0.31*closing_speed/APPROACH_SPEED))
		set_pressure(lerpf(pressure,target,1.0-exp(-4.0*delta)),comfort_view or player.camera_roll<=0.02)
	if not mute_approach and not player.stumble and speed>0.12 and floori(clock/PI)>floori(previous_clock/PI):
		var source: AudioStreamPlayer3D = foot_audio[posmod(floori(clock/PI),2)]
		source.global_position = Route.slope(Vector2(Route.center(meters)+lateral,meters))
		source.pitch_scale = 0.90 if source==foot_audio[0] else 1.02
		source.play()
	var close := actual_gap<3.20 and actual_gap>0.40 and state in [State.APPROACH,State.WAIT]
	signal_mark.visible = close
	side_mark.visible = close and absf(bay.meters-player_m)<4.0
	side_mark.global_position = bay.position+Vector3.UP*0.32
	pose(delta)

func retire():
	clear_pressure(true)
	state = State.ABSENT
	bay_cursor += 1
	hide()

func nearby() -> bool:
	return visible and signal_mark.visible

func pose(delta: float):
	var path_x := Route.center(meters)+lateral
	var base := Route.slope(Vector2(path_x,meters))
	var facing := Basis(Vector3.UP,-Route.heading(meters))
	var feet: Array[Vector3] = []
	var swing := Vector2.ZERO
	for foot in 2:
		var angle := clock+foot*PI
		var lift := maxf(0.0,sin(angle))*gait
		var p := base+facing*Vector3((foot*2-1)*0.137,0,cos(angle)*gait*0.23)
		var ground: Dictionary = route.pick(p+Vector3.UP*0.75,Vector3.DOWN)
		var height := Route.height(-p.z)-Route.BED_DEPTH
		if not ground.is_empty() and route.stones[ground.index].kind!=Route.BLOCK:
			height = ground.point.y
		p.y = height+lift*0.12
		feet.append(p)
		swing[foot] = lift*0.5
	var hip := (feet[0]+feet[1])*0.5+Vector3.UP*(0.89+0.018*absf(sin(clock))*gait)
	for foot in 2:
		hip.y = minf(hip.y,actor.max_hip_y(hip,feet[foot],foot,facing))
	actor.pose(hip,feet,facing,delta,swing,0)
	signal_mark.global_position = hip+Vector3.UP*0.94
