extends RefCounted

const Course = preload("res://route.gd")
const Leaves = preload("res://visual/leaf_cutouts.gd")
const Understory = preload("res://visual/understory_patches.gd")

# Pure vista beyond the finish plateau. No collision, rails, walkable hints or
# new route nodes. Tuples use (cross-trail offset, meters beyond finish, scale).
static func compose(verge, course) -> void:
	var blocks: Array[Transform3D] = []
	for sample: Vector3 in [
		Vector3(-1.4,5.4,1.62),Vector3(0.75,6.7,1.36),Vector3(2.35,7.6,1.72),
		Vector3(-3.5,6.8,0.96),Vector3(4.0,9.0,1.06),Vector3(5.9,6.1,0.81),
		Vector3(-6.8,8.7,1.30),Vector3(-1.4,8.9,0.63),Vector3(3.4,5.3,0.58)
	]:
		var floor: Vector3 = verge.floor_at(sample.x,Course.FINISH+sample.y)
		var facing := Basis.from_euler(Vector3(0.09,sample.y*0.93,0.14*sin(sample.x)))
		var scale3 := Vector3(sample.z*1.07,sample.z*0.73,sample.z*0.85)
		blocks.append(Transform3D(facing.scaled(scale3),floor-Vector3.UP*0.07))
	if course.outcrop_mesh:
		verge.batch("FinishGraniteShelf",blocks,course.outcrop_mesh,course.outcrop_material,52.0,true)

	var low: Array[Transform3D] = []
	var stalks: Array[Transform3D] = []
	var grass: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 471607
	for site: Vector3 in [
		Vector3(-4.8,3.8,0.90),Vector3(4.5,4.0,0.75),
		Vector3(-2.6,6.8,0.65),Vector3(1.8,8.1,0.73),
		Vector3(-5.9,8.1,1.25),Vector3(7.5,9.9,1.09),
		Vector3(-5.0,12.3,1.05),Vector3(6.0,13.9,1.03),
		Vector3(-0.5,11.6,0.87),Vector3(2.2,13.2,0.66)
	]:
		for i in 4:
			var sideways := site.x+rng.randf_range(-0.95,0.95)
			var d := Course.FINISH+site.y+rng.randf_range(-0.6,0.6)
			var at: Vector3 = verge.floor_at(sideways,d)
			var k := site.z*rng.randf_range(0.45,1.07)
			var yaw := Basis(Vector3.UP,rng.randf()*TAU)
			low.append(Transform3D(yaw.scaled(Vector3(k,k*0.71,k*0.93)),at+Vector3.UP*k*0.33))
			grass.append(Transform3D(yaw.scaled(Vector3.ONE*k),at+Vector3(0.21,0.0,-0.48)))
	# Tall silhouettes stay at the flanks. The mountain skyline in the center remains open.
	for tree: Vector3 in [Vector3(-8.7,10.3,4.4),Vector3(9.2,13.1,5.2),Vector3(-6.2,16.2,3.6)]:
		var roots: Vector3 = verge.floor_at(tree.x,Course.FINISH+tree.y)
		var crown := roots+Vector3(0.32,tree.z,-0.26)
		verge.piece(stalks,roots,crown,0.10)
		for part in 4:
			var branch := roots.lerp(crown,0.53+part*0.13)
			var lean := Vector3(cos(part*2.39),0.28,sin(part*2.39))
			var width := tree.z*(0.30-part*0.035)
			verge.piece(stalks,branch,branch+lean*width,0.040)
			low.append(Transform3D(Basis(Vector3.UP,part*2.39).scaled(Vector3(width,width*0.71,width*0.95)),branch+lean*width*0.72))
	var foliage := Leaves.material_for("024")
	if foliage:
		verge.batch("FinishRainShrubs",low,Leaves.cluster(43197,true),foliage,44.0,false)
	verge.batch("FinishTreeLimbs",stalks,verge.tube(0.63,7),verge.bark(),47.0,false)
	var mat: StandardMaterial3D = verge.material("75845c")
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	verge.batch("FinishWetGrass",grass,Understory.tuft(997,10,0.29,0.033),mat,38.0,false)
	verge.set_meta("finish_decorative_boulders",blocks.size())
