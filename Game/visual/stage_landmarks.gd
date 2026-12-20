extends RefCounted

const Course = preload("res://route.gd")

static func surface(verge,x: float,d: float) -> Vector3:
	return verge.floor_at(x,d)

static func compose(verge,course) -> void:
	var walls: Array[Transform3D]=[]
	var shelf: Array[Transform3D]=[]
	var posts: Array[Transform3D]=[]
	if course.outcrop_mesh==null:
		return
	# A steep shaded cut on one bank at the true single-file pass. Behind the
	# handline, not looming over the footpath or reading as another foothold.
	for spec: Vector4 in [
		Vector4(-3.14,22.98,1.27,1.98),Vector4(-3.83,23.95,1.73,2.97),
		Vector4(-3.39,25.03,1.58,3.0),Vector4(-4.44,25.89,1.59,2.78),
		Vector4(-3.42,26.44,1.22,1.45),Vector4(3.5,24.08,0.96,0.77)
	]:
		var rock := Vector3(spec.z*0.81,spec.w,spec.z*0.89)
		walls.append(Transform3D(Basis.from_euler(Vector3(0.10,spec.y*0.27,0.22)).scaled(rock),surface(verge,spec.x,spec.y)-Vector3.UP*0.19))
	verge.batch("NarrowGraniteCleft",walls,course.outcrop_mesh,course.outcrop_material,42.0,true)

	# The forest has a single warm ranger lantern on the outer bank, ahead of
	# the real deer crossing, with no collision, message, or aim-shaped graphic.
	var forest_d:=43.85
	var bank:=surface(verge,2.64,forest_d)
	var tall:=bank+Vector3.UP*1.40
	verge.piece(posts,bank-Vector3.UP*0.15,tall,0.057)
	verge.piece(posts,tall-Vector3.UP*0.04,tall+Vector3(-0.28,0.0,0.04),0.043)
	verge.batch("WoodsLanternTimber",posts,verge.tube(0.73,7),verge.bark(),32.0,true)
	var housing := Node3D.new()
	housing.name="WoodsLantern"
	verge.add_child(housing)
	housing.global_position=tall+Vector3(-0.25,-0.13,0.04)
	var iron:=verge.material("363734") as StandardMaterial3D
	var window:=verge.material("efd59d") as StandardMaterial3D
	window.emission_enabled=true
	window.emission=Color("efbb62")
	window.emission_energy_multiplier=0.44
	_box(housing,Vector3(0.145,0.19,0.13),Vector3.ZERO,window)
	_box(housing,Vector3(0.208,0.032,0.190),Vector3(0,0.108,0),iron)
	_box(housing,Vector3(0.189,0.032,0.172),Vector3(0,-0.108,0),iron)
	for x:float in [-0.079,0.079]:
		for z:float in [-0.071,0.071]:
			_box(housing,Vector3(0.014,0.205,0.014),Vector3(x,0,z),iron)

	# Exposed deadwood bends over the bank, not across the walking line.
	var windwood: Array[Transform3D]=[]
	for sample: Vector3 in [Vector3(-2.96,79.15,1.16),Vector3(-3.43,79.9,0.98),Vector3(3.21,91.8,1.62)]:
		var a:=surface(verge,sample.x,sample.y)
		var side:=signf(sample.x)
		var b:=a+Vector3(side*0.41,0.67*sample.z,-0.18)
		var c:=b+Vector3(side*0.52,0.42*sample.z,-0.26)
		verge.piece(windwood,a-Vector3.UP*0.15,b,0.096)
		verge.piece(windwood,b,c,0.066)
		verge.piece(windwood,b,b+Vector3(side*0.28,0.46,-0.37),0.043)
	verge.batch("StormWindshornWood",windwood,verge.tube(0.52,7),verge.bark(),36.0,true)

	# Stairs: short regular dry-stone edge, lower toward the open landing.
	for sign_x: float in [-1.0,1.0]:
		for j in 8:
			var d:=Course.STAIRS+2.35+j*0.53
			var x:=sign_x*(1.57+0.065*cos(j*0.82))
			var at:=surface(verge,x,d)
			var rock:=Vector3(0.33,lerpf(0.47,0.22,float(j)/7.0),0.35)
			shelf.append(Transform3D(Basis(Vector3.UP,0.06*sin(j*2.0)).scaled(rock),at-Vector3.UP*0.095))
	verge.batch("StairDryStoneEdge",shelf,course.outcrop_mesh,course.outcrop_material,35.0,true)

static func _box(parent: Node3D,size:Vector3,offset:Vector3,mat: Material) -> void:
	var box:=BoxMesh.new()
	box.size=size
	var mesh:=MeshInstance3D.new()
	mesh.mesh=box
	mesh.material_override=mat
	mesh.position=offset
	mesh.visibility_range_end=25.0
	parent.add_child(mesh)
