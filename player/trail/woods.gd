extends Node3D

const Course = preload("res://player/trail/team/route.gd")
const DEPTH := 0.129
var rng := RandomNumberGenerator.new()
var timber: Array[Transform3D] = []
var cord: Array[Transform3D] = []
var bark: Array[Transform3D] = []
var sprays: Array[Transform3D] = []
var shrubs: Array[Transform3D] = []
var chips: Array[Transform3D] = []
var sun := DirectionalLight3D.new()
var env := Environment.new()

func _ready():
	rng.seed = 849
	light_ridge()
	banks()
	for side in [-1,1]:
		var last := Vector3.ZERO
		for j in 16:
			var d := j*1.6-0.7
			var base := place(side*1.57,d)
			var top := base+Vector3.UP*0.95
			pole(timber,base-Vector3.UP*0.15,top,0.056)
			if j>0:
				for y in [0.13,0.54]:
					var a: Vector3 = last-Vector3.UP*y
					for k in range(1,9):
						var t := k/8.0
						var b: Vector3 = last.lerp(top,t)-Vector3.UP*(y+sin(t*PI)*0.067)
						pole(cord,a,b,0.014)
						a=b
			last=top
		for j in 54:
			var d := rng.randf_range(-4,28)
			var x: float = side*rng.randf_range(2.75,10.0)
			tree(place(x,d),rng.randf_range(4.5,9.6))
		for j in 520:
			var x: float = side*rng.randf_range(1.52,6.7)
			var d := rng.randf_range(-3,26)
			var scale_factor := rng.randf_range(0.16,0.66)
			shrubs.append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*scale_factor),
				place(x,d)+Vector3.UP*scale_factor*0.25))
	var wood := StandardMaterial3D.new()
	wood.albedo_texture = preload("res://player/trail/team/textures/forest_floor_diff_1k.jpg")
	wood.albedo_color = Color("aa9577")
	wood.uv1_scale = Vector3(0.22,1.25,1)
	batch(bark,tube(0.65),wood)
	var post := wood.duplicate()
	post.albedo_color=Color("dec6a1")
	post.uv1_scale=Vector3(0.12,0.45,1)
	batch(timber,tube(0.97),post)
	var hemp := StandardMaterial3D.new()
	hemp.albedo_color=Color("bcad89")
	batch(cord,tube(1.0),hemp)
	var leaves := ShaderMaterial.new()
	leaves.shader = preload("res://player/trail/canopy.gdshader")
	batch(sprays,foliage(118),leaves)
	batch(shrubs,foliage(62),leaves)
	var rock := StandardMaterial3D.new()
	rock.albedo_texture = preload("res://player/trail/team/textures/mossy_rock_diff_1k.jpg")
	rock.albedo_color = Color("948d78")
	rock.uv1_triplanar = true
	rock.uv1_world_triplanar = true
	var scan = Course.ROCK.instantiate()
	batch(chips,scan.find_children("*","MeshInstance3D",true,false)[0].mesh,rock)
	scan.free()

func light_ridge():
	sun.rotation_degrees = Vector3(-43,-62,0)
	sun.light_color = Color("fff0cf")
	sun.light_energy = 1.04
	sun.shadow_enabled = true
	sun.shadow_blur = 1.35
	sun.directional_shadow_max_distance = 24.0
	add_child(sun)
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = preload("res://player/trail/ridge.gdshader")
	sky_mat.set_shader_parameter("mountains",preload("res://player/trail/ridge.jpg"))
	sky_mat.set_shader_parameter("woodland",preload("res://player/trail/forest.jpg"))
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky_mat
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("cfdef1")
	env.ambient_light_energy = 0.64
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.1
	env.fog_enabled = true
	env.fog_density = 0.009
	env.fog_sky_affect = 0.0
	env.fog_light_color = Color("c1d5df")
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)

func place(x: float,d: float) -> Vector3:
	var shoulder := smoothstep(1.45,5.5,absf(x))
	var rise := shoulder*(0.7+sin(d*0.88+x)*0.39+0.7*cos(x*1.6+d*0.4))
	return Course.slope(Vector2(Course.center(d)+x,d))+Vector3.UP*(rise-DEPTH)

func banks():
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in 101:
		for col in 65:
			var x := (col-32)*0.36
			var d := row*0.36-7
			st.set_uv(Vector2(x,d)*0.39)
			st.add_vertex(place(x,d))
			if col>0 and row>0:
				var n := row*65+col
				for i in [n-66,n-1,n,n-66,n,n-65]:
					st.add_index(i)
	st.generate_normals()
	var obj := MeshInstance3D.new()
	obj.mesh = st.commit()
	var earth := StandardMaterial3D.new()
	earth.albedo_texture = preload("res://player/trail/team/textures/forest_floor_diff_1k.jpg")
	earth.albedo_color = Color("c0ac93")
	earth.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	earth.roughness = 0.96
	earth.cull_mode = BaseMaterial3D.CULL_DISABLED
	obj.material_override = earth
	add_child(obj)
	for j in 160:
		var x := (-1 if j%2 else 1)*rng.randf_range(1.95,6.0)
		var d := rng.randf_range(-2,25)
		var size := rng.randf_range(0.18,0.76)
		var rot := Basis.from_euler(Vector3(rng.randf(),rng.randf()*TAU,0.22))
		chips.append(Transform3D(rot.scaled(Vector3(1,0.69,0.9)*size),place(x,d)))

func tree(at: Vector3,h: float):
	var tip := at+Vector3(rng.randf_range(-1,1),h,rng.randf_range(-1,1))
	var fork := at.lerp(tip,0.52)+Vector3(rng.randf_range(-0.42,0.42),0,0.1)
	pole(bark,at-Vector3.UP*0.4,fork,h*0.024)
	pole(bark,fork,tip,h*0.016)
	for i in 7:
		var dir := Basis(Vector3.UP,i*2.4+at.x)*Vector3(rng.randf_range(0.9,2.15),rng.randf_range(0.65,1.69),0)
		var a := fork.lerp(tip,i/7.0)
		var b := a+dir
		pole(bark,a,b,h*0.006)
		for k in 3:
			var c := b+Vector3(rng.randf_range(-0.8,0.8),rng.randf_range(0,0.8),rng.randf_range(-0.8,0.8))
			pole(bark,b,c,0.016)
			sprays.append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*rng.randf_range(0.72,1.42)),c))

func foliage(count: int) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in count:
		var v := Vector3(rng.randf_range(-1,1),rng.randf_range(-0.43,0.43),rng.randf_range(-1,1))
		var axis := Basis.from_euler(Vector3(rng.randf_range(-1.2,1.1),i*2.4,rng.randf_range(-1.2,1.2)))
		var l := axis.z*rng.randf_range(0.09,0.23)
		var w := axis.x*rng.randf_range(0.034,0.093)
		var color := Color("23422b").lerp(Color("93b841"),rng.randf()**1.7)
		for pt in [v-l,v-w,v+l,v-l,v+l,v+w]:
			st.set_normal((Vector3.UP+axis.y*0.65).normalized())
			st.set_color(color)
			st.add_vertex(pt)
	return st.commit()

func pole(group: Array[Transform3D],a: Vector3,b: Vector3,r: float):
	var y := (b-a).normalized()
	var x := y.cross(Vector3.FORWARD).normalized()
	group.append(Transform3D(Basis(x*r,y*a.distance_to(b),x.cross(y)*r),(a+b)*0.5))

func tube(taper: float):
	var mesh := CylinderMesh.new()
	mesh.height = 1
	mesh.bottom_radius = 1
	mesh.top_radius = taper
	mesh.radial_segments = 9
	mesh.rings = 1
	return mesh

func batch(group: Array[Transform3D],mesh: Mesh,mat: Material):
	var obj := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = group.size()
	for i in group.size():
		mm.set_instance_transform(i,group[i])
	obj.multimesh = mm
	obj.material_override = mat
	add_child(obj)
