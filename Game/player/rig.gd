extends Node3D

var marker := MeshInstance3D.new()
# The active trail stores committed headings per foot. Other rigs follow torso.
var sole_yaws: Array[float] = []
var afterglow: Tween
var marker_peril := 0.0
var desired_peril := 0.0
var marker_piece := -2
var marker_foot := -1
var wrapped_at := Vector3.INF
var wrapped_basis := Basis.IDENTITY
var wrapped_piece := -2
var wrapped_stone := Transform3D.IDENTITY
var flat_marker := PlaneMesh.new()
const MARKER_GRID := Vector2i(12,14)
const MARKER_SIZE := Vector2(0.42,0.49)
var legs := []
var body := Node3D.new()

func part(parent: Node3D, mesh: Mesh, color: String, at := Vector3.ZERO, layer := 1):
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.layers = layer
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color)
	mat.roughness = 0.83
	node.material_override = mat
	parent.add_child(node)
	node.position = at
	return node

func block(parent, size, color, at, layer := 1):
	var mesh := BoxMesh.new()
	mesh.size = size
	return part(parent, mesh, color, at, layer)

const LINK := 0.433
const ANKLE := Vector3(0,0.123,0.045)
var arm_swing := Vector2.ZERO
var counter := 0.0
var balance := 0.0
var pelvic_yaw := 0.0
var belt: MeshInstance3D
var soles := [Vector3.UP,Vector3.UP]
var arms := []
var twist := 0.0
var lean := 0.0
var flex := 0.0
var strain := 0.0
var fall := 0.0
var sway := 0.0
var balance_direction := 0.0
var brace_pulse := 0.0
var rear_counter_lean := 0.0
var hiker_turn := 0.0
var brush_lift := 0.0
var brush_answer := 0.0
var brush_side := 0.0
var storm_brace := 0.0
var balance_arms := 0.0
var balance_wrists := 0.0
var balance_side := 0.0
var victory := 0.0

# Rounded volumes and tapered sleeves keep joint silhouettes continuous.
func oval(parent, size: Vector3, color, at, layer := 1):
	var mesh := SphereMesh.new()
	mesh.radial_segments = 20
	mesh.rings = 12
	var node = part(parent, mesh, color, at, layer)
	node.scale = size
	return node

var gear = preload("res://player/gear.gd").new()

func _ready():
	add_child(body)
	belt = gear.loft(body,[[-97,1,1],[-80,167,118],[42,183,126],[123,158,114]],gear.SLATE,0.85,0.02,2)
	gear.loft(body,[[18,164,120],[31,188,139],[55,188,141],[72,182,133],[94,189,142],
		[122,178,127],[173,174,133],[239,184,142],[324,206,150],[410,221,134],
		[461,212,118],[489,162,100],[510,96,95],[520,1,1]],gear.SHELL,0.85,0.05,2)
	gear.loft(body,[[451,93,85],[480,151,149,0,43],[517,128,115,0,32],
		[545,95,95],[549,1,1]],"723723",0.84,0.03,2)
	gear.loft(body,[[520,48,45,0,-75],[535,61,69,0,-79],[580,83,95,0,-64],
		[654,92,105,0,-63],[711,81,95,0,-57],[735,1,1,0,-56]],"a46947",0.9,0,2)
	gear.loft(body,[[638,93,107,0,-63],[664,100,115,0,-62],[708,98,110,0,-58],
		[749,75,93,0,-54],[771,35,44,0,-54],[773,1,1,0,-54]],gear.INK,0.91,0,2)
	gear.loft(body,[[509,96,95,0,-44],[540,94,102,0,-57],[559,87,98,0,-64],
		[584,89,105,0,-68],[599,85,102,0,-65]],"343e3b",0.82,0.038,2)
	oval(body,Vector3(0.037,0.058,0.038),"a46947",Vector3(0,0.609,-0.155),2)
	oval(body,Vector3(0.169,0.053,0.092),"1a282f",Vector3(0,0.632,-0.136),2)
	oval(body,Vector3(0.196,0.022,0.167),"242f30",Vector3(0,0.657,-0.163),2)
	gear.loft(body,[[60,1,1,0,176],[70,142,91,0,195],[117,176,118,0,191],
		[435,165,119,0,197],[506,146,90,0,193],[514,1,1,0,193]],"35413e",0.55,0.03,2)
	gear.loft(body,[[114,110,38,0,301],[148,135,51,0,301],[313,135,54,0,301],
		[342,109,28,0,296],[345,1,1,0,296]],"536052",0.55,0.01,2)
	for side in [-1,1]:
		oval(body,Vector3(0.026,0.054,0.035),"995b3b",Vector3(side*0.089,0.61,-0.049),2)
		gear.cord(body,Vector3(side*0.093,0.634,-0.037),Vector3(side*0.071,0.632,-0.155),0.008,gear.INK).layers = 2
		oval(body,Vector3(0.153,0.158,0.166),gear.SHELL,Vector3(side*0.188,0.421,0),2)
		var strap_top := Vector3(side*0.158,0.48,0.15)
		var strap_front := Vector3(side*0.155,0.421,-0.1)
		var strap_end := Vector3(side*0.151,0.147,-0.095)
		gear.cord(body,strap_top,strap_front,0.028,gear.INK).layers = 2
		gear.cord(body,strap_front,strap_end,0.026,gear.INK).layers = 2
		gear.cord(body,strap_end,Vector3(side*0.158,0.121,0.18),0.021,gear.INK).layers = 2
		gear.cord(body,Vector3(side*0.078,0.195,0.358),Vector3(side*0.078,0.285,0.358),0.012,gear.OCHRE).layers = 2
		var thigh = gear.loft(self,[[-500,93,101],[-375,96,105],[-190,94,98],[-85,85,90],
			[104,80,85],[151,85,91],[223,81,84],[319,77,82],[411,78,86],[475,73,74],[500,59,65]],gear.MOSS,0.94,0.053)
		var shin = gear.loft(self,[[-500,62,65],[-435,74,73],[-377,70,71],[-307,76,84],
			[-170,75,80],[-35,67,76],[153,61,64],[234,65,71],[285,59,61],[383,66,69],
			[410,57,60],[496,53,56]],"485245",0.93,0.06)
		gear.loft(thigh,[[270,77,84],[285,81,86],[305,80,85],[318,77,84]],"3a4237")
		gear.loft(shin,[[272,60,66],[297,65,73],[368,66,71],[435,62,66],[498,57,60]],gear.SLATE,0.88,0.035)
		gear.loft(shin,[[300,65,73],[314,67,74],[325,66,74]],gear.INK)
		var knee = oval(self,Vector3(0.154,0.175,0.166),"40483f",Vector3.ZERO)
		legs.append([thigh,shin,gear.boot(self,side),knee])
		var upper = gear.loft(self,[[-535,1,1],[-480,73,75],[-308,84,87],[-210,79,82],
			[45,72,77],[176,62,63],[248,71,73],[363,63,69],[500,58,60]],gear.SHELL,0.9,0.07)
		var sleeve = gear.loft(self,[[-500,54,56],[-420,62,62],[-312,68,67],[-251,63,61],
			[-115,66,66],[119,54,58],[222,53,56],[254,56,59],[363,47,50],[409,48,52],[452,38,39],[500,35,36]],
			"bd552a",0.91,0.08)
		gear.loft(sleeve,[[380,49,51],[400,51,53],[480,46,47],[501,37,38]],gear.INK)
		gear.loft(sleeve,[[379,50,52],[394,50,53]],gear.OCHRE)
		arms.append([upper,sleeve,gear.hand(self,side),
			oval(self,Vector3.ONE*0.13,"97401f",Vector3.ZERO),
			oval(self,Vector3.ONE*0.082,"222828",Vector3.ZERO)])
	# Camera culling also removes shadow casters. Use the same mesh/transform
	# on the visible layer for shadows only, including in observer views.
	for piece in body.get_children():
		if piece is MeshInstance3D and piece.layers == 2:
			var shadow := MeshInstance3D.new()
			shadow.mesh = piece.mesh
			shadow.layers = 1
			shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			piece.add_child(shadow)
	add_child(marker)
	marker.mesh = flat_marker
	flat_marker.center_offset = Vector3.UP * 0.009
	flat_marker.size = MARKER_SIZE
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Keep the projected aiming feedback out of the secondary view.
	marker.layers = 1 << 2
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://player/sole.gdshader")
	marker.material_override = mat
	marker.hide()

func reset_pose():
	victory = 0.0
	pelvic_yaw = 0.0
	counter = 0.0
	balance = 0.0
	soles = [Vector3.UP,Vector3.UP]
	arm_swing = Vector2.ZERO
	twist = 0.0
	flex = 0.0
	strain = 0.0
	lean = 0.0
	rear_counter_lean = 0.0
	balance_direction = 0.0
	brace_pulse = 0.0
	hiker_turn = 0.0
	brush_lift = 0.0
	brush_answer = 0.0
	brush_side = 0.0
	storm_brace = 0.0
	balance_arms = 0.0
	balance_wrists = 0.0
	balance_side = 0.0
	marker.hide()

func landed():
	afterglow = create_tween()
	afterglow.tween_property(marker.material_override, "shader_parameter/fade", 0.0, 0.24)

# Project the footprint tessellation onto only the aimed stone. Invalid samples are
# clipped at its lip. Ordinary depth testing still hides it behind other rocks.
func wrap_marker(hit: Dictionary, facing: Basis, route):
	var stone = route.stones[hit.index]
	var origin: Vector3 = hit.position
	var tilt := Basis(Quaternion(Vector3.UP,hit.normal))*facing
	var rock_transform: Transform3D = stone.node.transform
	if wrapped_piece==hit.index and wrapped_at.is_equal_approx(origin) and wrapped_basis.is_equal_approx(tilt) and wrapped_stone.is_equal_approx(rock_transform):
		return
	wrapped_piece = hit.index
	wrapped_at = origin
	wrapped_basis = tilt
	wrapped_stone = rock_transform
	var samples := PackedVector3Array()
	var uvs := PackedVector2Array()
	var stride := MARKER_GRID.x+1
	for y in MARKER_GRID.y+1:
		for x in stride:
			var uv := Vector2(x,y)/Vector2(MARKER_GRID)
			var plane := (uv-Vector2(0.5,0.5))*MARKER_SIZE
			var p := origin+tilt*Vector3(plane.x,0,plane.y)
			var top: Vector3 = route.top_at(stone,Vector2(p.x,-p.z))
			samples.append(top+Vector3.UP*0.014-origin if top.is_finite() else Vector3.INF)
			uvs.append(uv)
	var indexes := PackedInt32Array()
	for y in MARKER_GRID.y:
		for x in MARKER_GRID.x:
			var a := x+y*stride
			var b := a+1
			var c := a+stride
			var d := c+1
			if samples[a].is_finite() and samples[b].is_finite() and samples[c].is_finite():
				indexes.append_array(PackedInt32Array([a,b,c]))
			if samples[b].is_finite() and samples[c].is_finite() and samples[d].is_finite():
				indexes.append_array(PackedInt32Array([b,d,c]))
	# Do not include infinities in the renderer's vertex buffer/AABB.
	for i in samples.size():
		if not samples[i].is_finite():
			samples[i] = Vector3.ZERO
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = samples
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indexes
	var mesh := ArrayMesh.new()
	if not indexes.is_empty():
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	marker.mesh = mesh
	marker.global_transform = Transform3D(Basis.IDENTITY,origin)

# Match the contact that TRANSFER will actually consume. Fatigue cost from
# material or a generally uneven tread must not claim a skid will happen.
static func landing_notice(hit: Dictionary) -> Vector2:
	if hit.is_empty() or not hit.get("supported",false):
		return Vector2.ZERO
	var will_slide := not is_zero_approx(float(hit.get("slide",0.0)))
	if will_slide:
		return Vector2(0.0,1.0)
	var downhill := absf(float(hit.get("downhill",0.0)))
	var missing_sole := 1.0-float(hit.get("support_share",1.0))
	var caution:=maxf(0.36*smoothstep(0.18,0.64,downhill),0.34*smoothstep(0.24,0.50,missing_sole))
	if hit.get("wet",false):
		caution=maxf(caution,0.62)
	return Vector2(caution,0.0)

func show_target(hit, facing, valid, foot, route=null):
	if afterglow and afterglow.is_valid():
		afterglow.kill()
	marker.material_override.set_shader_parameter("fade", 1.0)
	var was_visible := marker.visible
	marker.visible = valid and not hit.is_empty() and hit.supported
	if marker.visible:
		var exact_surface: bool = route!=null and hit.has("index")
		marker.material_override.set_shader_parameter("conformed",exact_surface)
		if exact_surface:
			wrap_marker(hit,facing,route)
		else:
			marker.mesh = flat_marker
			wrapped_piece = -2
			marker.global_transform = Transform3D(Basis(Quaternion(Vector3.UP,hit.normal))*facing, hit.position)
		marker.material_override.set_shader_parameter("valid", valid)
		var piece: int = hit.get("index",-1)
		var notice := landing_notice(hit)
		desired_peril = notice.x
		# On the same rock, a safe hit instantly clears a prior red warning.
		marker.material_override.set_shader_parameter("will_slide",notice.y>0.0)
		# The same sole-fitted plane that influences balance also orients the graphic.
		var normal: Vector3 = hit.normal
		marker.material_override.set_shader_parameter("downhill_uv",Vector2(normal.dot(facing.x),normal.dot(facing.z)))
		if not was_visible or piece != marker_piece or foot != marker_foot:
			marker_peril = desired_peril
			marker.material_override.set_shader_parameter("peril",marker_peril)
		marker_piece = piece
		marker_foot = foot
		marker.material_override.set_shader_parameter("side", -1.0 if foot == 0 else 1.0)

func _process(delta: float):
	if marker.visible and marker.material_override:
		marker_peril = lerpf(marker_peril,desired_peril,1.0-exp(-23.0*delta))
		marker.material_override.set_shader_parameter("peril",marker_peril)

func segment(node, a: Vector3, b: Vector3, right: Vector3):
	var axis := (b-a).normalized()
	var forward := right.cross(axis).normalized()
	var basis := Basis(axis.cross(forward), axis, forward)
	node.global_transform = Transform3D(basis.scaled_local(Vector3(1,a.distance_to(b)+0.032,1)), (a+b)*0.5)

func hip_offset(i: int) -> Vector3:
	return Basis(Vector3.UP,pelvic_yaw)*Vector3((i*2-1)*0.105,0,0)

# Vertical reach limit for a planted sole. Keep a little knee flex at full reach.
func max_hip_y(center: Vector3, foot: Vector3, i: int, facing: Basis) -> float:
	var d := facing.inverse() * (foot-center) + ANKLE - hip_offset(i)
	return foot.y + ANKLE.y + sqrt(maxf(0.0, (2*LINK-0.004)**2 - d.x*d.x - d.z*d.z))

func pose(pelvis: Vector3, feet: Array[Vector3], facing: Basis, delta: float, swing: Vector2, dip: float):
	var stride := clampf((feet[0]-feet[1]).dot(facing.z)*2.1,-1,1)
	var tilt := (pelvis-(feet[0]+feet[1])*0.5).dot(facing.x)
	var follow := 1.0-exp(-10.0*delta)
	var airborne := sin(PI*maxf(swing.x,swing.y))
	var span := feet[0].distance_to(feet[1])
	pelvic_yaw = lerpf(pelvic_yaw,stride*0.13,1.0-exp(-15.0*delta))
	balance = lerpf(balance,airborne + 0.42*dip + maxf(0,span-0.55),follow)
	twist = lerpf(twist, stride*0.19, follow)
	counter = lerpf(counter,twist/0.19,1.0-exp(-8.0*delta))
	lean = lerpf(lean,clampf(-tilt*0.71,-0.15,0.15),follow)
	flex = lerpf(flex,dip,follow)
	var recovering := absf(balance_direction)>0.01
	balance_arms = lerpf(balance_arms,1.0+brace_pulse if recovering else 0.0,1.0-exp(-(15.0 if recovering else 7.0)*delta))
	balance_wrists = lerpf(balance_wrists,balance_arms,1.0-exp(-6.5*delta))
	if recovering:
		balance_side = lerpf(balance_side,balance_direction,1.0-exp(-20.0*delta))
	var ordinary_roll := lean-sway*0.24+balance_side*balance_arms*0.16
	var chest_roll := lerpf(ordinary_roll,rear_counter_lean,smoothstep(0.04,0.24,absf(rear_counter_lean)))
	var chest := facing * Basis.from_euler(Vector3(-0.125-flex*0.115-balance*0.065-strain*0.11,-twist,chest_roll))
	# Shoulder turns away first; the opposite sleeve follows as they catch themselves.
	var shoulder_check := hiker_turn*0.28+brush_side*(0.19*brush_lift-0.09*brush_answer)
	chest *= Basis.from_euler(Vector3(-0.90*absf(fall)-0.13*brush_lift-0.13*storm_brace,shoulder_check,-0.84*fall-0.12*shoulder_check-0.10*hiker_turn))
	body.global_transform = Transform3D(chest, pelvis)
	belt.global_transform = Transform3D(facing*Basis(Vector3.UP,pelvic_yaw),pelvis)

	for i in 2:
		var side := i*2-1
		var hip := pelvis + facing * hip_offset(i)
		var t := swing[i]
		var lift := sin(PI*t)
		var pitch := -0.23*sin(TAU*t)*lift
		var planted_basis := Basis(Vector3.UP,sole_yaws[i]) if sole_yaws.size()==2 else facing
		var shoe := Basis(Quaternion(Vector3.UP,soles[i])) * planted_basis * Basis(Vector3.RIGHT,pitch)
		legs[i][2].global_transform = Transform3D(shoe,feet[i])
		var ankle := feet[i] + shoe * ANKLE
		var axis := (ankle-hip).normalized()
		var bend := (-facing.z + facing.x*side*0.09).slide(axis).normalized()
		var height := sqrt(maxf(0.0, LINK*LINK - hip.distance_squared_to(ankle)*0.25))
		var knee := (hip+ankle)*0.5 + bend * height
		segment(legs[i][0], hip, knee, facing.x)
		segment(legs[i][1], knee, ankle, facing.x)
		legs[i][3].global_position = knee
		arm_swing[i] = lerpf(arm_swing[i], lift*lift, follow)
		pose_arm(i,side,chest,facing,pelvis,arm_swing[i])

func pose_arm(i: int, side: int, chest: Basis, facing: Basis, pelvis: Vector3, lift: float):
	var shoulder := pelvis + chest * Vector3(side*0.195,0.428,0)
	# Shoulder leads, wrist trails. Swing the opposite arm with the advancing foot.
	var reach := side*counter
	var upper := Vector3(side*(0.121+0.054*balance),-0.27,0.018+reach*0.086)
	var lower := Vector3(side*(0.028+0.044*balance),-0.175+0.061*balance+0.045*reach,-0.212+reach*0.047)
	upper += Vector3(side*strain*0.18, strain*0.12-side*sway*0.09, strain*0.045)
	lower += Vector3(side*strain*0.11, strain*0.135-side*sway*0.068, 0)
	var outside := clampf(0.5+0.5*balance_side*side,0.0,1.0)
	upper += Vector3(side*balance_arms*(0.12+0.37*outside),balance_arms*(0.075+0.23*outside),-0.045*balance_arms)
	lower += Vector3(side*balance_wrists*(0.055+0.25*outside),balance_wrists*(0.15-0.10*outside),-0.04*balance_wrists)
	# Loss of support: the low-side palm braces, the far arm protects the face.
	# 'fall' is signed authored motion, not a second impact or a physics input.
	var fall_amount := absf(fall)
	var near_ground := side*fall>0.0
	var fall_brace := smoothstep(0.015,0.24,fall_amount)
	var settle_brace := smoothstep(0.74,1.0,fall_amount)
	# Keep linked arms; move the leading glove up and forward, then let the
	# far glove catch up lower. Hands briefly turn out with the palm upright.
	var first := side*brush_side>0.0
	var catch_weight := brush_lift if first else brush_answer
	if catch_weight>0.0:
		var upper_catch := Vector3(side*(0.155 if first else 0.22),0.015 if first else -0.13,-0.30)
		var lower_catch := Vector3(side*(0.010 if first else -0.04),0.145 if first else 0.08,-0.235)
		upper = upper.lerp(upper_catch,catch_weight*0.92)
		lower = lower.lerp(lower_catch,catch_weight*0.92)
	# Two grounded boots: tuck the arms in low rather than flailing.
	upper = upper.lerp(Vector3(side*0.047,-0.28,-0.070),storm_brace)
	lower = lower.lerp(Vector3(-side*0.092,-0.115,-0.218),storm_brace)
	if fall_brace>0.0:
		var brace_upper := Vector3(side*0.66,-0.28,-0.31) if near_ground else Vector3(side*0.34,-0.04,-0.52)
		var brace_lower := Vector3(side*0.34,-0.68,-0.51) if near_ground else Vector3(-side*0.40,0.52,-0.49)
		brace_upper = brace_upper.lerp(Vector3(side*0.25,-0.37,-0.31),settle_brace*0.72)
		brace_lower = brace_lower.lerp(Vector3(-side*0.11,-0.42,-0.41),settle_brace*0.62)
		upper = upper.lerp(brace_upper,fall_brace)
		lower = lower.lerp(brace_lower,fall_brace)
	if victory > 0:
		var arc := victory*PI
		upper = upper.lerp(Vector3(side*0.18,0.25,-0.07+0.07*reach),victory)
		upper.x += side*0.21*sin(arc)
		lower = lower.lerp(Vector3(side*0.06,0.27,-0.04+0.08*reach),victory)
	var elbow := shoulder + facing * upper.normalized()*0.30
	var wrist := elbow + facing * lower.normalized()*0.28
	var arm = arms[i]
	segment(arm[0],shoulder,elbow,facing.x)
	segment(arm[1],elbow,wrist,facing.x)
	var glove := Vector3(-0.62+lift*0.21+reach*0.13,side*(0.29-0.18*balance),side*(0.5-0.24*balance))
	glove = glove.lerp(Vector3(0.72 if first else 0.49,-side*0.24,side*0.94),catch_weight)
	var brace_glove := Vector3(-1.0,-side*0.21,side*0.26) if near_ground else Vector3(0.37,side*0.45,side*0.54)
	glove = glove.lerp(brace_glove,fall_brace)
	glove = glove.lerp(Vector3(1.35,-side*0.85,side*0.32),victory)
	arm[2].global_transform = Transform3D(facing*Basis.from_euler(glove),wrist)
	arm[3].global_position = elbow
	arm[4].global_position = wrist
