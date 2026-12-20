extends Node3D
## One quiet, non-interactive woodland sparrow. Never registered with Route.
const MODEL := "res://assets/wildlife_ambient/Sparrow.glb"
const STATION := 64.30
const SHOULDER := 2.37
var level: Node3D
var clips: AnimationPlayer
var perched: Node3D
var pause_for := 4.0
var idle_turn := 0

static func compose(verge, path) -> void:
	if not ResourceLoader.exists(MODEL,"PackedScene") or path.outcrop_mesh==null:
		return
	var scene := load(MODEL) as PackedScene
	if scene==null:
		return
	var controller := new()
	controller.name="WoodlandSparrow"
	controller.level=verge.get_parent()
	verge.add_child(controller)
	var base: Vector3=verge.floor_at(SHOULDER,STATION)
	var perch := MeshInstance3D.new()
	perch.name="SparrowPerch"
	perch.mesh=path.outcrop_mesh
	perch.material_override=path.outcrop_material
	var bounds := perch.get_aabb()
	var dims := bounds.size
	perch.scale=Vector3(0.54/dims.x,0.33/dims.y,0.49/dims.z)
	perch.position=base-bounds.get_center()*perch.scale
	perch.position.y=base.y-bounds.position.y*perch.scale.y-0.05
	controller.add_child(perch)
	var triangle := TriangleMesh.new()
	triangle.create_from_faces(perch.mesh.get_faces())
	var local := perch.transform.affine_inverse()*(base+Vector3.UP)
	var result := triangle.intersect_ray(local,Vector3.DOWN)
	var top: float=base.y+0.26
	if not result.is_empty():
		top=(perch.transform*result.position).y
	controller.perched=scene.instantiate()
	controller.perched.name="SparrowRig"
	controller.add_child(controller.perched)
	var meshes := controller.perched.find_children("*","MeshInstance3D",true,false)
	var model_box := AABB()
	for i in meshes.size():
		var mesh: MeshInstance3D=meshes[i]
		var box: AABB=controller.perched.global_transform.affine_inverse()*mesh.global_transform*mesh.get_aabb()
		model_box=box if i==0 else model_box.merge(box)
	var scale_factor := 0.23/maxf(0.01,maxf(model_box.size.x,model_box.size.z))
	controller.perched.rotation.y=1.13
	controller.perched.scale=Vector3.ONE*scale_factor
	var center := model_box.get_center()
	controller.perched.position=Vector3(base.x,top,base.z)-controller.perched.basis*Vector3(center.x,model_box.position.y,center.z)
	var players := controller.perched.find_children("*","AnimationPlayer",true,false)
	if players.is_empty():
		controller.queue_free()
		return
	controller.clips=players[0]
	for clip: StringName in [&"Idle",&"Peck",&"Flutter"]:
		if not controller.clips.has_animation(clip):
			controller.queue_free()
			return
	controller.clips.animation_finished.connect(controller.idle)
	controller.idle(&"")
	controller.set_meta("visual_only",true)

func idle(clip: StringName) -> void:
	if clip != &"Idle" or not clips.is_playing():
		clips.play(&"Idle",0.10)

func _process(dt: float) -> void:
	if clips==null:
		return
	var meters: float=level.get("distance_m")
	var near := absf(meters-STATION)<12.0
	perched.visible=near
	if not near:
		pause_for=4.0
		return
	pause_for-=dt
	if pause_for>0.0:
		return
	idle_turn+=1
	clips.play(&"Flutter" if idle_turn%4==0 else &"Peck",0.10)
	pause_for=6.6 if idle_turn%4==0 else 4.2
