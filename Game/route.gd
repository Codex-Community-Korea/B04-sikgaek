extends RefCounted

# All route coordinates are in metres: X across the slope, Y downhill.

const OUTCROP_SCAN = preload("res://roche17/roche.gltf")
const SURFACE = preload("res://roche17/stone.gdshader")
const BED_DEPTH = 0.129
const SPACING = 0.56
# Rendering-only; collision/foot placement retain the same Route triangles.
const TREAD_DRAW_DISTANCE := 68.0
const OUTCROP_DRAW_DISTANCE := 86.0
const COUNT = 210
const FOREST = 70 * SPACING
const STORM = 130 * SPACING
const NARROW_START := 23.45
const NARROW_END := 25.78
const STAIRS := 101.9
const STAIRS_END := 116.50
const FINISH = COUNT * SPACING
const GATE_DISTANCE := FINISH-0.20
const GATE_HALF_WIDTH := 1.65
const PAVING_TOP := -0.013
const PAVING_START := 0.47
const PAVING_ROWS := 6
const PAVING_DEPTH := 0.78
# Forest encounters share the same real map positions and reversible timing.
const CROSSINGS = [88 * SPACING, 53.187, 59.893, 123 * SPACING]
const DEER := 0
const BOAR := 1
const SNAKE := 2
const WILDLIFE_KIND := [DEER,SNAKE,BOAR,DEER]
const BOAR_CENTER_STONE := 108
const SNAKE_EDGE_STONE := 370

static func wildlife_kind(station: int) -> int:
	return WILDLIFE_KIND[station] if station>=0 else -1

static func wildlife_warning(station: int) -> float:
	return 0.69 if wildlife_kind(station)==SNAKE else (1.02 if wildlife_kind(station)==BOAR else deer_warning(station))

static func wildlife_traverse(station: int) -> float:
	return 1.57 if wildlife_kind(station)==SNAKE else (1.43 if wildlife_kind(station)==BOAR else DEER_TRAVERSE)
const DEER_WARNING := 0.90
const DEER_TRAVERSE := 1.19
const DEER_COMMIT_DISTANCE := 1.62
const DEER_WARNING_VARIATION := [0.0,-0.06,0.06,-0.02]

static func deer_warning(station: int) -> float:
	return DEER_WARNING + DEER_WARNING_VARIATION[station]

# Fixed oblique corridor, not target tracking. Cross the center then angle
# uphill toward the approach; standing outside that swept body stays safe.
static func deer_lane(station: int, t: float) -> Vector2:
	var d: float = CROSSINGS[station]
	var side := 1.0 if station%2==0 else -1.0
	return Vector2(center(d)+side*lerpf(-2.40,2.40,t),d+lerpf(1.35,-1.18,t))

static func section(d: float) -> int:
	return 0 if d < FOREST else (1 if d < STORM else 2)
const STABLE = 0
const LOOSE = 1
const WET = 2
const MOSS = 3
const BLOCK = 4
# Distance and bank occupied by an outcrop. The clear side alternates.
const OUTCROPS = [Vector2(6,1),Vector2(23,-1),Vector2(51,1),Vector2(75,-1),Vector2(99,1)]

static func detour(d: float) -> float:
	for rock in OUTCROPS:
		if absf(d-rock.x)<4.3:
			return -rock.y*0.78*(1.0-smoothstep(0.9,4.3,absf(d-rock.x)))
	return 0.0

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
	# Signed lateral slope. Zero leaves the original tread intact.
	var cut_slope := 0.0
	var cut_start := 0.0
	var node: MeshInstance3D
	var shadow: MeshInstance3D
	var active := true
	var trail_profile := 0  # 0: rock, 1: single-file tread, 2: stair
	var boundary: PackedVector2Array
	var triangles = TriangleMesh.new()
	var extent = 0.0

	func edge_fraction(p: Vector2) -> float:
		var fraction = 0.0
		for i in boundary.size():
			var a = boundary[i-1]
			var edge = boundary[i]-a
			fraction = maxf(fraction,edge.cross(p-point)/edge.cross(a))
		return fraction

var stones: Array[Stone] = []
var steps: Array[int] = []
var start: Array[int] = []
var moving: Array[Stone] = []

var outcrop_mesh: Mesh
var outcrop_material = ShaderMaterial.new()
var palette = []
var shade = PlaneMesh.new()
var rng = RandomNumberGenerator.new()
var cut_rng = RandomNumberGenerator.new()

static func slope(p:Vector2) -> Vector3:
	return Vector3(p.x, height(p.y), -p.y)

# The narrow joints between slabs do not interrupt shoe support.
static func pick_gate_paving(origin: Vector3, ray: Vector3) -> Vector3:
	if ray.y>=0.0 or -origin.z<GATE_DISTANCE-15.0:
		return Vector3.INF
	var distance := (height(GATE_DISTANCE)+PAVING_TOP-origin.y)/ray.y
	if distance<0.0 or distance>15.0:
		return Vector3.INF
	var at := origin+ray*distance
	var depth := -at.z-GATE_DISTANCE-PAVING_START
	if depth<0 or depth>PAVING_ROWS*PAVING_DEPTH or absf(at.x-center(GATE_DISTANCE))>GATE_HALF_WIDTH:
		return Vector3.INF
	return at

static func center(d: float) -> float:
	return spine(d)+detour(d)

static func spine(d: float) -> float:
	for i in range(1,BENDS.size()):
		var a = BENDS[i-1]
		var b = BENDS[i]
		if d <= b.x:
			return lerpf(a.y,b.y,smoothstep(a.x,b.x,d))
	return BENDS[-1].y

static func heading(d: float) -> float:
	return atan((center(d+0.9)-center(d-0.3))/1.2)

func build_materials():
	var source = OUTCROP_SCAN.instantiate()
	outcrop_mesh = source.find_children("*","MeshInstance3D",true,false)[0].mesh
	source.free()
	outcrop_material.shader = preload("res://roche17/outcrop.gdshader")
	outcrop_material.set_shader_parameter("granite",preload("res://roche17/granite.jpg"))
	outcrop_material.set_shader_parameter("relief",preload("res://roche17/relief.png"))
	outcrop_material.set_shader_parameter("grain",preload("res://textures/mossy_rock_diff_1k.jpg"))
	for color in ["c5bfb3","b5b2ab","cac7bd","d1c6b6","bfb19e","aaa9a4","c9c4b5","b29a80","b1b3ae","b8b7a3"]:
		var mat = ShaderMaterial.new()
		mat.shader = SURFACE
		mat.set_shader_parameter("scan",preload("res://roche17/granite.jpg"))
		mat.set_shader_parameter("relief",preload("res://roche17/relief.png"))
		mat.set_shader_parameter("lichen",preload("res://textures/mossy_rock_diff_1k.jpg"))
		mat.set_shader_parameter("tint",Color(color))
		if palette.size()==8:
			mat.set_shader_parameter("moisture",1.0)
		if palette.size()==9:
			mat.set_shader_parameter("moss",0.65)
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
	# Shape variations must not change the walking route or its materials.
	cut_rng.seed = 3091
	build_materials()
	var decks = [[],[],[]]
	for side in [-1,1]:
		start.append(seed_stone(Vector2(0.27*side,0),STABLE))
	for row in range(1,COUNT+1):
		var side = 1 if row%2 else -1
		var last = row==COUNT
		var d = row*SPACING
		if not last:
			d += rng.randf_range(-0.045,0.045)
		var offset = side*(0.26 if last else rng.randf_range(0.15,0.235))
		var zone = section(d)
		var kind = STABLE
		if not last and row>8:
			kind = STORM_STEPS[(row-130)%20] if zone==2 else draw_kind(decks[zone],zone)
		steps.append(seed_stone(Vector2(center(d)+offset,d),kind))
		if last:
			steps.append(seed_stone(Vector2(center(d)-offset,d),STABLE))
	for rock in OUTCROPS:
		seed_stone(Vector2(spine(rock.x)+rock.y*0.47,rock.x),BLOCK)
	var banks = FastNoiseLite.new()
	banks.seed = 901
	banks.frequency = 0.21
	for attempt in 2900:
		var d = rng.randf_range(-0.45,FINISH+0.1)
		var side = 1 if rng.randf()<0.5 else -1
		var width = 1.17+0.36*banks.get_noise_2d(d,side*16.0)
		var p = Vector2(spine(d)+side*rng.randf()*width,d)
		var spacing = rng.randf_range(0.38,0.73)
		if clear_site(p,spacing):
			seed_stone(p,draw_kind(decks[section(d)],section(d)))
	for s in stones:
		build_stone(parent,s)
	shape_narrow_route()

static func walking_profile(d: float) -> int:
	if d>=NARROW_START and d<=NARROW_END:
		return 1
	if d>=STAIRS and d<=STAIRS_END:
		return 2
	return 0

static func stair_tread_half_depth(d: float) -> float:
	# Keep the width/rise/stance centers fixed. Larger landings break shorter
	# runs of progressively shallower front/back treads, giving a recovery beat.
	var u := clampf((d-STAIRS)/(STAIRS_END-STAIRS),0.0,1.0)
	var row := roundi(d/SPACING)-ceili(STAIRS/SPACING)
	var phase := posmod(row,6)
	if phase==5:
		return lerpf(0.235,0.206,u)
	const VARIANTS := [0.012,-0.003,0.008,-0.009,0.002]
	return clampf(lerpf(0.226,0.154,u)+VARIANTS[phase],0.149,0.238)

func shape_narrow_route() -> void:
	# Alter only these two passages after the authored course is generated. That
	# keeps all other stone geometry, IDs, weather and reachable bays intact.
	var path_ids := {}
	for id in steps:
		path_ids[id]=true
	for id in stones.size():
		var s: Stone = stones[id]
		var profile := walking_profile(s.point.y)
		if profile==0 or s.kind==BLOCK:
			continue
		moving.erase(s)
		if not path_ids.has(id):
			# Leave the rock ID stable, but remove both geometry and contact.
			s.active=false
			s.node.hide()
			s.shadow.hide()
			continue
		s.trail_profile=profile
		s.kind=STABLE
		s.point.x=lerpf(s.point.x,center(s.point.y),0.75 if profile==2 else 0.52)
		var width := 0.325 if profile==2 else 0.276
		var run := stair_tread_half_depth(s.point.y) if profile==2 else 0.238
		var chamfer := 0.046 if profile==2 else 0.074
		var xx := cos(s.point.y*8.26)*0.012
		# One distinct slab per downhill row, with flat tops and visible risers.
		# Build the actual triangles used by both renderer and boot probes.
		s.boundary=PackedVector2Array([
			Vector2(-width+chamfer,-run), Vector2(width-chamfer,-run+xx),
			Vector2(width,-run+chamfer), Vector2(width,run-chamfer+xx),
			Vector2(width-chamfer,run), Vector2(-width+chamfer,run+xx),
			Vector2(-width,run-chamfer), Vector2(-width,-run+chamfer+xx)])
		for k in s.boundary.size():
			s.boundary[k]=s.boundary[k].rotated(-heading(s.point.y)*0.70)
		s.extent=0.0
		s.cut_slope=0.0
		s.cut_start=0.0
		var lift := 0.012+sin(s.point.y*2.04)*0.007
		s.node.position=slope(s.point)+Vector3.UP*lift
		s.node.mesh=build_tread(s,lift)
		s.node.material_override=palette[posmod(id,4)]
		s.triangles.create_from_faces(s.node.mesh.get_faces())
		s.shadow.position=slope(s.point)+Vector3.DOWN*0.119
		s.shadow.scale=Vector3(width*3.1,1.0,run*4.0)

func seed_stone(p: Vector2, kind: int) -> int:
	var s = Stone.new()
	s.point = p
	s.kind = kind
	stones.append(s)
	return stones.size()-1

func clear_site(p: Vector2, spacing: float) -> bool:
	for s in stones:
		if absf(s.point.y-p.y)>1.6:
			continue
		var limit = 1.53 if s.kind==BLOCK else spacing
		if s.point.distance_squared_to(p)<limit*limit:
			return false
	return true

const STORM_STEPS = [
	STABLE,WET,WET,MOSS,STABLE,WET,WET,WET,STABLE,LOOSE,
	STABLE,WET,WET,STABLE,MOSS,WET,WET,WET,STABLE,LOOSE
]
# Counts per 20 stones in STABLE, LOOSE, WET, MOSS order.
const MIX = [[15,2,0,3],[12,2,0,6],[6,2,10,2]]

func draw_kind(deck: Array, zone: int) -> int:
	if deck.is_empty():
		for kind in MIX[zone].size():
			for n in MIX[zone][kind]:
				deck.append(kind)
	return deck.pop_at(rng.randi_range(0,deck.size()-1))

# Clip each footprint to its side of every shared bisector. A weighted
# outcrop claims extra space. Bevels and motion never extend past this cell.
func footprint(s: Stone) -> PackedVector2Array:
	var block = s.kind==BLOCK
	var reach = 1.23 if block else rng.randf_range(0.43,0.74)
	var cell = PackedVector2Array()
	var angle = rng.randf_range(0,TAU)
	for i in 10:
		cell.append(Vector2.from_angle(angle+i*TAU/10)*reach)
	for neighbor in stones:
		var delta = neighbor.point-s.point
		if neighbor==s or delta.length_squared()>6.25:
			continue
		var weight = 0.52 if block else (-0.52 if neighbor.kind==BLOCK else 0.0)
		var limit = (delta.length_squared()+weight)*0.5-delta.length()*0.016
		if limit>=reach*delta.length():
			continue
		var clipped = PackedVector2Array()
		var prev = cell[-1]
		var a = prev.dot(delta)-limit
		for curr in cell:
			var b = curr.dot(delta)-limit
			if (a>0)!=(b>0):
				clipped.append(prev.lerp(curr,a/(a-b)))
			if b<=0:
				clipped.append(curr)
			prev = curr
			a = b
		cell = clipped
	# Chip the sharp corners without pushing any point outside the cell.
	var rim = PackedVector2Array()
	for i in cell.size():
		for j in [i-1,(i+1)%cell.size()]:
			var v = cell[i].lerp(cell[j],rng.randf_range(0.08,0.28))
			if rim.is_empty() or rim[-1].distance_to(v)>0.008:
				rim.append(v)
	return rim

func choose_cut(s: Stone):
	if s.kind != STABLE or s.point.y < 2.5 or s.point.y > FINISH-1.5 or cut_rng.randf() >= 0.72:
		return
	var side := 1.0 if cut_rng.randf() < 0.5 else -1.0
	var width := 0.0
	for v in s.boundary:
		width = maxf(width,side*v.x)
	if width < 0.19:
		return
	s.cut_start = maxf(0.085,width*cut_rng.randf_range(0.35,0.53))
	var run := width-s.cut_start
	s.cut_slope = side*minf(cut_rng.randf_range(0.48,0.69),0.115/run)

# Split triangles at the shoulder before lowering one side. This keeps the
# center flat, gives the break a sharp normal and preserves texture continuity.
func cut_corner(s: Stone, arrays: Array) -> Array:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var side := signf(s.cut_slope)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0,indices.size(),3):
		for outside in [false,true]:
			var polygon = []
			var prev = indices[i+2]
			for k in 3:
				var curr = indices[i+k]
				var a = vertices[prev].x*side-s.cut_start
				var b = vertices[curr].x*side-s.cut_start
				if (a>0)!=(b>0):
					var t = a/(a-b)
					polygon.append([vertices[prev].lerp(vertices[curr],t),
						normals[prev].lerp(normals[curr],t),uv[prev].lerp(uv[curr],t)])
				if (b>0)==outside:
					polygon.append([vertices[curr],normals[curr],uv[curr]])
				prev = curr
			for j in range(2,polygon.size()):
				for index in [0,j-1,j]:
					var point: Vector3 = polygon[index][0]
					var normal: Vector3 = polygon[index][1]
					if outside:
						point.y -= maxf(0,point.x*side-s.cut_start)*absf(s.cut_slope)
						normal.x += s.cut_slope*normal.y
					surface.set_normal(normal.normalized())
					surface.set_uv(polygon[index][2])
					surface.add_vertex(point)
	surface.index()
	return surface.commit_to_arrays()

func build_stone(parent: Node3D,s: Stone):
	var block = s.kind==BLOCK
	var lift = rng.randf_range(0.85,1.22) if block else rng.randf_range(-0.024,0.028)
	s.boundary = footprint(s)
	var obj = MeshInstance3D.new()
	var shadow_width: float
	if block:
		# Preserve the tread random stream when replacing the old procedural rock.
		for i in s.boundary.size()*2:
			rng.randf()
		rng.randi_range(0,2)
		rng.randi_range(0,1)
		var angle = rng.randf_range(0,TAU)
		obj.mesh = outcrop_mesh
		obj.material_override = outcrop_material
		obj.basis = outcrop_basis(s,angle,lift)
		obj.position = slope(s.point)+Vector3.UP*0.09
		shadow_width = s.extent*2.3
	else:
		obj.mesh = build_tread(s,lift)
		obj.material_override = palette[rng.randi_range(0,6) if s.kind==STABLE else 6+s.kind]
		obj.position = slope(s.point)+Vector3.UP*lift
		shadow_width = (s.extent-0.35-absf(lift))*2.35
	s.triangles.create_from_faces(obj.mesh.get_faces())
	obj.visibility_range_end = OUTCROP_DRAW_DISTANCE if block else TREAD_DRAW_DISTANCE
	parent.add_child(obj)
	s.node = obj
	if s.kind==LOOSE:
		moving.append(s)
	var shadow = MeshInstance3D.new()
	shadow.visibility_range_end = 15.0
	shadow.mesh = shade
	shadow.position = slope(s.point)+Vector3.DOWN*0.119
	shadow.rotation.x = pitch(s.point.y)
	shadow.scale = Vector3.ONE*shadow_width
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(shadow)
	s.shadow=shadow

# Rotate the scan onto a different face for each outcrop. Fit its complete
# silhouette inside the reserved cell so the neighboring steps remain clear.
func outcrop_basis(s: Stone, angle: float, lift: float) -> Basis:
	var spin = Basis(Vector3.UP,angle)*Basis(Vector3.RIGHT,s.point.y*0.73)
	var orientation = Basis.from_scale(Vector3(1.07,1.0,0.96))*spin
	var fraction := 0.0
	var peak := 0.0
	for vertex in outcrop_mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		var v: Vector3 = orientation*vertex
		fraction = maxf(fraction,s.edge_fraction(s.point+Vector2(v.x,-v.z)))
		peak = maxf(peak,v.y)
	var width = 0.99/fraction
	var basis = Basis.from_scale(Vector3(width,(lift-0.09)/peak,width))*orientation
	s.extent = 0.0
	for vertex in outcrop_mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		s.extent = maxf(s.extent,(basis*vertex).length())
	return basis

func build_tread(s: Stone, lift: float) -> ArrayMesh:
	var d = s.point.y
	var stair = (d>31 and d<FOREST) or (d>101 and d<108)
	var vertices = PackedVector3Array([Vector3(0.005,0,0.003)])
	var indices = PackedInt32Array()
	var n = s.boundary.size()
	var grade = 0.0 if s.trail_profile==2 else tan(pitch(d))*(0.24 if stair else 0.78)
	for i in n:
		var v = s.boundary[i]
		var y = grade*v.y
		var chip = rng.randf_range(0.010,0.020) if s.trail_profile==2 else rng.randf_range(0.014,0.054)
		var inset = rng.randf_range(0.89,0.94) if s.trail_profile==2 else rng.randf_range(0.76,0.93)
		var lip = Vector3(v.x,y,-v.y)*inset
		lip.y -= chip*0.55
		vertices.append(lip)
		vertices.append(Vector3(v.x,y-chip-0.045,-v.y))
		vertices.append(Vector3(v.x*0.96,height(d+v.y)-height(d)-lift-0.24,-v.y*0.96))
		var a = 1+i*3
		var b = 1+((i+1)%n)*3
		indices.append_array(PackedInt32Array([0,b,a,a,b,b+1,a,b+1,a+1,a+1,b+1,b+2,a+1,b+2,a+2]))
		s.extent = maxf(s.extent,v.length())
	var uv = PackedVector2Array()
	var tile = Vector2(rng.randi_range(0,2),rng.randi_range(0,1))+Vector2(0.5,0.5)
	var angle = rng.randf_range(0,TAU)
	for v in vertices:
		var planar = Vector2(v.x,v.z).rotated(angle)
		uv.append((tile+planar*0.43/s.extent)/Vector2(3,2))
	s.extent += 0.35+absf(lift)
	var surface = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in vertices.size():
		surface.set_uv(uv[i])
		surface.add_vertex(vertices[i])
	for i in indices:
		surface.add_index(i)
	surface.generate_normals()
	# Keep a broad, flatter tread above the broken side faces.
	var arrays = surface.commit_to_arrays()
	var normals = arrays[Mesh.ARRAY_NORMAL]
	for i in range(1,vertices.size(),3):
		normals[i] = normals[i].lerp(normals[0],0.68).normalized()
	arrays[Mesh.ARRAY_NORMAL] = normals
	if s.trail_profile==0:
		choose_cut(s)
	if s.cut_slope != 0:
		arrays = cut_corner(s,arrays)
	var shape = ArrayMesh.new()
	shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return shape

func update_motion(time:float):
	for s in moving:
		var tilt = sin(time*4-s.point.y)*0.075
		s.node.basis = Basis(Vector3(1,tilt,0),Vector3.UP,Vector3.BACK)

func top_at(s: Stone,p:Vector2) -> Vector3:
	if not s.active:
		return Vector3.INF
	var t = s.node.transform
	var inv = t.affine_inverse()
	var above = Vector3(p.x,t.origin.y+s.extent+0.1,-p.y)
	var hit = s.triangles.intersect_ray(inv*above, (inv.basis*Vector3.DOWN).normalized())
	return Vector3.INF if hit.is_empty() else t*hit.position

func pick(origin:Vector3, ray:Vector3) -> Dictionary:
	var nearest = 15.0
	var result = {}
	for i in stones.size():
		var s = stones[i]
		if not s.active:
			continue
		var t = s.node.transform
		var along = (t.origin-origin).dot(ray)
		if along<0 or along>nearest+s.extent:
			continue
		if t.origin.distance_squared_to(origin+ray*along)>s.extent*s.extent:
			continue
		var inv = t.affine_inverse()
		var hit = s.triangles.intersect_ray(inv*origin,(inv.basis*ray).normalized())
		if hit.is_empty():
			continue
		var at = t*hit.position
		var distance = origin.distance_to(at)
		if distance < nearest:
			nearest = distance
			var normal = (inv.basis.transposed()*hit.normal).normalized()
			result = {"index":i, "point":at, "normal":normal}
	return result
