extends RefCounted

const SHADER = preload("res://assets/granite_v4/granite.gdshader")
const MODELS = [
	preload("res://assets/granite_v4/granite_00.glb"),
	preload("res://assets/granite_v4/granite_01.glb"),
	preload("res://assets/granite_v4/granite_02.glb"),
	preload("res://assets/granite_v4/granite_03.glb"),
	preload("res://assets/granite_v4/granite_04.glb"),
	preload("res://assets/granite_v4/granite_05.glb"),
	preload("res://assets/granite_v4/granite_06.glb"),
	preload("res://assets/granite_v4/granite_07.glb"),
]
const TONES = ["c9b99f", "afb0ad", "dacdb8", "bfa996", "929595", "d7d1cd", "a2a09a"]
var shapes := []
var finishes := []

func _init():
	for packed in MODELS:
		var model = packed.instantiate()
		var mesh = model.find_children("*", "MeshInstance3D", true, false)[0].mesh
		var ray := TriangleMesh.new()
		ray.create_from_faces(mesh.get_faces())
		var hit := ray.intersect_ray(Vector3.UP, Vector3.DOWN)
		shapes.append([mesh, hit.position])
		model.free()
	for kind in 3:
		for i in TONES.size():
			var mat := ShaderMaterial.new()
			mat.shader = SHADER
			mat.set_shader_parameter("stone", preload("res://assets/granite_v4/granite.png"))
			mat.set_shader_parameter("relief", preload("res://assets/granite_v4/relief.png"))
			mat.set_shader_parameter("surface", preload("res://assets/granite_v4/surface.png"))
			var tint := Color(TONES[i])
			if kind == 1:
				tint = tint.lerp(Color("c77f4d"), 0.62)
			if kind == 2:
				tint = tint.lerp(Color("7597ac"), 0.78)
			mat.set_shader_parameter("wet", kind == 2)
			mat.set_shader_parameter("tint", tint)
			mat.set_shader_parameter("offset", Vector3(i*0.37, i*0.59, i*0.17))
			mat.set_shader_parameter("growth_bias", 0.32 if i == 4 else -0.08 + 0.04*i)
			finishes.append(mat)

# Local origin lies on the stone's central top surface. Visual geometry only.
func make_stone(index: int, kind: int, footprint: Vector2, yaw: float) -> MeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = 15439 + index * 97
	var shape = shapes[posmod(index * 5, shapes.size())]
	var obj := MeshInstance3D.new()
	obj.mesh = shape[0]
	var dims := obj.get_aabb().size
	var scale3 := Vector3(footprint.x/dims.x, rng.randf_range(0.24,0.315)/dims.y, footprint.y/dims.z)
	var rot := Basis(Vector3.UP, yaw + PI*rng.randi_range(0,1))
	obj.basis = rot * Basis.from_scale(scale3)
	obj.position = -(obj.basis * shape[1])
	obj.material_override = finishes[kind*TONES.size()+rng.randi_range(0,TONES.size()-1)]
	obj.visibility_range_end = 15.0
	return obj
