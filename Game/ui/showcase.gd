extends Node
const MODELS = [
	preload("res://assets/wildlife/WaterDeer.glb"),
	preload("res://assets/wildlife/Boar.glb"),
	preload("res://assets/wildlife/Chipmunk.glb"),
	preload("res://assets/wildlife/Sparrow.glb"),
	preload("res://assets/wildlife/TrailSnake.glb")
]
var trail: Node3D
var animals: Array[Node3D]=[]
var hint: Label
var chosen := 0
var focus_cam: Camera3D
var motion := 0

func _ready():
	$Menu.start_requested.connect(start)

func start():
	trail=preload("res://inspect.tscn").instantiate()
	add_child(trail)
	for i in MODELS.size():
		var animal=MODELS[i].instantiate()
		trail.add_child(animal)
		var stone=trail.path.stones[trail.path.steps[i*7+1]]
		animal.position=trail.path.top_at(stone,stone.point)
		if i==4: animal.position.x-=.09
		animal.rotation.y=0.22 if i%2 else PI-.22
		var ap:AnimationPlayer=animal.find_children("*","AnimationPlayer",true,false)[0]
		var lib=ap.get_animation_library("").duplicate(true)
		ap.remove_animation_library("")
		ap.add_animation_library("",lib)
		var clip="Coiled" if i==4 else "Idle"
		ap.get_animation(clip).loop_mode=Animation.LOOP_LINEAR
		ap.play(clip)
		animals.append(animal)
	focus_cam=Camera3D.new()
	focus_cam.environment=trail.lens.environment.duplicate()
	focus_cam.environment.ambient_light_energy=0.85
	focus_cam.fov=46
	trail.add_child(focus_cam)
	var fill=OmniLight3D.new()
	fill.omni_range=3.8
	fill.light_energy=0.45
	focus_cam.add_child(fill)
	hint=Label.new()
	add_child(hint)
	hint.text="1 노루   2 멧돼지   3 다람쥐   4 참새   5 뱀     |     Space 동작    ↑↓ 돌길    Esc 메뉴"
	hint.add_theme_constant_override("outline_size",7)
	hint.add_theme_font_size_override("font_size",18)
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	hint.position+=Vector2(20,-20)
	jump(0)

func jump(i):
	chosen=i
	motion=0
	var a=animals[i]
	trail.distance_m=-a.position.z
	trail.mark.hide()
	var target=a.position+Vector3.UP*[.39,.38,.085,.065,.02][i]
	if i==4: target.x+=.09
	focus_cam.position=target+Vector3(.15,1.04 if i==4 else .60,-1.0)*[1.95,2.25,.53,.36,.53][i]
	focus_cam.look_at(target)
	focus_cam.get_child(0).light_energy=[.16,1.35,.014,.008,.016][i]
	focus_cam.make_current()

func _unhandled_key_input(event):
	if not is_instance_valid(trail) or not event.pressed or event.echo: return
	if event.keycode==KEY_ESCAPE:
		trail.queue_free()
		trail=null
		hint.queue_free()
		animals.clear()
		$Menu.return_to_menu()
	elif event.keycode==KEY_SPACE:
		var ap:AnimationPlayer=animals[chosen].find_children("*","AnimationPlayer",true,false)[0]
		var clips=ap.get_animation_list()
		motion=(clips.find(ap.current_animation)+1)%clips.size()
		var clip=clips[motion]
		ap.get_animation(clip).loop_mode=Animation.LOOP_LINEAR
		ap.play(clip,.12)
	elif event.keycode in [KEY_UP,KEY_DOWN]:
		trail.lens.make_current()
		trail.mark.show()
	elif event.keycode>=KEY_1 and event.keycode<=KEY_5:
		jump(event.keycode-KEY_1)


