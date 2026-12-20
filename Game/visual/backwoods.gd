extends RefCounted

const Leaves = preload("res://visual/leaf_cutouts.gd")

## Decorative copses: authored sightlines and clustered density, no route writes.
## References: KNPS Jirisan Baengmudong official guide; Sucker Punch Samurai Landscapes, GDC.
static func compose(verge, course) -> void:
	var needles:=Leaves.material_for("019")
	var deciduous:=Leaves.material_for("024")
	var rng:=RandomNumberGenerator.new()
	rng.seed=888316
	var green: Array[Transform3D]=[]
	var pine: Array[Transform3D]=[]
	var wood: Array[Transform3D]=[]
	var sticks: Array[Transform3D]=[]
	var stone: Array[Transform3D]=[]
	# Behind: two flanks and a staggered stand, leaving the middle spur open.
	# Downhill right: a thinner band around the big lookout at 19m, not a wall.
	var stands: Array[Vector3]=[
		Vector3(-3.7,-3.8,3.8),Vector3(4.4,-2.8,4.8),Vector3(-6.0,-7.0,5.0),
		Vector3(5.2,-6.8,5.5),Vector3(-8.1,-10.0,4.1),Vector3(8.4,-10.4,5.5),
		Vector3(-6.6,-13.2,6.8),Vector3(3.1,-12.6,6.2),Vector3(6.5,-15.7,6.5),
		Vector3(-2.8,-15.5,6.9),Vector3(11.3,-12.3,6.8),Vector3(-12.3,-11.7,6.4),
		Vector3(8.9,1.8,4.5),Vector3(11.8,3.8,5.8),Vector3(14.5,9.7,6.1),
		Vector3(10.2,9.1,4.5),Vector3(16.3,13.2,6.6),Vector3(14.8,25.5,4.9),
		Vector3(17.5,28.4,5.9),Vector3(10.2,33.2,4.4)
	]
	for t in stands.size():
		var sample:=stands[t]
		var at: Vector3=verge.floor_at(sample.x,sample.y)
		var h:=sample.z
		var tip:=at+Vector3(rng.randf_range(-0.64,0.64),h,rng.randf_range(-0.45,0.45))
		var fork:=at.lerp(tip,0.57)
		verge.piece(wood,at-Vector3.UP*0.17,fork,h*rng.randf_range(0.018,0.027))
		verge.piece(wood,fork,tip,h*0.012)
		var is_broad := t%4!=1 and t%7!=0
		for i in 9:
			var u:=0.43+i*0.061+rng.randf_range(-0.044,0.041)
			var start:=at.lerp(tip,u)
			var angle:=float(i)*2.399+float(t)*1.7+rng.randf_range(-0.44,0.44)
			var dir:=Vector3(cos(angle),0.0,sin(angle))
			var reach:=h*lerpf(0.36,0.13,u)*rng.randf_range(0.75,1.27)
			var to:=start+dir*reach+Vector3.UP*rng.randf_range(0.03,0.48)
			verge.piece(sticks,start,to,h*0.0032)
			var heart:=start.lerp(to,0.77)+Vector3.UP*0.14
			var shape:=Transform3D(Basis(Vector3.UP,angle).scaled(Vector3(reach*1.15,reach*(0.74 if is_broad else 0.57),reach*0.94)),heart)
			if is_broad:
				green.append(shape)
			else:
				pine.append(shape)
	for spot: Vector2 in [Vector2(-3.1,-2.4),Vector2(3.6,-2.4),Vector2(-4.7,-5.1),Vector2(4.8,-7.4),Vector2(3.1,-10.4),Vector2(-8.4,-10.3),Vector2(8.6,-12.0),Vector2(7.8,1.9),Vector2(11.4,5.2),Vector2(10.1,10.1),Vector2(13.2,13.9),Vector2(12.6,25.8)]:
		for i in 6:
			var x := spot.x + signf(spot.x)*rng.randf_range(0.0,2.8)
			var d := spot.y+rng.randf_range(-1.6,1.6)
			var base: Vector3=verge.floor_at(x,d)
			var w:=rng.randf_range(0.41,0.97)
			green.append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3(w,w*0.66,w*0.82)),base+Vector3.UP*w*0.39))
			if i<2:
				stone.append(Transform3D(Basis.from_euler(Vector3(0.18,d*0.66,0.12)).scaled(Vector3(w*0.77,w*0.43,w*0.68)),base-Vector3.UP*0.06))
	# Paired granite outcrop is a recognizable opening landmark, off the footing lane.
	for item: Vector3 in [Vector3(-3.3,-5.65,1.25),Vector3(-4.42,-6.55,0.94),Vector3(-4.94,-5.25,0.63),Vector3(7.2,2.8,0.85),Vector3(9.36,3.44,0.63)]:
		var at: Vector3=verge.floor_at(item.x,item.y)
		stone.append(Transform3D(Basis.from_euler(Vector3(0.16,item.y*0.64,0.21)).scaled(Vector3(item.z,item.z*0.65,item.z*0.89)),at-Vector3.UP*0.2))
	if deciduous!=null:
		verge.batch("UphillLeafClusters",green,Leaves.cluster(9491,true),deciduous,46.0,true)
	if needles!=null:
		verge.batch("UphillPineClusters",pine,Leaves.cluster(7792,false),needles,46.0,true)
	verge.batch("UphillTrunks",wood,verge.tube(0.58,8),verge.bark(),52.0,true)
	verge.batch("UphillBranches",sticks,verge.tube(0.54,5),verge.material("4d4135"),39.0,false)
	if course.outcrop_mesh!=null:
		verge.batch("UphillEmbeddedGranite",stone,course.outcrop_mesh,course.outcrop_material,42.0,true)
	verge.set_meta("uphill_copse_trees",stands.size())
	verge.set_meta("uphill_copse_crowns",green.size()+pine.size())
	verge.set_meta("uphill_copse_rocks",stone.size())
	preload("res://visual/trail_sparrow.gd").compose(verge,course)