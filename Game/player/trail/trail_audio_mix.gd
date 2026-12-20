extends Node
## Live-only team SFX. Music/physics/UI do not depend on these resources.
const PATH := "res://assets/audio/trail_live/"
const SILENT := -76.0
const KOREAN_BED := PATH+"ansan_forest.mp3"
var scene
var air: AudioStreamPlayer
var rain: AudioStreamPlayer
var gust: AudioStreamPlayer3D
var slip: AudioStreamPlayer
var wings: AudioStreamPlayer3D
var bird: Node
var gust_remaining := 0.0
var previous_gust := 0
var previous_slip := false
var previous_flutter := false
var previous_steps := 0
var previous_distance := 0.0
var starts := {"air":0,"rain":0,"gust":0,"slip":0,"wings":0}

func _ready() -> void:
	scene=get_parent()
	air=make_2d("air_loop",true)
	rain=make_2d("rain_leaf",true)
	slip=make_2d("slip")
	gust=make_3d("gust",4.8,23.0)
	wings=make_3d("wings",1.4,13.0)
	bird=scene.get_node_or_null("Trailside/WoodlandSparrow")
	# Normal headless route verification follows the same audio-off convention as footsteps.
	if DisplayServer.get_name()=="headless" and "--audio-smoke" not in OS.get_cmdline_user_args():
		set_process(false)

func clip(id: String) -> AudioStreamOggVorbis:
	var uri := PATH+id+".ogg"
	if not ResourceLoader.exists(uri,"AudioStreamOggVorbis"):
		return null
	return ResourceLoader.load(uri) as AudioStreamOggVorbis

func make_2d(id: String, looped: bool=false) -> AudioStreamPlayer:
	var node := AudioStreamPlayer.new()
	var audio: AudioStream = clip(id)
	if id=="air_loop" and ResourceLoader.exists(KOREAN_BED,"AudioStreamMP3"):
		var local_forest := ResourceLoader.load(KOREAN_BED) as AudioStreamMP3
		if local_forest!=null:
			audio=local_forest
	if audio!=null and looped:
		audio=audio.duplicate() as AudioStream
		audio.set("loop",true)
	node.stream=audio
	node.volume_db=SILENT
	add_child(node)
	return node

func make_3d(id: String, near: float, far: float) -> AudioStreamPlayer3D:
	var node := AudioStreamPlayer3D.new()
	node.stream=clip(id)
	node.volume_db=SILENT
	node.unit_size=near
	node.max_distance=far
	add_child(node)
	return node

func mix_loop(node: AudioStreamPlayer, id: String, target: float, delta: float, fade_speed: float=28.0) -> void:
	if node.stream==null:
		return
	if target>SILENT and not node.playing:
		node.play()
		starts[id]+=1
	node.volume_db=move_toward(node.volume_db,target,delta*fade_speed)
	if target==SILENT and node.volume_db<=SILENT and node.playing:
		node.stop()

func start_cue(node: Node, id: String, gain: float) -> void:
	if node.stream==null:
		return
	node.volume_db=gain
	node.play()
	starts[id]+=1

func clear_transients() -> void:
	gust.stop()
	slip.stop()
	wings.stop()
	gust_remaining=0.0
	previous_gust=0
	previous_slip=false
	previous_flutter=false

func _process(delta: float) -> void:
	if not is_instance_valid(scene) or not scene.player.initialized:
		return
	var p=scene.player
	var d: float=scene.distance_m
	var meters_reset: bool = d+5.0<previous_distance or (previous_steps>0 and p.steps==0)
	previous_distance=d
	previous_steps=p.steps
	if meters_reset:
		clear_transients()
	# Default Master and process/pause handling match all other course audio.
	var active: bool = not scene.tour.active and not p.complete
	var wet: bool = active and scene.rain.emitting
	# A single Ansan forest bed; the previous wind recording is only its fallback.
	mix_loop(air,"air",(-43.0 if wet else -29.0) if active else SILENT,delta)
	if wet and rain.stream!=null and not rain.playing:
		rain.volume_db=maxf(-42.0,rain.volume_db)
	# The leaf-rain follows visible course rain, not a soundtrack clock.
	var wet_gain := -24.0 if gust.playing else -20.0
	mix_loop(rain,"rain",wet_gain if wet else SILENT,delta,42.0 if wet else 96.0)
	var phase: int=scene.stage_hazards.gust_phase if active else 0
	if phase==2 and previous_gust!=2:
		var side: float=scene.stage_hazards.gust_side
		gust.global_position=p.eyes.global_position+p.facing.x*side*3.2+p.facing.z*0.35
		start_cue(gust,"gust",-17.0)
		gust_remaining=1.85
	previous_gust=phase
	if gust.playing:
		gust_remaining -= delta
		if gust_remaining<0.58 or not active:
			gust.volume_db=move_toward(gust.volume_db,SILENT,delta*76.0)
		if gust_remaining<=0.0 or gust.volume_db<=SILENT:
			gust.stop()
	var sliding: bool=active and p.skid!=0.0 and not p.stumble
	if sliding and not previous_slip:
		start_cue(slip,"slip",-21.0)
	previous_slip=sliding
	var flutter: bool=active and is_instance_valid(bird) and bird.perched.visible and bird.clips.current_animation==&"Flutter"
	if flutter and not previous_flutter:
		wings.global_position=bird.perched.global_position
		start_cue(wings,"wings",-26.0)
	previous_flutter=flutter


func _exit_tree() -> void:
	for stream_player in [air,rain,gust,slip,wings]:
		if is_instance_valid(stream_player):
			stream_player.stop()
			stream_player.stream=null