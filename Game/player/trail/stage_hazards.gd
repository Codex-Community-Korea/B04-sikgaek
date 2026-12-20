extends Node3D
# A deterministic event is tied to its part of the route, not random damage.
const Course = preload("res://route.gd")
const GUST_DISTANCE := [78.7,91.5]
const GUST_DIRECTIONS := [-1.0,1.0]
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
var wildlife_point := Vector3.INF
var sign_animal := Label3D.new()

func _ready():
	add_child(sign_animal)
	sign_animal.text = "!"
	sign_animal.font_size = 61
	sign_animal.outline_size = 10
	sign_animal.pixel_size = 0.0048
	sign_animal.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign_animal.modulate = Color("f3dc9c")
	sign_animal.no_depth_test = false
	sign_animal.hide()

func clear():
	gust_phase = 0
	gust_side = 0.0
	pressure = 0.0
	wildlife_phase = 0
	gust_index = -1
	gust_age = 0.0
	wildlife_point = Vector3.INF
	sign_animal.hide()

func crossing_time(delta: float,world) -> float:
	if world.crossing>=0 and world.elapsed>=0.03 and world.elapsed<0.54:
		var to_crossing: float = Course.CROSSINGS[world.crossing]-world.distance_m
		if to_crossing>1.35 and to_crossing<3.50:
			# Wait at the visible verge. Once close, the player gets ~0.52s to read it.
			return 0.0
	return delta

func blocks_foot(hit: Vector3) -> bool:
	return wildlife_phase==2 and absf(hit.x-wildlife_point.x)<=DEER_STEP_X and absf(hit.z-wildlife_point.z)<=DEER_STEP_Z

func tick(delta: float, previous: float, world):
	var d: float = world.distance_m
	var player = world.player
	if d<0.1 and previous>2.0:
		clear()
	wildlife_phase = 0
	wildlife_point = Vector3.INF
	if world.crossing>=0 and world.deer.visible:
		wildlife_point = world.deer.global_position
		wildlife_phase = 1 if world.elapsed<0.55 else (2 if world.elapsed<1.66 else 3)
	sign_animal.visible = wildlife_phase in [1,2]
	if sign_animal.visible:
		sign_animal.global_position = wildlife_point+Vector3.UP*1.30

	for i in GUST_DISTANCE.size():
		if i>gust_index and previous<GUST_DISTANCE[i] and d>=GUST_DISTANCE[i]:
			gust_index = i
			gust_age = 0.0
			gust_side = GUST_DIRECTIONS[i]
			gust_phase = 1
	if gust_phase!=0:
		gust_age += delta
	var gust := 0.0
	if gust_phase!=0 and (d<Course.STORM-0.2 or d>=101.7 or gust_age>=WARNING+ACTIVE):
		gust_phase = 0
		gust_side = 0.0
	elif gust_phase!=0 and gust_age>=WARNING:
		gust_phase = 2
		var pulse := (gust_age-WARNING)/ACTIVE
		gust = smoothstep(0.0,0.30,pulse)*(1.0-smoothstep(0.64,1.0,pulse))
	pressure = gust_side*gust
	player.wind_pressure = pressure
	if gust_phase==1:
		var preview := smoothstep(0,0.56,gust_age)
		world.rain.direction = Vector3(gust_side*(0.38+0.33*preview),-1.0,0.08).normalized()
	elif gust_phase==2:
		world.rain.direction = Vector3(gust_side*(0.70+0.61*gust),-1.0,0.12).normalized()
