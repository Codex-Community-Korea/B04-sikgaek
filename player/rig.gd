extends Node3D

var marker := MeshInstance3D.new()
var afterglow: Tween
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

var arms := []
var twist := 0.0
var lean := 0.0
var flex := 0.0

# Rounded volumes and tapered sleeves keep joint silhouettes continuous.
func oval(parent, size: Vector3, color, at, layer := 1):
	var mesh := SphereMesh.new()
	mesh.radial_segments = 20
	mesh.rings = 12
	var node = part(parent, mesh, color, at, layer)
	node.scale = size
	return node

func taper(start: float, end: float, color: String):
	var mesh := CylinderMesh.new()
	mesh.top_radius = end
	mesh.bottom_radius = start
	mesh.height = 1
	mesh.radial_segments = 20
	return part(self, mesh, color)

func make_boot(side: int):
	var boot := Node3D.new()
	add_child(boot)
	var rubber := "242522"
	oval(boot,Vector3(0.137,0.049,0.29),rubber,Vector3(0,0.025,0))
	oval(boot,Vector3(0.134,0.047,0.285),"a17b52",Vector3(0,0.041,0))
	oval(boot,Vector3(0.131,0.11,0.273),"945336",Vector3(0,0.072,0))
	oval(boot,Vector3(0.124,0.104,0.14),rubber,Vector3(-side*0.004,0.064,-0.074))
	oval(boot,Vector3(0.126,0.173,0.165),"733d29",Vector3(0,0.11,0.046))
	oval(boot,Vector3(0.14,0.062,0.153),"392d28",Vector3(0,0.166,0.049))
	var tongue = oval(boot,Vector3(0.078,0.055,0.146),"50342b",Vector3(0,0.126,-0.02))
	tongue.rotation.x = -0.57
	for j in 5:
		var lace = block(boot,Vector3(0.083,0.006,0.006),"dcab69",
			Vector3(0,0.12+j*0.011,-0.067+j*0.016))
		lace.rotation = Vector3(-0.55,0.19 if j%2 else -0.19,0)
	return boot

func make_hand(side: int):
	var hand := Node3D.new()
	add_child(hand)
	oval(hand,Vector3(0.093,0.052,0.124),"373e38",Vector3(0,0,-0.039))
	oval(hand,Vector3(0.075,0.034,0.076),"655b45",Vector3(0,0.014,-0.051))
	for j in 4:
		var finger = oval(hand,Vector3(0.021,0.023,[0.086,0.093,0.084,0.068][j]),
			"2c312e",Vector3(side*(j-1.5)*0.021,-0.013,-0.112+j*0.003))
		finger.rotation = Vector3(-0.37,-side*(j-1.5)*0.086,0)
	var thumb = oval(hand,Vector3(0.029,0.032,0.081),"373e38",Vector3(-side*0.046,-0.016,-0.058))
	thumb.rotation.y = 0.55*side
	return hand

func _ready():
	add_child(body)
	oval(body,Vector3(0.39,0.29,0.265),"383d36",Vector3.ZERO,2)
	oval(body,Vector3(0.41,0.59,0.30),"a64c29",Vector3(0,0.255,0),2)
	oval(body,Vector3(0.45,0.34,0.29),"bf5a2f",Vector3(0,0.385,0),2)
	oval(body,Vector3(0.32,0.18,0.32),"793a25",Vector3(0,0.49,0.04),2)
	oval(body,Vector3(0.185,0.25,0.213),"9e684c",Vector3(0,0.631,-0.068),2)
	oval(body,Vector3(0.218,0.181,0.246),"303b33",Vector3(0,0.703,-0.05),2)
	oval(body,Vector3(0.34,0.56,0.236),"36443f",Vector3(0,0.32,0.186),2)
	oval(body,Vector3(0.28,0.31,0.139),"47574e",Vector3(0,0.27,0.264),2)
	for side in [-1,1]:
		var boot = make_boot(side)
		legs.append([taper(0.098,0.072,"505342"),taper(0.074,0.052,"45493d"),boot,
			oval(self,Vector3(0.151,0.169,0.159),"45493d",Vector3.ZERO)])
		arms.append([taper(0.078,0.058,"b95129"),taper(0.063,0.042,"984328"),
			make_hand(side),oval(self,Vector3.ONE*0.127,"a44725",Vector3.ZERO),
			oval(self,Vector3.ONE*0.095,"2b302b",Vector3.ZERO)])
	add_child(marker)
	marker.mesh = PlaneMesh.new()
	marker.mesh.size = Vector2(0.42,0.49)
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://player/sole.gdshader")
	marker.material_override = mat
	marker.hide()

func reset_pose():
	twist = 0.0
	flex = 0.0
	lean = 0.0
	marker.hide()

func landed():
	afterglow = create_tween()
	afterglow.tween_property(marker.material_override, "shader_parameter/fade", 0.0, 0.24)

func show_target(hit, facing, valid, foot):
	if afterglow and afterglow.is_valid():
		afterglow.kill()
	marker.material_override.set_shader_parameter("fade", 1.0)
	marker.visible = not hit.is_empty() and hit.supported
	if marker.visible:
		marker.global_transform = Transform3D(facing, hit.position + hit.normal * 0.004)
		marker.material_override.set_shader_parameter("valid", valid)
		marker.material_override.set_shader_parameter("side", -1.0 if foot == 0 else 1.0)

func segment(node, a: Vector3, b: Vector3, right: Vector3):
	var axis := (b-a).normalized()
	var forward := right.cross(axis).normalized()
	var basis := Basis(axis.cross(forward), axis, forward)
	node.global_transform = Transform3D(basis.scaled_local(Vector3(1,a.distance_to(b)+0.032,1)), (a+b)*0.5)

func pose(pelvis: Vector3, feet: Array[Vector3], facing: Basis, delta: float, swing: Vector2, dip: float):
	var stride := clampf((feet[0]-feet[1]).dot(facing.z)*2.1,-1,1)
	var tilt := (pelvis-(feet[0]+feet[1])*0.5).dot(facing.x)
	var follow := 1.0-exp(-11.0*delta)
	twist = lerpf(twist, stride*0.145, follow)
	lean = lerpf(lean,-tilt*0.52, follow)
	flex = lerpf(flex,dip,follow)
	var chest := facing * Basis.from_euler(Vector3(-0.13-flex*0.085,-twist,lean))
	body.global_transform = Transform3D(chest, pelvis)
	var hips := facing * Basis(Vector3.UP, stride*0.135)
	for i in 2:
		var side := i*2-1
		var hip := pelvis + hips.x * side * 0.105
		var t := swing[i]
		var lift := sin(PI*t)
		var pitch := -0.23*sin(TAU*t)*lift
		var shoe := facing * Basis(Vector3.RIGHT,pitch)
		legs[i][2].global_transform = Transform3D(shoe,feet[i])
		var ankle := feet[i] + shoe * Vector3(0,0.123,0.045)
		var axis := (ankle-hip).normalized()
		var bend := (-facing.z + facing.x*side*0.09).slide(axis).normalized()
		# Smooth the transition into extension near the visual reach limit.
		var h2 := 0.416 ** 2 - hip.distance_squared_to(ankle)*0.25
		var height := sqrt(0.5*(h2+sqrt(h2*h2+0.000018))+0.0005)
		var knee := (hip+ankle)*0.5 + bend * height
		segment(legs[i][0], hip, knee, facing.x)
		segment(legs[i][1], knee, ankle, facing.x)
		legs[i][3].global_transform = Transform3D(facing,knee)
		pose_arm(i,side,chest,facing,pelvis,lift)

func pose_arm(i: int, side: int, chest: Basis, facing: Basis, pelvis: Vector3, lift: float):
	var shoulder := pelvis + chest * Vector3(side*0.195,0.428,0)
	var reach := side*twist
	var elbow := shoulder + facing * Vector3(side*(0.158+0.047*lift),-0.264,-0.04+reach*0.46)
	var wrist := elbow + facing * Vector3(side*(0.052+0.035*flex),-0.142+0.045*lift,-0.244+reach*0.24)
	var arm = arms[i]
	segment(arm[0],shoulder,elbow,facing.x)
	segment(arm[1],elbow,wrist,facing.x)
	arm[2].global_transform = Transform3D(facing*Basis.from_euler(Vector3(-0.35,side*0.17,side*0.52)),wrist)
	arm[3].global_position = elbow
	arm[4].global_position = wrist
