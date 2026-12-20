extends RefCounted

const Leaves := preload("res://visual/leaf_cutouts.gd")

# Authored far shoulders, framed from actual 19m/54m/103m boot stances.
# Keep the skyline, valley center, and the course access gaps open.
const GROVES: Array[Vector4] = [
	Vector4(15.5,24.5,4.3,4.6), Vector4(22.7,33.0,5.5,5.2), Vector4(12.1,13.1,2.4,2.45),
	Vector4(-14.7,61.4,4.3,5.2), Vector4(-13.0,45.8,4.0,5.7),
	Vector4(15.4,47.9,4.4,4.9),
	Vector4(13.6,110.4,4.7,4.3), Vector4(-13.9,103.2,4.3,3.8),
]
const TALUS: Array[Vector4] = [
	Vector4(10.8,28.9,2.3,1.4), Vector4(17.4,34.9,2.7,1.6),
	Vector4(-10.5,57.8,2.2,1.27), Vector4(-16.5,60.5,2.5,1.35),
	Vector4(13.3,48.1,2.2,1.46), Vector4(-7.85,49.2,1.55,0.94), Vector4(8.7,106.0,2.2,1.45),
	Vector4(-11.3,107.8,1.9,1.37),
]

static func compose(verge,course) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed=145_297
	var needle_clusters: Array[Transform3D]=[]
	var broad_clusters: Array[Transform3D]=[]
	var trunk_bits: Array[Transform3D]=[]
	var rubble: Array[Transform3D]=[]
	var trees := 0
	for gidx in GROVES.size():
		var g := GROVES[gidx]
		var count := 3+gidx%3
		for i in count:
			var angle := float(i)*2.399+rng.randf_range(-0.26,0.30)
			var reach := g.z*sqrt(float(i)/float(count))*rng.randf_range(0.63,1.22)
			var x := g.x+cos(angle)*reach
			var d := g.y+sin(angle)*reach*1.22
			var ground: Vector3 = verge.floor_at(x,d)
			var h := g.w*rng.randf_range(0.60,1.20)
			var lean := Vector3(rng.randf_range(-0.43,0.45),h,rng.randf_range(-0.32,0.31))
			verge.piece(trunk_bits,ground-Vector3.UP*0.16,ground+lean,h*rng.randf_range(0.022,0.032))
			var broad := (i+gidx)%3==0
			for limb in 6:
				var t := 0.39 + float(limb)*0.096 + rng.randf_range(-0.045,0.049)
				var a := angle + float(limb)*2.399 + rng.randf_range(-0.5,0.5)
				var spread := h*lerpf(0.42 if broad else 0.36,0.11,t)*rng.randf_range(0.84,1.22)
				var bough := ground+lean*t+Vector3(cos(a)*spread*0.49,0.14,sin(a)*spread*0.52)
				var crown := Transform3D(Basis(Vector3.UP,a).scaled(Vector3(spread*1.4,spread*(1.08 if broad else 0.77),spread*1.2)),bough)
				if broad:
					broad_clusters.append(crown)
				else:
					needle_clusters.append(crown)
			trees+=1
	for t in TALUS:
		for i in 5:
			var theta := rng.randf_range(0,TAU)
			var reach := t.z*rng.randf_range(0.14,1.03)
			var x := t.x+cos(theta)*reach
			var d := t.y+sin(theta)*reach
			# One exposed shoulder stone per lobe; smaller companions taper into soil.
			var scale := t.w*rng.randf_range(0.78,1.24) if i==0 else t.w*rng.randf_range(0.20,0.58)
			var p: Vector3 = verge.floor_at(x,d)
			var rock_rotation := Basis.from_euler(Vector3(rng.randf_range(-0.25,0.28),theta,-0.19))
			rubble.append(Transform3D(rock_rotation.scaled(Vector3(scale*1.24,scale*0.57,scale)),p-Vector3.UP*scale*0.09))
			var bush := p+Vector3(sin(theta)*0.68,0.19,-cos(theta)*0.8)
			var w := rng.randf_range(0.42,0.84)
			broad_clusters.append(Transform3D(Basis(Vector3.UP,theta).scaled(Vector3(w,w*0.74,w*0.82)),bush))
	var broad_mat := Leaves.material_for("024")
	var needles_mat := Leaves.material_for("019")
	if broad_mat != null:
		verge.batch("FarShoulderBroadleaf",broad_clusters,Leaves.cluster(3707,true),broad_mat,54.0,false)
	if needles_mat != null:
		verge.batch("FarShoulderNeedles",needle_clusters,Leaves.cluster(6851,false),needles_mat,58.0,false)
	verge.batch("FarShoulderTrunks",trunk_bits,verge.tube(0.47,7),verge.bark(),58.0,false)
	if course.outcrop_mesh != null:
		verge.batch("FarShoulderEmbeddedStone",rubble,course.outcrop_mesh,course.outcrop_material,47.0,false)
	verge.set_meta("far_gallery_trees",trees)
	verge.set_meta("far_gallery_rubble",rubble.size())