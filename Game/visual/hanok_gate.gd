extends Node3D

const Course = preload("res://route.gd")

# The passage spans the final two footholds. +Z faces uphill.
const RED = "a44330"
const JADE = "28665b"
const MINT = "71a48a"
const GOLD = "e3b566"
const INK = "1b3836"
const TILE = "374751"
const STONE = "938e82"
const PAVERS = ["88857c","817e76","908a7c"]
var batches := {}

func piece(color: String, at: Vector3, size: Vector3, round_post := false, rotation := Vector3.ZERO):
	var key := color + ("o" if round_post else "b")
	if not batches.has(key):
		batches[key] = []
	batches[key].append(Transform3D(Basis.from_euler(rotation).scaled_local(size),at))

func rod(color: String, a: Vector3, b: Vector3, diameter: float):
	var axis := b-a
	var key := color+"o"
	if not batches.has(key):
		batches[key] = []
	var basis := Basis(Quaternion(Vector3.UP,axis.normalized()))
	batches[key].append(Transform3D(basis.scaled_local(Vector3(diameter,axis.length()+0.012,diameter)),(a+b)*0.5))

func bake():
	for key in batches:
		var mesh: PrimitiveMesh
		if key.ends_with("o"):
			mesh = CylinderMesh.new()
			mesh.height = 1.0
			mesh.top_radius = 0.5
			mesh.bottom_radius = 0.5
			mesh.radial_segments = 12
		else:
			mesh = BoxMesh.new()
		if key.left(6) in PAVERS or key.left(6)==STONE:
			var stone := ShaderMaterial.new()
			stone.shader = preload("res://visual/gate_stone.gdshader")
			stone.set_shader_parameter("texture_stone",preload("res://textures/mossy_rock_diff_1k.jpg"))
			stone.set_shader_parameter("limestone",Color(key.left(6)))
			mesh.material = stone
		else:
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(key.left(6))
			mat.roughness = 0.86
			mesh.material = mat
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = mesh
		batch.instance_count = batches[key].size()
		for i in batch.instance_count:
			batch.set_instance_transform(i,batches[key][i])
		var item := MultiMeshInstance3D.new()
		item.multimesh = batch
		item.visibility_range_end = 65.0
		add_child(item)
	batches.clear()

# Curved eave line, steeper close to the ridge, with lifted corners.
func roof(u: float, v: float) -> Vector3:
	var rise := 0.27*pow(absf(u),4.0)*(0.46+0.54*absf(v))
	return Vector3(u*(2.68+0.29*absf(v)),3.08+0.81*pow(1.0-absf(v),1.55)+rise,v*1.39)

func _ready():
	# Wide stone apron beyond the last tread, with joints between slabs.
	for row in Course.PAVING_ROWS:
		var depth := Course.PAVING_START+(row+0.5)*Course.PAVING_DEPTH
		for col in range(-2,3):
			var tone = PAVERS[(row+col+3)%3]
			piece(tone,Vector3(col*1.08,Course.PAVING_TOP-0.09,-depth),Vector3(1.075,0.18,Course.PAVING_DEPTH-0.005))
	for side in [-1,1]:
		var x: float = side*(Course.GATE_HALF_WIDTH+0.22)
		piece(STONE,Vector3(x,0.035,0),Vector3(0.78,0.36,0.78))
		piece("91897b",Vector3(x,0.25,0),Vector3(0.63,0.16,0.63),true)
		piece(RED,Vector3(x,1.46,0),Vector3(0.405,2.34,0.405),true)
		for y in [0.34,2.27,2.39]:
			piece(INK,Vector3(x,y,0),Vector3(0.44,0.08,0.44),true)
			piece(GOLD,Vector3(x,y+0.05,0),Vector3(0.45,0.024,0.45),true)
		for layer in 4:
			var width := 0.57+layer*0.25
			var h := 2.43+layer*0.145
			piece([JADE,RED,MINT,JADE][layer],Vector3(x,h,0),Vector3(width,0.14,0.56))
			piece(JADE,Vector3(x,h+0.06,0),Vector3(0.31,0.15,width*1.36))
			for face in [-1,1]:
				piece(GOLD,Vector3(x,h+0.06,face*width*0.687),Vector3(0.115,0.115,0.025),true,Vector3(PI/2,0,0))
		for face in [-1,1]:
			rod(JADE,Vector3(x,2.4,0),Vector3(x,3.12,face*1.23),0.17)
			rod(RED,Vector3(x,2.66,0),Vector3(x+side*0.83,3.22,face*0.92),0.135)
	piece(JADE,Vector3(0,2.66,0),Vector3(4.94,0.38,0.44))
	for y in [2.45,2.87]:
		piece(RED,Vector3(0,y,0),Vector3(5.12,0.085,0.51))
		piece(GOLD,Vector3(0,y+0.05,0),Vector3(4.96,0.022,0.52))
	for face in [-1,1]:
		for i in range(-9,10):
			piece(MINT,Vector3(i*0.25,2.66,face*0.23),Vector3(0.135,0.135,0.04),false,Vector3(0,0,PI/4))
		piece(GOLD,Vector3(0,2.69,face*0.31),Vector3(1.61,0.53,0.09))
		piece(INK,Vector3(0,2.69,face*0.37),Vector3(1.56,0.48,0.06))
		var sign := Label3D.new()
		sign.text = "하  산  문"
		sign.font_size = 84
		sign.pixel_size = 0.0039
		sign.outline_size = 0
		sign.modulate = Color("ffdf9d")
		sign.position = Vector3(0,2.69,face*0.407)
		sign.rotation.y = PI if face<0 else 0
		add_child(sign)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	const ROWS = 34
	for i in ROWS:
		var u := i*2.0/ROWS-1.0
		var next := (i+1)*2.0/ROWS-1.0
		for j in range(-6,6):
			var v := j/6.0
			var w := (j+1)/6.0
			var a := roof(u,v)
			var b := roof(next,v)
			var c := roof(u,w)
			var d := roof(next,w)
			for p in [a,b,c,b,d,c]:
				surface.add_vertex(p)
			rod("52606a",a,c,0.085)
			if i==ROWS-1:
				rod("52606a",b,d,0.085)
		rod(TILE,roof(u,0)+Vector3.UP*0.08,roof(next,0)+Vector3.UP*0.08,0.22)
		for face in [-1,1]:
			var end := roof(u,face)
			rod(RED,end-Vector3.UP*0.108,roof(next,face)-Vector3.UP*0.108,0.13)
			rod(JADE,end-Vector3.UP*0.19,roof(next,face)-Vector3.UP*0.19,0.075)
			rod("829198",end,end+Vector3.BACK*face*0.032,0.101)
			rod(MINT,roof(u,0.12*face)-Vector3.UP*0.23,end-Vector3.UP*0.13,0.079)
	for side in [-1,1]:
		var tip := roof(side,0)
		rod(TILE,tip,tip+Vector3(side*0.09,0.36,0),0.19)
	surface.generate_normals()
	var tiles := MeshInstance3D.new()
	tiles.mesh = surface.commit()
	var slate := StandardMaterial3D.new()
	slate.albedo_color = Color(TILE)
	slate.cull_mode = BaseMaterial3D.CULL_DISABLED
	tiles.material_override = slate
	tiles.visibility_range_end = 65.0
	add_child(tiles)
	bake()
