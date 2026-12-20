extends Camera3D

# Test-only view. Distance here is never used for player progress.
const Route = preload("res://route.gd")
const BOUNDARIES := [0.0,Route.FOREST,Route.STORM,Route.STAIRS,Route.FINISH]
const SECTIONS := ["돌길","숲길","비바람","돌계단","도착"]
var position_m := 0.0
const PREVIEW_SECONDS := 6.0
const TOUR_SPEED := 3.4
var time_left := 0.0
var active := false
var original: Camera3D
var world
var saved_crossing := -1
var saved_elapsed := 0.0

func start(at: float, display: Camera3D, map):
	original = display
	world = map
	saved_crossing = world.crossing
	saved_elapsed = world.elapsed
	world.crossing = -1
	position_m = clampf(at,0.0,Route.FINISH)
	time_left = PREVIEW_SECONDS
	active = true
	make_current()
	look_along_route()

func close():
	active = false
	time_left = 0.0
	original.make_current()
	world.crossing = saved_crossing
	world.elapsed = saved_elapsed
	world.update_events(0.0,world.distance_m,world.player.pelvis)

# Reserved for test fixtures; production input cannot relocate the camera.
func seek(index: int):
	position_m = BOUNDARIES[index]
	look_along_route()

func tick(delta: float):
	time_left = maxf(0.0,time_left-delta)
	var old := position_m
	var ease := smoothstep(0.0,0.42,PREVIEW_SECONDS-time_left)*smoothstep(0.0,0.65,time_left)
	position_m = minf(Route.FINISH,position_m+delta*TOUR_SPEED*ease)
	var actual: float = world.distance_m
	world.distance_m = position_m
	world.update_events(delta,old,Route.slope(Vector2(Route.center(position_m),position_m)))
	world.distance_m = actual
	look_along_route()

func look_along_route():
	var here := Route.slope(Vector2(Route.center(position_m),position_m))
	var heading := -Route.heading(position_m)
	global_position = here+Vector3(0,2.30,2.75).rotated(Vector3.UP,heading)
	var ahead := minf(Route.FINISH,position_m+4.2)
	var center := Route.slope(Vector2(Route.center(ahead),ahead))
	look_at(center+Vector3.UP*0.50)
