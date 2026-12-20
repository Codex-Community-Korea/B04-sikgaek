extends Camera3D
## Scene-only celebration from the Map team's finish_view at 301f5a5/efc6ebf.
## The real two feet and the scored finish remain owned by the player/trail.
const Course = preload("res://route.gd")
const DURATION := 1.65
const PERIOD := 0.64
const SPEED := 2.05
var entered := false
var target := Vector3.ZERO
var offset := Vector3.ZERO
var runner_start := Vector3.ZERO
var finish_at := Course.slope(Vector2(Course.center(Course.FINISH),Course.FINISH))
var fill := DirectionalLight3D.new()
var runner
var presentation_time := 0.0

func _ready():
	# Walker solves physical feet first. The finished rig then gets its own
	# positional playback without competing with forces or the contact solver.
	process_physics_priority = 80
	add_child(fill)
	fill.top_level = true
	fill.global_rotation_degrees = Vector3(-38,156,0)
	fill.light_color = Color("ffebcd")
	fill.light_energy = 0.44
	fill.hide()

func show_goal(player, seconds: float):
	runner=player
	presentation_time=seconds

func _physics_process(delta: float):
	if not is_instance_valid(runner) or not runner.complete:
		return
	celebrate(runner,presentation_time,delta)

func stop_goal():
	if is_instance_valid(runner):
		runner.rig.victory=0.0
	runner=null
	entered=false
	fill.hide()

func frame_camera():
	var size := get_viewport().get_visible_rect().size
	var aspect := size.x/maxf(1.0,size.y)
	position = target+offset*maxf(1.0,1.55/aspect)
	look_at(target)
	rotate_object_local(Vector3.UP,-atan(0.36*tan(deg_to_rad(fov*0.5))*aspect))

func celebrate(player, seconds: float, delta: float):
	var rig = player.rig
	if not entered:
		entered = true
		runner_start = (player.feet[0]+player.feet[1])*0.5
		make_current()
		fill.show()
	var t := minf(seconds,DURATION)
	var blend := smoothstep(0,0.23,t)
	var path_start := finish_at+Vector3.UP*Course.PAVING_TOP
	path_start.z = minf(path_start.z,runner_start.z)
	var origin := runner_start.lerp(path_start,blend)+Vector3.FORWARD*SPEED*t
	var cycle := t/PERIOD+0.5
	var stride := Vector2.ZERO
	var shoes: Array[Vector3] = []
	for i in 2:
		var u := fposmod(cycle+i*0.5,1.0)
		# Planted shoes travel backwards at ground speed, then swing clear.
		var swing := clampf((u-0.36)/0.64,0.0,1.0)
		var z := SPEED*PERIOD*(minf(u,0.36)-0.18)
		var y := 0.0
		if u>0.36:
			z += 0.105*sin(TAU*swing)-SPEED*PERIOD*0.36*smoothstep(0.12,0.91,swing)
			y = sin(PI*swing)*(0.28+0.13*cos(PI*swing))
		var shoe := origin+Vector3((i*2-1)*0.108,y,z)
		shoes.append(player.feet[i].lerp(shoe,blend))
		stride[i] = swing*blend
	var bob := -0.048*cos(2.0*TAU*(cycle-0.18))
	var hips := origin+Vector3(0.025*sin(TAU*cycle),0.916+bob,0)
	rig.victory = smoothstep(0.04,0.48,t)
	# Temporarily pose neutral soles on the scenery-only run-out. Preserve
	# the current live support data and sole orientations for R and scoring.
	var support_normals: Array = rig.soles.duplicate()
	var support_yaws: Array = rig.sole_yaws.duplicate()
	rig.soles.assign([Vector3.UP,Vector3.UP])
	rig.sole_yaws.assign([0.0,0.0])
	rig.pose(player.pelvis.lerp(hips,blend),shoes,Basis.IDENTITY,delta,stride,0.0)
	rig.soles.assign(support_normals)
	rig.sole_yaws.assign(support_yaws)
	if player.stable_camera:
		# Comfort is a fixed wider shot of the same workout; hands still celebrate.
		target=finish_at+Vector3(0.0,1.44,-1.08)
		offset=Vector3(2.04,0.52,-5.35)
		fov=57.0
		frame_camera()
		return
	var zoom := smoothstep(0,1.40,t)
	target = origin+Vector3.UP*lerpf(1.89,1.02,zoom)
	offset = Vector3(1.35,0.1,-5.65).lerp(Vector3(1.93,0.14,-2.94),zoom)
	fov = lerpf(51.0,46.0,zoom)
	frame_camera()
