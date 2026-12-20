extends RefCounted

# All route coordinates are in metres: X across the slope, Y downhill.
const ROCK = preload("res://roche17/roche.gltf")
const SURFACE = preload("res://roche17/stone.gdshader")
const SPACING = 0.56
const COUNT = 210
const FOREST = 70 * SPACING
const STORM = 130 * SPACING
const FINISH = COUNT * SPACING
const CROSSINGS = [84 * SPACING, 104 * SPACING, 123 * SPACING]

static func section(d: float) -> int:
	return 0 if d < FOREST else (1 if d < STORM else 2)
const STABLE = 0
const LOOSE = 1
const WET = 2
const MOSS = 3
const LEAVES = 4

# Forward distance and lateral offset. Unequal turns separated by straight runs.
const BENDS = [
	Vector2(0,0), Vector2(8,0), Vector2(21,4.5), Vector2(25,4.5),
	Vector2(32,2.2), Vector2(41,1.5), Vector2(48,-1.6), Vector2(54,-1.6),
	Vector2(63,2.4), Vector2(68,1.1), Vector2(76,1.1), Vector2(94,-5.1),
	Vector2(100,-5.1), Vector2(111,-1.4), Vector2(FINISH,-1.4)
]

# Grade transitions are rounded over two metres to keep the camera steady.
const GRADES = [
	Vector2(0,0.16), Vector2(14,0.26), Vector2(31,0.51), Vector2(FOREST,0.14),
	Vector2(53,0.23), Vector2(65,0.12), Vector2(STORM,0.27),
	Vector2(91,0.36), Vector2(108,0.21), Vector2(116,0)
]

static func height(d: float) -> float:
	var y = -GRADES[0].y*d
	for i in range(1,GRADES.size()):
		var x = d-GRADES[i].x
		if x <= -1:
			break
		var ramp = x if x >= 1 else (x+1)*(x+1)*0.25
		y -= (GRADES[i].y-GRADES[i-1].y)*ramp
	return y

static func pitch(d: float) -> float:
	return atan((height(d+0.25)-height(d-0.25))*2)

class Stone:
	var point: Vector2
	var kind: int
	var node: MeshInstance3D
	var rest: Basis
	var half_size: Vector2
	var yaw: float
	var extent: float

	func edge_fraction(p: Vector2) -> float:
		return ((p-point).rotated(-yaw)/half_size).length()

var stones: Array[Stone] = []
var steps: Array[int] = []
var start: Array[int] = []
var moving: Array[Stone] = []
var mesh: Mesh
var triangles = TriangleMesh.new()
var palette = []
var shade = PlaneMesh.new()
var rng = RandomNumberGenerator.new()

static func slope(p:Vector2) -> Vector3:
	return Vector3(p.x, height(p.y), -p.y)

static func center(d: float) -> float:
	for i in range(1,BENDS.size()):
		var a = BENDS[i-1]
		var b = BENDS[i]
		if d <= b.x:
			return lerpf(a.y,b.y,smoothstep(a.x,b.x,d))
	return BENDS[-1].y

static func heading(d: float) -> float:
	return atan((center(d+0.9)-center(d-0.3))/1.2)

func build_materials():
	for color in ["e2dce1","c4c7d2","d7d5d4","fff0d8","dabda2","b6b6bc","e6e3d1","f6ab62","77a4cf","d0d4a2","e0c89f"]:
		var mat = ShaderMaterial.new()
		mat.shader = SURFACE
		mat.set_shader_parameter("scan",preload("res://roche17/granite.jpg"))
		mat.set_shader_parameter("relief",preload("res://roche17/relief.png"))
		mat.set_shader_parameter("lichen",preload("res://textures/mossy_rock_diff_1k.jpg"))
		mat.set_shader_parameter("tint",Color(color))
		if palette.size()==8:
			mat.set_shader_parameter("moisture",1.0)
		if palette.size()==9:
			mat.set_shader_parameter("moss",0.95)
		if palette.size()==10:
			mat.set_shader_parameter("leaves",true)
		palette.append(mat)
	var radial = GradientTexture2D.new()
	radial.fill = GradientTexture2D.FILL_RADIAL
	radial.fill_from = Vector2(0.5,0.5)
	radial.fill_to = Vector2(1,0.5)
	radial.gradient = Gradient.new()
	radial.gradient.colors = PackedColorArray([Color(0.02,0.013,0.01,0.98),Color(0,0,0,0)])
	var darkness = StandardMaterial3D.new()
	darkness.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	darkness.albedo_texture = radial
	darkness.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shade.size = Vector2.ONE
	shade.material = darkness

func build(parent:Node3D):
	rng.seed = 15439
	var source = ROCK.instantiate()
	mesh = source.find_children("*","MeshInstance3D",true,false)[0].mesh
	source.free()
	# All visual instances and casts share a single acceleration structure.
	triangles.create_from_faces(mesh.get_faces())
	build_materials()
	# Separate shuffled decks keep each section close to its design ratios.
	var decks = [[],[],[]]
	for side in [-1,1]:
		start.append(place(parent,Vector2(0.31*side,0),Vector2(0.76,0.72),STABLE))
	# Only the alternating footholds follow the walking cadence.
	for row in range(1,COUNT+1):
		var side = 1 if row%2 else -1
		var last = row==COUNT
		var z = row*SPACING
		if not last:
			z += rng.randf_range(-0.09,0.09)
		var offset = side*(0.3 if last else rng.randf_range(0.14,0.32))
		var p = Vector2(center(z)+offset,z)
		var size = Vector2(rng.randf_range(0.65,1.06),rng.randf_range(0.61,0.91))
		var zone = section(z)
		var kind = STABLE
		if not last and row>8:
			kind = STORM_STEPS[(row-130)%20] if zone==2 else draw_kind(decks[zone],zone)
		steps.append(place(parent,p,size,kind,row>=55 and row<70))
		if last:
			steps.append(place(parent,Vector2(center(z)-offset,z),Vector2(0.68,0.74),STABLE))
	fill_gaps(parent,decks)
	build_gravel(parent)

# Pack large rocks first, then fit smaller stones in the remaining pockets.
# Metre-wide bins limit spacing checks to nearby stones.
func fill_gaps(parent: Node3D, decks: Array):
	var bins = {}
	for s in stones:
		var key = floori(s.point.y)
		if not bins.has(key):
			bins[key] = []
		bins[key].append(s)
	var banks = FastNoiseLite.new()
	banks.seed = 901
	banks.frequency = 0.19
	for pass_id in 3:
		for attempt in [1700,3400,4800][pass_id]:
			var d = rng.randf_range(-0.55,FINISH+0.12)
			var side = 1 if rng.randf()<0.5 else -1
			var width = 1.37+0.35*banks.get_noise_2d(d,side*16.0)
			var p = Vector2(center(d)+side*rng.randf()*width,d)
			var radius = rng.randf_range([0.39,0.26,0.15][pass_id],[0.61,0.43,0.29][pass_id])
			if not fits(p,radius,bins):
				continue
			var size = Vector2(radius*2.52,radius*rng.randf_range(1.92,2.52))
			var idx = place(parent,p,size,draw_kind(decks[section(d)],section(d)))
			var key = floori(d)
			if not bins.has(key):
				bins[key] = []
			bins[key].append(stones[idx])

func fits(p: Vector2, radius: float, bins: Dictionary) -> bool:
	var key = floori(p.y)
	for k in range(key-1,key+2):
		if not bins.has(k):
			continue
		for other in bins[k]:
			var limit = 0.585*(radius+other.half_size.x)
			if p.distance_squared_to(other.point)<limit*limit:
				return false
	return true

const STORM_STEPS = [
	STABLE,WET,WET,MOSS,STABLE,WET,WET,WET,STABLE,LOOSE,
	STABLE,WET,WET,LEAVES,MOSS,WET,WET,WET,STABLE,LOOSE
]
# Counts per 20 stones in STABLE, LOOSE, WET, MOSS, LEAVES order.
const MIX = [[14,2,0,3,1],[7,2,0,6,5],[5,2,10,2,1]]

func draw_kind(deck: Array, zone: int) -> int:
	if deck.is_empty():
		for kind in MIX[zone].size():
			for n in MIX[zone][kind]:
				deck.append(kind)
	return deck.pop_at(rng.randi_range(0,deck.size()-1))

func build_gravel(parent):
	var small_scan = preload("res://roche17/pebble.gltf").instantiate()
	var gravel_mesh = small_scan.find_children("*","MeshInstance3D",true,false)[0].mesh
	small_scan.free()
	# Split the gravel by route section, so hidden sections cost no draw calls.
	var gravel_rng = RandomNumberGenerator.new()
	gravel_rng.seed = 98
	for k in 4:
		var gravel = gravel_mesh.duplicate()
		gravel.surface_set_material(0,palette[[1,3,4,5][k]])
		for chunk in ceili((FINISH + 2.0)/2.5):
			var batch = MultiMesh.new()
			batch.transform_format = MultiMesh.TRANSFORM_3D
			batch.mesh = gravel
			batch.instance_count = 305
			for j in batch.instance_count:
				var d = -1.0+(chunk+gravel_rng.randf())*2.5
				var pos = slope(Vector2(gravel_rng.randf_range(-1.54,1.54)+center(d),d))
				var w = lerpf(0.055,0.14,pow(gravel_rng.randf(),1.42))
				var rot = Vector3(gravel_rng.randf_range(-0.8,0.8),gravel_rng.randf()*TAU,gravel_rng.randf_range(-1,1))
				var basis = Basis.from_euler(rot)*Basis.from_scale(Vector3(w,w*0.45,w*0.83))
				batch.set_instance_transform(j,Transform3D(basis,pos-Vector3.UP*0.105))
			var node = MultiMeshInstance3D.new()
			node.multimesh = batch
			node.visibility_range_end = 9.0
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(node)

func place(parent, p:Vector2, size:Vector2, kind:int, stair=false) -> int:
	var s = Stone.new()
	s.kind = kind
	s.point = p
	s.yaw = rng.randf_range(-0.22,0.22) if stair else rng.randf_range(-PI,PI)
	s.half_size = size*0.5
	s.extent = maxf(size.x,size.y)
	var h = rng.randf_range(0.126,0.162)
	var face = Basis(Vector3.RIGHT,PI*rng.randi_range(0,1))*Basis(Vector3.UP,PI*rng.randi_range(0,1))
	if rng.randf() < 0.35:
		face *= Basis(Vector3.FORWARD, PI/2)
	s.rest = Basis(Vector3.RIGHT,pitch(p.y)*0.65)*Basis(Vector3.UP,s.yaw)*Basis.from_scale(Vector3(s.half_size.x,h,s.half_size.y))*face
	var obj = MeshInstance3D.new()
	obj.mesh = mesh
	var material_id = rng.randi_range(0,6)
	if kind!=STABLE:
		material_id = 6+kind

	obj.material_override = palette[material_id]
	obj.visibility_range_end = 15.0
	parent.add_child(obj)
	s.node = obj
	# Keep the stance point off the shared triangulation vertex at local zero.
	obj.transform = Transform3D(s.rest,slope(p)+Vector3(0.002,0,-0.003))
	var top = top_at(s,p)
	obj.position.y += slope(p).y-top.y+rng.randf_range(-0.045,0.042)
	if kind==LOOSE:
		moving.append(s)
	var shadow = MeshInstance3D.new()
	shadow.visibility_range_end = 15.0
	shadow.mesh = shade
	shadow.position = slope(p)+Vector3.DOWN*0.119
	shadow.rotation.x = pitch(p.y)
	shadow.scale = Vector3.ONE*size.length()*1.5
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(shadow)
	stones.append(s)
	return stones.size()-1

func update_motion(time:float):
	for s in moving:
		s.node.basis = Basis(Vector3.BACK, sin(time*4-s.point.y)*0.095)*s.rest

func top_at(s: Stone,p:Vector2) -> Vector3:
	var t = s.node.transform
	var inv = t.affine_inverse()
	var above = Vector3(p.x,t.origin.y+1,-p.y)
	var hit = triangles.intersect_ray(inv*above, (inv.basis*Vector3.DOWN).normalized())
	return Vector3.INF if hit.is_empty() else t*hit.position

func pick(origin:Vector3, ray:Vector3) -> Dictionary:
	var nearest = 15.0
	var result = {}
	for i in stones.size():
		var s = stones[i]
		var t = s.node.transform
		var along = (t.origin-origin).dot(ray)
		if along<0 or along>nearest+s.extent:
			continue
		if t.origin.distance_squared_to(origin+ray*along)>s.extent*s.extent:
			continue
		var inv = t.affine_inverse()
		var hit = triangles.intersect_ray(inv*origin,(inv.basis*ray).normalized())
		if hit.is_empty():
			continue
		var at = t*hit.position
		var distance = origin.distance_to(at)
		if distance < nearest:
			nearest = distance
			var normal = (inv.basis.transposed()*hit.normal).normalized()
			result = {"index":i, "point":at, "normal":normal}
	return result
