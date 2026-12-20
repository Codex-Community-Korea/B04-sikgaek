extends RefCounted
# The team GLB is a visual child. The original crossing actor owns all movement
# and gameplay occupancy; imported in-place animation cannot change those.
const MODEL_PATH := "res://assets/wildlife/WaterDeer.glb"
const BODY_LENGTH := 1.38
const RIM_SHADER = preload("res://visual/water_deer_rim.gdshader")

var visual: Node3D
var mixer: AnimationPlayer
var visual_clip: StringName = &""
var base_height := 0.0
var rim := ShaderMaterial.new()

func attach(root: Node3D) -> bool:
	if not ResourceLoader.exists(MODEL_PATH,"PackedScene"):
		return false
	var packed := ResourceLoader.load(MODEL_PATH,"PackedScene") as PackedScene
	if packed==null:
		return false
	var instance := packed.instantiate()
	if not instance is Node3D:
		instance.free()
		return false
	var animations := instance.find_children("*","AnimationPlayer",true,false)
	if animations.is_empty():
		instance.free()
		return false
	var candidate := animations.front() as AnimationPlayer
	for required in [&"Idle",&"Alert",&"Run",&"Leap"]:
		if not candidate.has_animation(required):
			instance.free()
			return false
	var container := Node3D.new()
	container.name = "WaterDeerVisual"
	root.add_child(container)
	container.add_child(instance)
	rim.shader = RIM_SHADER
	rim.render_priority = 2
	var bounds := AABB()
	var found_mesh := false
	for child in instance.find_children("*","MeshInstance3D",true,false):
		var mesh := child as MeshInstance3D
		if not mesh.mesh:
			continue
		mesh.material_overlay = rim
		var local := container.global_transform.affine_inverse()*mesh.global_transform
		var part := local*mesh.get_aabb()
		bounds = bounds.merge(part) if found_mesh else part
		found_mesh = true
	if not found_mesh or bounds.size.x<=0.001:
		root.remove_child(container)
		container.free()
		return false
	# Team model is authored facing +X. Preserve feet at the existing actor base.
	var factor := BODY_LENGTH/bounds.size.x
	container.scale = Vector3.ONE*factor
	var center := bounds.get_center()
	container.position = Vector3(-center.x,-bounds.position.y,-center.z)*factor
	base_height = container.position.y
	for child in instance.find_children("*","CollisionObject3D",true,false):
		var collision := child as CollisionObject3D
		collision.collision_layer = 0
		collision.collision_mask = 0
	visual = container
	mixer = candidate
	return true

func animate(crossing_elapsed: float, actor_visible: bool):
	if visual==null or mixer==null:
		return
	if not actor_visible:
		if not visual_clip.is_empty():
			mixer.stop()
			visual_clip = &""
		return
	var clip: StringName = &"Idle" if crossing_elapsed==0.0 else (&"Alert" if crossing_elapsed<0.55 else (&"Leap" if crossing_elapsed>=1.06 and crossing_elapsed<1.35 else &"Run"))
	if clip!=visual_clip or (not mixer.is_playing() and clip==&"Run"):
		mixer.play(clip,0.07,1.20 if clip==&"Run" else 1.0)
		visual_clip = clip
	var normalized := clampf((crossing_elapsed-0.55)/1.3,0.0,1.0)
	# Cancel placeholder body bounce for the rig only; its clip supplies the motion.
	visual.position.y = base_height-0.24*absf(sin(normalized*TAU))
	# Brighter after the actor steps into the lane; no periodic strobing.
	var in_lane := smoothstep(0.55,0.83,crossing_elapsed)*(1.0-smoothstep(1.58,1.85,crossing_elapsed))
	rim.set_shader_parameter("rim_opacity",lerpf(0.68,0.88,in_lane) if crossing_elapsed>0.0 else 0.0)
	rim.set_shader_parameter("width_m",lerpf(0.014,0.019,in_lane))
