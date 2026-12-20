extends RefCounted

# All route coordinates are in metres: X across the slope, Y downhill.
const ROCK = preload("res://player/trail/team/roche17/roche.gltf")
const SURFACE = preload("res://player/trail/team/roche17/stone.gdshader")
const SPACING = 0.56
const COUNT = 40
const STABLE = 0
const LOOSE = 1
const WET = 2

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
	return Vector3(p.x, -0.31*p.y, -p.y)

static func center(d: float) -> float:
	return 0.93*sin(d*0.49) - 0.52*sin(d*0.24)

static func heading(d: float) -> float:
	return atan((center(d+0.9)-center(d-0.3))/1.2)

func build_materials():
	for color in ["e2dce1","c4c7d2","d7d5d4","fff0d8","dabda2","b6b6bc","e6e3d1","f6ab62","77a4cf","d0d4a2"]:
		var mat = ShaderMaterial.new()
		mat.shader = SURFACE
		mat.set_shader_parameter("scan",preload("res://player/trail/team/roche17/granite.jpg"))
		mat.set_shader_parameter("relief",preload("res://player/trail/team/roche17/relief.png"))
		mat.set_shader_parameter("lichen",preload("res://player/trail/team/textures/mossy_rock_diff_1k.jpg"))
		mat.set_shader_parameter("tint",Color(color))
		if palette.size()==8:
			mat.set_shader_parameter("moisture",1.0)
		if palette.size()==9:
			mat.set_shader_parameter("moss",0.95)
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
	for side in [-1,1]:
		start.append(place(parent, Vector2(0.31*side,0), Vector2(0.58,0.49), STABLE))
	# One continuous alternating route. The second track staggers and sometimes
	# opens into a gap. Test both the entry stance and the final two landings.
	for row in range(1,COUNT+1):
		var side = 1 if row%2 else -1
		var stair = row>=8 and row<16
		var last = row==COUNT
		var d = row*SPACING
		if not last:
			d += rng.randf_range(-0.065,0.065)
		var w = rng.randf_range(0.18,0.29)
		var first = Vector2(center(d)+side*w,d)
		var size = Vector2(rng.randf_range(0.48,0.78),rng.randf_range(0.46,0.69))
		if stair:
			size = Vector2(rng.randf_range(0.71,0.95),rng.randf_range(0.46,0.56))
		if last:
			size = Vector2(0.51,0.52)
			first.x = center(d)+side*0.29
		var hazard = STABLE
		if row in [5,10,14,19,23,30,34,38]:
			hazard = WET if row in [19,23] else LOOSE
		steps.append(place(parent, first, size, hazard, stair))
		if last:
			steps.append(place(parent, Vector2(center(d)-side*0.29,d), size, STABLE))
		elif row%5!=4 or stair:
			var alt_d = d+rng.randf_range(-0.14,0.14)
			var x = center(d)-side*(size.x*0.5+rng.randf_range(0.015,0.16))
			var alt = Vector2(rng.randf_range(0.36,0.62),rng.randf_range(0.38,0.60))
			var kind = STABLE
			if row>=3 and not hazard and rng.randf()<0.47:
				kind = WET if row>=15 and row<25 else LOOSE
			place(parent,Vector2(x,alt_d),alt,kind,stair)
	# Each shoulder advances independently, without rows matching the centre.
	for side in [-1,1]:
		var d = -0.65
		while d<COUNT*SPACING+0.36:
			var width = rng.randf_range(0.30,0.74)
			var length_m = rng.randf_range(0.32,0.78)
			var x = center(d)+side*rng.randf_range(0.88,1.13)
			var kind = STABLE
			if d>1.6 and rng.randf()<0.34:
				kind = WET if d<14 else LOOSE
			place(parent,Vector2(x,d),Vector2(width,length_m),kind)
			d += length_m*0.56+rng.randf_range(0.2,0.48)

	build_gravel(parent)

func build_gravel(parent):
	var small_scan = preload("res://player/trail/team/roche17/pebble.gltf").instantiate()
	var gravel_mesh = small_scan.find_children("*","MeshInstance3D",true,false)[0].mesh
	small_scan.free()
	# Split the gravel by route section, so hidden sections cost no draw calls.
	var gravel_rng = RandomNumberGenerator.new()
	gravel_rng.seed = 98
	for k in 4:
		var gravel = gravel_mesh.duplicate()
		gravel.surface_set_material(0,palette[[1,3,4,5][k]])
		for section in 10:
			var batch = MultiMesh.new()
			batch.transform_format = MultiMesh.TRANSFORM_3D
			batch.mesh = gravel
			batch.instance_count = 305
			for j in batch.instance_count:
				var d = -1.0+(section+gravel_rng.randf())*2.5
				var pos = slope(Vector2(gravel_rng.randf_range(-1.54,1.54)+center(d),d))
				var w = lerpf(0.017,0.09,pow(gravel_rng.randf(),1.42))
				var rot = Vector3(gravel_rng.randf_range(-0.8,0.8),gravel_rng.randf()*TAU,gravel_rng.randf_range(-1,1))
				var basis = Basis.from_euler(rot)*Basis.from_scale(Vector3(w,w*0.72,w*0.83))
				batch.set_instance_transform(j,Transform3D(basis,pos-Vector3.UP*0.12))
			var node = MultiMeshInstance3D.new()
			node.multimesh = batch
			node.visibility_range_end = 9.0
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(node)

func place(parent, p:Vector2, size:Vector2, kind:int, stair=false) -> int:
	var s = Stone.new()
	s.kind = kind
	s.point = p
	s.yaw = rng.randf_range(-0.22,0.22) if stair else rng.randf_range(-0.88,0.88)
	s.half_size = size*0.5
	s.extent = maxf(size.x,size.y)
	var h = rng.randf_range(0.126,0.162)
	var face = Basis(Vector3.RIGHT,PI*rng.randi_range(0,1))*Basis(Vector3.UP,PI*rng.randi_range(0,1))
	if rng.randf() < 0.35:
		face *= Basis(Vector3.FORWARD, PI/2)
	s.rest = Basis(Vector3.UP,s.yaw)*Basis.from_scale(Vector3(s.half_size.x,h,s.half_size.y))*face
	var obj = MeshInstance3D.new()
	obj.mesh = mesh
	var material_id = rng.randi_range(0,6)
	if kind!=STABLE:
		material_id = 6+kind
	elif rng.randf()<0.15:
		material_id = 9
	obj.material_override = palette[material_id]
	obj.visibility_range_end = 15.0
	parent.add_child(obj)
	s.node = obj
	# Keep the stance point off the shared triangulation vertex at local zero.
	obj.transform = Transform3D(s.rest,slope(p)+Vector3(0.002,0,-0.003))
	var top = top_at(s,p)
	obj.position.y += slope(p).y-top.y+rng.randf_range(-0.024,0.026)
	if kind==LOOSE:
		moving.append(s)
	var shadow = MeshInstance3D.new()
	shadow.mesh = shade
	shadow.position = slope(p)+Vector3.DOWN*0.119
	shadow.rotation.x = -atan(0.31)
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
