extends RefCounted

const FERN := "res://visual/trailside_assets/fern.gltf"

# Each low group belongs to a specific composition, not a uniform grass layer.
# x = lateral offset, y = route distance including before spawn, z = patch radius.
const PATCHES: Array[Vector3] = [
	Vector3(-3.25,-4.5,0.95), Vector3(3.3,-6.4,0.85),
	Vector3(-4.05,-7.1,1.10), Vector3(7.85,16.7,0.90),
	Vector3(-6.8,52.2,1.2), Vector3(-8.4,55.1,1.20),
]

static func compose(verge) -> void:
	var grasses: Array[Transform3D] = []
	var sedges: Array[Transform3D] = []
	var fern_patches: Array = [[], [], [], []]
	var rng := RandomNumberGenerator.new()
	rng.seed = 512_839
	var grass_mat: StandardMaterial3D = verge.material("778462")
	var sedge_mat: StandardMaterial3D = verge.material("647346")
	for mat in [grass_mat, sedge_mat]:
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.vertex_color_use_as_albedo = true
	for i in PATCHES.size():
		var patch := PATCHES[i]
		for j in 11:
			var heading := rng.randf()*TAU
			var offset := Vector2(cos(heading), sin(heading))*rng.randf_range(0.08, patch.z)
			var x := patch.x + offset.x
			var d := patch.y + offset.y
			if absf(x)<2.95:
				continue
			var pos: Vector3 = verge.floor_at(x,d) - Vector3.UP*0.02
			var k := rng.randf_range(0.55,1.22)
			var pose := Basis(Vector3.UP,heading)
			if j<4 and i!=3:
				fern_patches[(j+i)%4].append(Transform3D(pose.scaled(Vector3.ONE * (k*0.86)),pos))
			elif j%3 == 0:
				sedges.append(Transform3D(pose.scaled(Vector3(k,k*1.18,k)),pos))
			else:
				grasses.append(Transform3D(pose.scaled(Vector3.ONE*k),pos))
	verge.batch("BunchedSlopeGrass",grasses,tuft(288,12,0.20,0.026),grass_mat,27.0,false)
	verge.batch("TallRidgeSedge",sedges,tuft(551,8,0.40,0.035),sedge_mat,29.0,false)
	if ResourceLoader.exists(FERN,"PackedScene"):
		var source := ResourceLoader.load(FERN,"PackedScene") as PackedScene
		if source:
			var model := source.instantiate()
			var leaves := model.find_children("*","MeshInstance3D",true,false)
			for k in mini(4,leaves.size()):
				verge.batch("RockPocketFern"+str(k),fern_patches[k],leaves[k].mesh,null,29.0,false)
			model.free()
	# One weathered branch on the back shoulder, outside the actual walkable area.
	var timber: Array[Transform3D] = []
	var foot: Vector3 = verge.floor_at(-4.3,-6.1) + Vector3.UP*0.10
	var bent: Vector3 = verge.floor_at(-4.85,-6.8) + Vector3.UP*0.12
	var tip: Vector3 = verge.floor_at(-5.0,-7.65) + Vector3.UP*0.17
	verge.piece(timber,foot,bent,0.12)
	verge.piece(timber,bent,tip,0.083)
	verge.piece(timber,bent,bent+Vector3(-0.25,0.20,0.15),0.034)
	verge.batch("WeatheredBranches",timber,verge.tube(0.78,7),verge.bark(),25.0,true)
	verge.set_meta("authored_understory_patches",PATCHES.size())

static func tuft(seed_value: int, count: int, height: float, width: float) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var out := SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in count:
		var theta := TAU * float(i)/float(count) + rng.randf_range(-0.22,0.22)
		var radial := Vector3(cos(theta),0.0,sin(theta))
		var right := Vector3(-radial.z,0.0,radial.x)
		var h := height*rng.randf_range(0.48,1.23)
		var mid := Vector3.UP*h*0.62 + radial*h*rng.randf_range(0.14,0.41)
		var tip := Vector3.UP*h + radial*h*rng.randf_range(0.29,0.72)
		var a := -right*width*0.35
		var b := right*width*0.35
		var c := mid-right*width*0.25
		var d := mid+right*width*0.25
		for p: Vector3 in [a,b,c,c,b,d,c,d,tip]:
			out.set_color(Color(0.61,0.68,0.54).lerp(Color(1.0,0.94,0.78),clampf(p.y/h,0.0,1.0)))
			out.set_normal((radial+Vector3.UP*0.7).normalized())
			out.add_vertex(p)
	return out.commit()