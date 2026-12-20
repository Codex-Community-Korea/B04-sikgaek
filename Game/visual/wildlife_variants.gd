extends RefCounted
# Preserve the original skin and native in-place clips; terrain owns motion.
const RIM = preload("res://visual/water_deer_rim.gdshader")
const MODEL := {1:"res://assets/wildlife/Boar.glb",2:"res://assets/wildlife/TrailSnake.glb"}
const CLIPS := {1:[&"Idle",&"Sniff",&"Run",&"Charge"],2:[&"Coiled",&"CoilUp",&"Slither"]}
var models: Dictionary = {}
var players: Dictionary = {}
var rims: Dictionary = {}
var current := 0

func available(species: int) -> bool:
	return species==0 or models.has(species)

func attach(actor: Node3D) -> void:
	for species: int in MODEL:
		var path: String = MODEL[species]
		if not ResourceLoader.exists(path,"PackedScene"):
			continue
		var pack := ResourceLoader.load(path,"PackedScene") as PackedScene
		if not pack:
			continue
		var body := pack.instantiate() as Node3D
		if not body:
			continue
		var animations := body.find_children("*","AnimationPlayer",true,false)
		if animations.is_empty():
			body.free()
			continue
		var player := animations.front() as AnimationPlayer
		var complete := true
		for clip in CLIPS[species]:
			complete = complete and player.has_animation(clip)
		if not complete:
			body.free()
			continue
		var holder := Node3D.new()
		holder.name = "BoarVisual" if species==1 else "SnakeVisual"
		actor.add_child(holder)
		holder.add_child(body)
		if species==1:
			body.position.x=-0.10 # Center the actual rig, not the snout.
		else:
			body.position.x=0.30 # Skin origin is at the head.
		var rim := ShaderMaterial.new()
		rim.shader=RIM
		rim.set_shader_parameter("width_m",0.015 if species==1 else 0.004)
		rim.set_shader_parameter("rim_color",Color(0.99,0.76,0.48) if species==1 else Color(0.83,0.91,0.51))
		rim.set_shader_parameter("rim_opacity",0.0)
		for mesh in body.find_children("*","MeshInstance3D",true,false):
			mesh.material_overlay=rim
		for coll in body.find_children("*","CollisionObject3D",true,false):
			coll.collision_layer=0
			coll.collision_mask=0
		holder.hide()
		models[species]=holder
		players[species]=player
		rims[species]=rim

func update(species: int, phase: int, progress: float) -> void:
	if current!=species:
		if models.has(current):
			models[current].hide()
			players[current].stop()
		current=species
	if not models.has(species):
		return
	models[species].show()
	var clip: StringName
	if species==1:
		clip=&"Idle" if phase==0 else (&"Sniff" if phase==1 else (&"Charge" if progress<0.75 else &"Run"))
	else:
		clip=&"Coiled" if phase==0 else (&"CoilUp" if phase==1 or progress in [0.0,1.0] else &"Slither")
	var player: AnimationPlayer=players[species]
	if player.current_animation!=clip or not player.is_playing():
		player.play(clip,0.085)
	rims[species].set_shader_parameter("rim_opacity",[0.20,0.67,0.85][phase])
