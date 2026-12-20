extends RefCounted

static func material_for(id: String) -> Material:
	var base := "res://visual/trailside_assets/leaf_" + id
	var col:=ResourceLoader.load(base+"_color.jpg") as Texture2D if ResourceLoader.exists(base+"_color.jpg") else null
	var mask:=ResourceLoader.load(base+"_opacity.jpg") as Texture2D if ResourceLoader.exists(base+"_opacity.jpg") else null
	var nor:=ResourceLoader.load(base+"_normalgl.jpg") as Texture2D if ResourceLoader.exists(base+"_normalgl.jpg") else null
	if col == null or mask == null or nor == null:
		return null
	var mat := ShaderMaterial.new()
	mat.shader=preload("res://visual/leaf_cutout.gdshader")
	mat.set_shader_parameter("leaf_color",col)
	mat.set_shader_parameter("leaf_opacity",mask)
	mat.set_shader_parameter("leaf_normal",nor)
	return mat

static func cluster(seed: int, broad: bool) -> Mesh:
	var rng:=RandomNumberGenerator.new()
	rng.seed=seed
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in (29 if broad else 22):
		var az := rng.randf()*TAU
		var radial:=Vector3(cos(az),0.0,sin(az))
		var along:=Vector3(radial.x,rng.randf_range(-1.15,1.15),radial.z).normalized()
		var side:=along.cross(Vector3.UP).normalized().rotated(along,rng.randf_range(-1.23,1.23))
		var normal:=side.cross(along)
		var radial_dist:=rng.randf_range(0.12,0.64)
		var ctr := Vector3(radial.x,0.0,radial.z)*radial_dist
		ctr.y=rng.randf_range(-0.69,0.71)*sqrt(1.0-radial_dist)
		var len:=rng.randf_range(0.32,0.83)
		var width:=rng.randf_range(0.43,0.68)
		var tint:=Color("aeb690").lerp(Color("f6e7c0"),rng.randf())
		for cut in 2:
			for k in [0,2,1,1,2,3]:
				var u:=float(k%2)
				var v:=float(cut+k/2)/2.0
				var p:=ctr+side*((u-0.5)*width)+along*((v-0.5)*len)+normal*sin(v*PI)*0.13
				st.set_color(tint)
				st.set_normal(normal)
				st.set_uv(Vector2(u,1.0-v))
				st.add_vertex(p)
	st.generate_tangents()
	return st.commit()