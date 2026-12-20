extends RefCounted

const PBR := "res://assets/scanned_moss/mossy_rock/"
const ROCK_SET := "res://assets/scanned_moss/rock_moss_set_01/rock_moss_set_01_1k.gltf"

static func texture_at(name: String) -> Texture2D:
	var path := PBR+name
	if ResourceLoader.exists(path,"Texture2D"):
		return ResourceLoader.load(path,"Texture2D") as Texture2D
	return null

static func bind_tread_material(course) -> void:
	var diffuse := texture_at("mossy_rock_diff_1k.jpg")
	var normal := texture_at("mossy_rock_nor_gl_1k.jpg")
	var roughness := texture_at("mossy_rock_rough_1k.jpg")
	if diffuse==null or normal==null or roughness==null:
		return
	for material in course.palette:
		var strength = material.get_shader_parameter("moss")
		if strength==null or float(strength)<=0.01:
			continue
		material.set_shader_parameter("scanned_moss_albedo",diffuse)
		material.set_shader_parameter("scanned_moss_normal",normal)
		material.set_shader_parameter("scanned_moss_roughness",roughness)
		material.set_shader_parameter("scanned_moss_on",true)

static func place_scan_subset(verge,course) -> void:
	if not ResourceLoader.exists(ROCK_SET,"PackedScene"):
		return
	var imported := ResourceLoader.load(ROCK_SET,"PackedScene") as PackedScene
	if imported==null:
		return
	var source := imported.instantiate()
	var meshes: Array[Mesh] = []
	for child in source.find_children("*","MeshInstance3D",true,false):
		var model := child as MeshInstance3D
		if model.mesh and model.mesh.get_aabb().size.length()>0.01:
			meshes.append(model.mesh)
	source.free()
	if meshes.is_empty():
		return
	var groups: Array = [[],[],[]]
	# d, side of rope, total footprint, extra clearance beyond the rope.
	for i in 9:
		var entry: Vector4 = [
			Vector4(0.72,-1,0.68,0.56),Vector4(1.58,1,0.78,0.49),Vector4(6.3,1,0.55,0.73),
			Vector4(17.7,-1,0.78,0.58),Vector4(19.6,1,0.72,0.53),Vector4(48.5,1,0.57,0.74),
			Vector4(77.8,1,0.59,0.65),Vector4(78.7,-1,0.68,0.58),Vector4(94.4,1,0.52,0.76)
		][i]
		var k := i%3
		var sample := meshes[mini(k*2,meshes.size()-1)]
		var bounds := sample.get_aabb()
		var span := maxf(bounds.size.x,bounds.size.z)
		var scale_factor := entry.z/maxf(span,0.01)
		var shape := Basis.from_euler(Vector3(0.07*sin(i),i*2.37,0.10*cos(i))).scaled(Vector3.ONE*scale_factor)
		var half := bounds.get_center()
		var origin := Vector3(half.x,bounds.position.y,half.z)
		var lane: float = verge.rail_offset(course,entry.y,entry.x)+entry.y*entry.w
		var bank: Vector3 = verge.floor_at(lane,entry.x)-Vector3.UP*0.045
		groups[k].append(Transform3D(shape,bank-shape*origin))
	for k in 3:
		verge.batch("ScannedVergeMoss"+str(k),groups[k],meshes[mini(k*2,meshes.size()-1)],null,18.0,true)
	verge.set_meta("scan_moss_verge_count",9)
