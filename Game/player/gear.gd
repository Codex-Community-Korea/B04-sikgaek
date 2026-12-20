extends RefCounted

# Cross sections in millimetres: height, half width, half depth, X offset, Z offset.
# Sections run along local Y. Rotating the result -90 degrees points it down -Z.
const INK := "22292c"
const SLATE := "38454a"
const MOSS := "626957"
const OCHRE := "d98636"
const SHELL := "ab4924"
const STITCH := "dbb578"
var materials := {}
var fabric: ImageTexture

# Small repeating ripstop weave with mipmaps for the steep first-person angle.
func weave() -> ImageTexture:
	if fabric:
		return fabric
	var image := Image.create(128,128,false,Image.FORMAT_RGB8)
	var random := RandomNumberGenerator.new()
	random.seed = 735
	for y in 128:
		for x in 128:
			var v := random.randf_range(0.88,1.0)
			if x%16 == 0 or y%16 == 0:
				v *= 0.85
			elif (x+y)%4 == 0:
				v *= 0.92
			image.set_pixel(x,y,Color(v,v,v))
	image.generate_mipmaps()
	fabric = ImageTexture.create_from_image(image)
	return fabric

func material(hex: String):
	if not materials.has(hex):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(hex)
		m.roughness = 0.76
		m.vertex_color_use_as_albedo = true
		if hex in [MOSS, SHELL, SLATE, "485245", "bd552a", "625645", "35413e"]:
			m.albedo_texture = weave()
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			m.roughness = 0.93
		materials[hex] = m
	return materials[hex]

func loft(parent, rows: Array, color: String, power := 0.82, folds := 0.0, layer := 1):
	const N := 24
	var vertices := PackedVector3Array()
	var indices := PackedInt32Array()
	var uv := PackedVector2Array()
	var shades := PackedColorArray()
	for i in rows.size():
		var row = rows[i]
		var x0: float = row[3] if row.size()>3 else 0
		var z0: float = row[4] if row.size()>4 else 0
		for j in N:
			var angle := TAU*j/N
			var x := cos(angle)
			var z := sin(angle)
			var wrinkle := sin(3*angle+i*1.7)*0.6 + cos(5*angle-i*0.27)*0.4
			var f := folds if i>0 and i<rows.size()-1 else 0.0
			var r := 1+f*wrinkle
			vertices.append(Vector3(x0+row[1]*signf(x)*pow(absf(x),power)*r,
				row[0]+f*105*sin(angle*2+i*0.36), z0+row[2]*signf(z)*pow(absf(z),power)*r)*0.001)
			uv.append(Vector2(float(j)/N*4.0, row[0]*0.008))
			var light := 0.98+f*wrinkle
			shades.append(Color(light,light,light))
			if i>0:
				var a := (i-1)*N+j
				var b := (i-1)*N+(j+1)%N
				indices.append_array(PackedInt32Array([a,b,a+N,b,b+N,a+N]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = indices
	arrays[Mesh.ARRAY_COLOR] = shades
	arrays[Mesh.ARRAY_TEX_UV] = uv
	var st := SurfaceTool.new()
	st.create_from(to_arrays_mesh(arrays),0)
	st.generate_normals()
	var node := MeshInstance3D.new()
	node.mesh = st.commit()
	node.layers = layer
	node.material_override = material(color)
	parent.add_child(node)
	return node

func to_arrays_mesh(arrays):
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

func cord(parent, a: Vector3, b: Vector3, radius: float, color: String):
	var axis := (b-a).normalized()
	var x := axis.cross(Vector3.UP if absf(axis.y)<0.95 else Vector3.RIGHT).normalized()
	var node := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.radial_segments = 8
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = a.distance_to(b)
	node.mesh = mesh
	node.material_override = material(color)
	parent.add_child(node)
	node.transform = Transform3D(Basis(x,axis,x.cross(axis)), (a+b)*0.5)
	return node

func boot(parent, side: int):
	var root := Node3D.new()
	parent.add_child(root)
	# A broad toe box, narrower heel, raised tread and sloping instep.
	loft(root,[[0,1,1],[2,56,134],[9,62,143],[26,63,144],[30,59,141],[31,1,1]],INK,0.65)
	loft(root,[[25,62,143],[31,62,143],[38,60,141]],"ac7845",0.66)
	loft(root,[[34,60,141],[52,62,140],[72,60,132],[86,57,112,0,15],
		[99,54,91,0,32],[128,54,72,0,48],[164,58,67,0,55],[169,1,1,0,55]],"854329",0.7)
	loft(root,[[34,56,49,0,-94],[52,58,49,0,-94],[70,55,44,0,-93],
		[79,48,33,0,-87],[82,1,1,0,-87]],"30302b",0.76)
	loft(root,[[138,57,66,0,55],[149,63,70,0,55],[172,64,70,0,55],[181,56,64,0,55],
		[182,1,1,0,55]],INK)
	for j in 5:
		var z := -0.074+j*0.016
		var y := 0.094+j*0.0115
		for s in [-1,1]:
			var a := Vector3(s*0.037,y-0.006,z)
			cord(root,a,Vector3(s*0.049,y-0.02,z),0.005,"493932")
			cord(root,a,Vector3(0,y+0.006,z+0.008),0.0027,STITCH)
			cord(root,Vector3(0,y+0.006,z+0.008),Vector3(-s*0.036,y+0.004,z+0.016),0.0027,STITCH)
	for j in 3:
		cord(root,Vector3(side*0.058,0.048,-0.051+j*0.032),
			Vector3(side*0.053,0.094,-0.018+j*0.026),0.005,"b57648")
	return root

func hand(parent, side: int):
	var root := Node3D.new()
	parent.add_child(root)
	var palm = loft(root,[[-29,30,23],[0,34,24],[27,42,23,-side*3],
		[55,46,19],[79,45,17],[90,39,12],[94,1,1]],INK,0.78)
	palm.rotation.x = -PI/2
	# Local -Z of a section faces down after rotating. Positive Z faces up.
	var pad = loft(root,[[4,1,1,0,20],[12,29,7,0,19],[45,39,7,0,17],
		[65,38,6,0,14],[76,27,4,0,14],[78,1,1,0,14]],"625645",0.74)
	pad.rotation.x = -PI/2
	for s in [-1,1]:
		cord(root,Vector3(side*s*0.023,0.024,-0.012),Vector3(side*s*0.033,0.021,-0.05),0.0014,STITCH)
	for j in 4:
		var length: float = [0.079,0.087,0.08,0.064][j]
		var finger = loft(root,[[0,10,10],[12,11,11],[32,10,10,0,-2],[40,10,9,0,-4],
			[44,9,8,0,-6],[59,9,9,0,-12],[68,8,8,0,-17],[76,7,7,0,-23],[80,1,1,0,-26]],SLATE)
		finger.position = Vector3(side*(j-1.5)*0.021,0,-0.076+0.003*j)
		finger.rotation = Vector3(-PI/2,-side*(j-1.5)*0.067,0)
		finger.scale.y = length/0.08
		cord(root,Vector3(side*(j-1.5)*0.019,0.021,-0.053),
			Vector3(side*(j-1.5)*0.02,0.018,-0.072),0.0035,INK)
	var thumb = loft(root,[[0,14,15],[23,15,14],[45,12,12,side*4,-5],
		[62,11,10,side*9,-11],[74,9,9,side*15,-17],[78,1,1,side*17,-20]],SLATE)
	thumb.position = Vector3(-0.029*side,-0.005,-0.015)
	thumb.rotation = Vector3(-1.72,side*0.76,0)
	var strap = loft(root,[[-24,37,28],[-20,40,30],[1,40,30],[5,37,28]],"171e20",0.72)
	strap.rotation.x = -PI/2
	cord(root,Vector3(-0.017,0.03,0.013),Vector3(0.017,0.03,0.013),0.0025,OCHRE)
	return root
