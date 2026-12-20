extends Node

## Rendering-only. The active gameplay camera decides which visitor blocks the
## player's torso. Compatibility does not support GeometryInstance transparency,
## so visuals briefly use per-visitor alpha materials, then restore opaque ones.
const MIN_OPACITY := 0.24
var walker
var visitors: Array[Node3D] = []
var packet_sets: Array = [[],[]]
var amounts: Array[float] = [1.0,1.0]
var targets: Array[float] = [1.0,1.0]

func bind_polish(player, source: Array) -> void:
	name="HikerOcclusion"
	process_priority=30
	walker=player
	for i in source.size():
		var visitor: Node3D=source[i]
		visitors.append(visitor)
		var copies: Dictionary={}
		for mesh: MeshInstance3D in visitor.find_children("*","MeshInstance3D",true,false):
			if mesh.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
				continue
			var original:=mesh.material_override as StandardMaterial3D
			if original==null:
				continue
			if not copies.has(original):
				var duplicate:=original.duplicate() as StandardMaterial3D
				duplicate.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
				copies[original]=duplicate
			packet_sets[i].append({"mesh":mesh,"solid":original,"ghost":copies[original]})

func _process(delta: float) -> void:
	if not is_instance_valid(walker) or not walker.initialized:
		return
	var active: Camera3D=get_viewport().get_camera_3d()
	var game: Node=walker.get_parent()
	var rear: Node=game.get_node_or_null("Rear")
	var sees_body: bool=active!=null and (active==rear or active==game.cinematic) and not game.tour.active
	for i in visitors.size():
		var hiker:=visitors[i]
		var visible_hiker:=hiker.is_visible_in_tree()
		var strength:=estimate(active,hiker) if sees_body and visible_hiker else 0.0
		targets[i]=lerpf(1.0,MIN_OPACITY,strength)
		var value:=move_toward(amounts[i],targets[i],delta*(4.45 if targets[i]<amounts[i] else 3.70)) if visible_hiker else 1.0
		if not is_equal_approx(amounts[i],value):
			amounts[i]=value
			_apply(i,value)

func estimate(cam: Camera3D, hiker: Node3D) -> float:
	if cam==null or not is_instance_valid(hiker):
		return 0.0
	var torso: Vector3=walker.rig.body.global_transform*Vector3(0.0,0.30,0.0)
	var origin:=cam.global_position
	var axis:=torso-origin
	var depth2:=axis.length_squared()
	if depth2<0.65 or depth2>42.25 or cam.is_position_behind(torso):
		return 0.0
	var body: Transform3D=hiker.body.global_transform
	var chest:=body*Vector3(0.0,0.34,0.0)
	var line: float=(chest-origin).dot(axis)/depth2
	if line<=0.03 or line>=0.97 or cam.is_position_behind(chest):
		return 0.0
	var radial:=chest.distance_to(origin+axis*line)
	var world_overlap:=1.0-smoothstep(0.23,0.48,radial)
	if world_overlap<=0.0:
		return 0.0
	var pixel:=cam.unproject_position(chest)
	var avatar_pixel:=cam.unproject_position(torso)
	var width:=maxf(1.0,cam.unproject_position(chest+cam.global_basis.x*0.27).distance_to(pixel))
	var height:=maxf(1.0,cam.unproject_position(chest+cam.global_basis.y*0.43).distance_to(pixel))
	var diff:=pixel-avatar_pixel
	var projected:=Vector2(diff.x/width,diff.y/height).length()
	var screen_overlap:=1.0-smoothstep(0.67,1.34,projected)
	return minf(world_overlap,screen_overlap)*smoothstep(0.03,0.09,line)*(1.0-smoothstep(0.88,0.97,line))

func _apply(index: int, opacity: float) -> void:
	for packet: Dictionary in packet_sets[index]:
		var mesh: MeshInstance3D=packet.mesh
		var original: StandardMaterial3D=packet.solid
		var transient: StandardMaterial3D=packet.ghost
		if opacity>=0.999:
			if mesh.material_override!=original:
				mesh.material_override=original
		else:
			var color:=original.albedo_color
			color.a*=opacity
			transient.albedo_color=color
			if mesh.material_override!=transient:
				mesh.material_override=transient