extends Node3D
# A deterministic event is tied to its part of the route, not random damage.
const Course = preload("res://route.gd")
const GUST_DISTANCE := [78.7,84.3,91.5,97.0]
const GUST_SEED := 5_946_371
const GUST_COOLDOWN := 0.76
const GUST_DIRECTIONS := [-1.0,1.0,1.0,-1.0]
const WARNING := 0.83
const ACTIVE := 1.35
const DEER_STEP_X := 0.51
const DEER_STEP_Z := 0.39

var gust_phase := 0
var gust_side := 0.0
var pressure := 0.0
var wildlife_phase := 0
var gust_index := -1
var gust_age := 0.0
var gust_pending := -1
var gust_cooldown := 0.0
var gust_locations: Array[float] = []
var gust_directions: Array[float] = []
var gust_warn_times: Array[float] = []
var gust_lengths: Array[float] = []
var wildlife_point := Vector3.INF
# Stable origin complements moving animal position so a local cue never pans early.
var wildlife_side := 0
var wildlife_origin := Vector3.INF
var sign_animal := Label3D.new()
var rustle := AudioStreamPlayer3D.new()
var contact_audio := AudioStreamPlayer3D.new()
var wildlife_contacts := 0
var contacted_crossing := -1
var last_crossing := -1
var prior_deer := Vector3.INF
var rustle_crossing := -1
var rustle_count := 0
var rustle_muted := false

func _init():
	var rng:=RandomNumberGenerator.new()
	rng.seed=GUST_SEED
	var variation := -1.0 if rng.randi_range(0,1)==0 else 1.0
	for i in GUST_DISTANCE.size():
		var authored := i==0 or i==2
		gust_locations.append(float(GUST_DISTANCE[i])+(0.0 if authored else rng.randf_range(-1.13,1.16)))
		gust_directions.append([-1.0,variation,1.0,-variation][i])
		gust_warn_times.append(WARNING if i==0 else rng.randf_range(0.88,1.09))
		gust_lengths.append(ACTIVE if i==0 else rng.randf_range(1.15,1.62))

func gust_station(i: int) -> float:
	return gust_locations[i]

func gust_direction(i: int) -> float:
	return gust_directions[i]

func _ready():
	add_child(rustle)
	rustle.stream = preload("res://player/step_sound.gd").wildlife()
	rustle.unit_size = 2.6
	rustle.max_distance = 13.0
	rustle.volume_db = -10.0
	rustle_muted = "--no-stage-audio" in OS.get_cmdline_user_args()
	add_child(contact_audio)
	contact_audio.stream = preload("res://player/step_sound.gd").make_sound()
	contact_audio.unit_size = 2.0
	contact_audio.max_distance = 9.0
	contact_audio.volume_db = -11.0
	contact_audio.pitch_scale = 0.66
	add_child(sign_animal)
	sign_animal.text = "!"
	sign_animal.font_size = 61
	sign_animal.outline_size = 10
	sign_animal.pixel_size = 0.0048
	sign_animal.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign_animal.modulate = Color("f3dc9c")
	sign_animal.no_depth_test = false
	sign_animal.hide()

func _exit_tree():
	rustle.stop()
	rustle.stream = null
	contact_audio.stop()
	contact_audio.stream = null

func clear():
	rustle.stop()
	rustle_crossing = -1
	rustle_count = 0
	contact_audio.stop()
	wildlife_contacts = 0
	contacted_crossing = -1
	last_crossing = -1
	prior_deer = Vector3.INF
	gust_phase = 0
	gust_side = 0.0
	pressure = 0.0
	wildlife_phase = 0
	gust_index = -1
	gust_age = 0.0
	gust_pending = -1
	gust_cooldown = 0.0
	wildlife_point = Vector3.INF
	wildlife_origin = Vector3.INF
	wildlife_side = 0
	sign_animal.hide()

func crossing_time(delta: float,world) -> float:
	if world.crossing>=0 and world.elapsed<0.04:
		var to_crossing: float = Course.CROSSINGS[world.crossing]-world.distance_m
		if to_crossing>Course.DEER_COMMIT_DISTANCE:
			# Remain quiet on the real verge until the player is near enough to see why.
			return 0.0
	return delta

func blocks_foot(hit: Vector3) -> bool:
	if wildlife_phase!=2:
		return false
	var gap := hit-wildlife_point
	return absf(gap.y)<0.47 and Vector2(gap.x/DEER_STEP_X,gap.z/DEER_STEP_Z).length_squared()<=1.0

# Deer center travels across the same painted path as the animated actor.
# Test a swept ellipsoid on the torso and tighter lower-leg contacts rather
# than a range trigger; stationary stance outside the lane is untouched.
func intersects_sweep(point: Vector3, start: Vector3, end: Vector3, radii: Vector3) -> bool:
	var a := (start-point)/radii
	var b := (end-point)/radii
	return Geometry3D.get_closest_point_to_segment(Vector3.ZERO,a,b).length_squared()<=1.0

func check_deer_contact(world, player) -> void:
	var active := wildlife_phase==2
	if not active or not player.initialized or player.complete or player.stumble:
		last_crossing = -1
		prior_deer = Vector3.INF
		return
	var start := prior_deer if last_crossing==world.crossing and prior_deer.is_finite() else wildlife_point
	prior_deer = wildlife_point
	last_crossing = world.crossing
	if contacted_crossing==world.crossing:
		return
	var body_height := Vector3.UP*0.53
	var touched := intersects_sweep(player.pelvis-Vector3.UP*0.16,start+body_height,wildlife_point+body_height,Vector3(0.64,0.43,0.32))
	if not touched:
		var ankle := Vector3.UP*0.08
		for foot in player.feet:
			if intersects_sweep(foot+ankle,start+ankle,wildlife_point+ankle,Vector3(0.42,0.18,0.26)):
				touched = true
				break
	if not touched:
		return
	contacted_crossing = world.crossing
	wildlife_contacts += 1
	var tap_side: float = signf((wildlife_point-player.pelvis).dot(player.facing.x))
	player.brush_deer(-tap_side if tap_side!=0.0 else -float(wildlife_side))
	if not rustle_muted and DisplayServer.get_name()!="headless":
		contact_audio.global_position = wildlife_point+body_height
		contact_audio.play()

func tick(delta: float, previous: float, world):
	var d: float = world.distance_m
	var player = world.player
	if d<0.1 and previous>2.0:
		clear()
	wildlife_phase = 0
	wildlife_point = Vector3.INF
	wildlife_origin = Vector3.INF
	wildlife_side = 0
	if world.crossing>=0 and world.deer.visible:
		var crossing_m: float = Course.CROSSINGS[world.crossing]
		wildlife_side = -1 if world.crossing%2==0 else 1
		wildlife_origin = Course.slope(Course.deer_lane(world.crossing,0.0))
		wildlife_point = world.deer.global_position
		if world.elapsed>=Course.deer_warning(world.crossing):
			wildlife_phase = 2
		elif world.elapsed>=0.04 or crossing_m-d<=Course.DEER_COMMIT_DISTANCE:
			wildlife_phase = 1
		check_deer_contact(world,player)
	else:
		prior_deer = Vector3.INF
		last_crossing = -1
	if wildlife_phase==1 and world.crossing!=rustle_crossing:
		rustle_crossing = world.crossing
		rustle_count += 1
		rustle.global_position = wildlife_origin+Vector3.UP*0.45
		if not rustle_muted and DisplayServer.get_name()!="headless":
			rustle.play()
	sign_animal.visible = wildlife_phase in [1,2]
	if sign_animal.visible:
		sign_animal.global_position = wildlife_point+Vector3.UP*1.30

	gust_cooldown=maxf(0.0,gust_cooldown-delta)
	for i in gust_locations.size():
		if i>gust_index and previous<gust_locations[i] and d>=gust_locations[i]:
			gust_pending=i
	if gust_pending>=0 and (d>gust_locations[gust_pending]+1.95 or d>=Course.STAIRS-0.20):
		gust_index=maxi(gust_index,gust_pending)
		gust_pending=-1
	if gust_phase==0 and gust_pending>=0 and gust_cooldown<=0.0:
		gust_index=gust_pending
		gust_pending=-1
		gust_age=0.0
		gust_side=gust_directions[gust_index]
		gust_phase=1
	if gust_phase!=0:
		gust_age+=delta
	var gust:=0.0
	if gust_phase!=0:
		var warning:=gust_warn_times[gust_index]
		var active_time:=gust_lengths[gust_index]
		if d<Course.STORM-0.20 or d>=Course.STAIRS-0.20 or gust_age>=warning+active_time:
			gust_phase=0
			gust_side=0.0
			gust_cooldown=GUST_COOLDOWN
		elif gust_age>=warning:
			gust_phase=2
			var pulse: float=(gust_age-warning)/active_time
			gust=smoothstep(0.0,0.30,pulse)*(1.0-smoothstep(0.64,1.0,pulse))
	pressure=gust_side*gust
	player.wind_pressure=pressure
	if gust_phase==1:
		var preview:=smoothstep(0.0,0.60,gust_age)
		world.rain.direction=Vector3(gust_side*(0.38+0.37*preview),-1.0,0.08).normalized()
	elif gust_phase==2:
		world.rain.direction=Vector3(gust_side*(0.80+0.72*gust),-1.0,0.12).normalized()
