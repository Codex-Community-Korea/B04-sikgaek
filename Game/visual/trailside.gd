extends Node3D

const Course = preload("res://route.gd")
const FERN_PATH := "res://visual/trailside_assets/fern.gltf"
const BARK_PATH := "res://visual/trailside_assets/pine_bark_1k.jpg"
const BARK_NORMAL_PATH := "res://visual/trailside_assets/pine_bark_normal_1k.jpg"
var rng := RandomNumberGenerator.new()
var trunks: Array[Transform3D] = []
var branches: Array[Transform3D] = []
var posts: Array[Transform3D] = []
var ropes: Array[Transform3D] = []
var cuffs: Array[Transform3D] = []
var leaves: Array[Transform3D] = []
var mass: Array[Transform3D] = []
var broad_mass: Array[Transform3D] = []
var fern_groups: Array = [[],[],[],[]]
var trees := 0
var rail_post_count := 0
var rail_links := 0
var rail_gaps := 0
var rail_left_links := 0
var rail_right_links := 0
var rail_min_clearance := INF
var root_wood: Array[Transform3D] = []
var litter: Array[Transform3D] = []

static func shoulder_offset(x: float, d: float) -> float:
	var width := absf(x)
	var grow := smoothstep(2.60,7.6,width)
	var side := signf(x)
	var opening := smoothstep(14.0,18.6,d)*(1.0-smoothstep(23.5,29.0,d))
	var fold := sin(d*0.283+x*0.39)*0.40+cos(x*0.73-d*0.33)*0.27+sin(d*0.67+x*0.48)*0.14+sin(d*0.19)*smoothstep(4.0,22.0,width)*0.9
	var lee := smoothstep(0.0,2.4,d)*(1.0-smoothstep(11.0,17.5,d))
	var side_cut := 0.56+lee*1.0 if side<0.0 else -0.30-opening*0.72
	return grow*(side_cut+fold)-smoothstep(11.0,46.0,width)*(4.1+3.2*opening)

static func ground_surface(x: float,d: float) -> Vector3:
	return Course.slope(Vector2(Course.center(d)+x,d))+Vector3.UP*(shoulder_offset(x,d)-Course.BED_DEPTH)


func floor_at(x: float, distance: float) -> Vector3:
	return ground_surface(x,distance)

func piece(group: Array[Transform3D], a: Vector3,b: Vector3,r: float):
	var axis := b-a
	var y := axis.normalized()
	var guide := Vector3.BACK if absf(y.z)<0.90 else Vector3.RIGHT
	var x := y.cross(guide).normalized()
	group.append(Transform3D(Basis(x*r,axis,x.cross(y)*r),(a+b)*0.5))

func tube(taper: float,n: int) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius=taper
	m.bottom_radius=1.0
	m.height=1.0
	m.radial_segments=n
	m.rings=0
	return m

func material(color: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color=Color(color)
	m.roughness=0.96
	return m

func bark() -> StandardMaterial3D:
	var m := material("b6a594")
	# These assets are cosmetic. A pending editor import must not prevent play.
	if ResourceLoader.exists(BARK_PATH,"Texture2D"):
		m.albedo_texture=ResourceLoader.load(BARK_PATH,"Texture2D") as Texture2D
	if ResourceLoader.exists(BARK_NORMAL_PATH,"Texture2D"):
		m.normal_texture=ResourceLoader.load(BARK_NORMAL_PATH,"Texture2D") as Texture2D
		m.normal_enabled=m.normal_texture!=null
	m.normal_scale=0.49
	m.uv1_scale=Vector3(1.0,2.25,1.0)
	return m

func tree(at: Vector3, h: float, broad: bool = false):
	trees+=1
	var tip := at+Vector3(rng.randf_range(-0.42,0.42),h,rng.randf_range(-0.38,0.38))
	var shoulder := at.lerp(tip,0.57)
	piece(trunks,at-Vector3.UP*0.17,shoulder,h*0.027)
	piece(trunks,shoulder,tip,h*0.014)
	var a := rng.randf()*TAU
	for tier in range(5):
		var ht := lerpf(0.37,0.85 if broad else 0.92,tier/4.0)
		var trunk := at.lerp(tip,ht)
		for spoke in range(3):
			var angle := a+tier*2.4+spoke*TAU/3.0+rng.randf_range(-0.29,0.29)
			var radial := Vector3(cos(angle),0.0,sin(angle))
			var reach := h*lerpf(0.40 if broad else 0.36,0.20 if broad else 0.13,ht)*rng.randf_range(0.65,1.18)
			var end := trunk+radial*reach+Vector3.UP*rng.randf_range(-0.06,0.19)
			piece(branches,trunk,end,h*0.0042*(1.15-ht))
			var branch_center := trunk.lerp(end,0.73)
			leaves.append(Transform3D(Basis(Vector3.UP,-angle).scaled(Vector3(reach*0.94,reach*0.45,reach*0.73)),branch_center))
			if broad and tier>0:
				var join := branch_center.lerp(end,0.46)+Vector3.UP*0.20
				broad_mass.append(Transform3D(Basis(Vector3.UP,-angle).scaled(Vector3(reach*0.73,reach*0.57,reach*0.61)),join))
			if (tier+spoke)%3!=1:
				mass.append(Transform3D(Basis(Vector3.UP,-angle).scaled(Vector3(reach*0.59,reach*0.21,reach*0.43)),branch_center))
	leaves.append(Transform3D(Basis.from_scale(Vector3(h,h,h)*0.083),tip-Vector3.UP*h*0.014))

func crown() -> ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 134:
		var x:=rng.randf_range(-0.9,0.9)
		var center := Vector3(x,rng.randf_range(-0.60,0.61),rng.randf_range(-0.63,0.63)*(1.0-absf(x)*0.57))
		var heading:=rng.randf()*TAU
		var aim:=Vector3(cos(heading),rng.randf_range(-0.63,0.55),sin(heading))
		var across:=Vector3(-aim.z*0.78,rng.randf_range(-0.92,0.92),aim.x*0.78)
		var long:=rng.randf_range(0.085,0.19)
		var wide:=rng.randf_range(0.033,0.072)
		var col:=Color("22392b").lerp(Color("536a3c"),pow(rng.randf(),1.68))
		var bend := center+Vector3.UP*wide*0.46
		var tip := center+long*aim+across*wide*0.17
		var low := center-long*aim
		var points: Array[Vector3] = [low,center+across*wide,bend,bend,center+across*wide,tip,low,bend,center-across*wide,bend,tip,center-across*wide]
		for p in points:
			st.set_color(col)
			st.set_normal((Vector3.UP+aim*0.44).normalized())
			st.add_vertex(p)
	return st.commit()

func leaf_plume() -> ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 540:
		var normal:=Vector3(rng.randf_range(-1.0,1.0),rng.randf_range(-1.0,1.0),rng.randf_range(-1.0,1.0)).normalized()
		var center:=normal*rng.randf_range(0.36,0.96)
		center*=Vector3(1.0,0.73,0.81)
		var axis:=normal.cross(Vector3.UP if absf(normal.y)<0.91 else Vector3.RIGHT).normalized()
		var second:=normal.cross(axis)
		var a:=axis*rng.randf_range(0.08,0.18)
		var b:=second*rng.randf_range(0.07,0.16)
		var color:=Color("133920").lerp(Color("658444"),pow(rng.randf(),1.8))
		var bend:=normal*0.047
		var shape: Array[Vector3]=[-a,b,bend,b,a,bend,a,-b,bend,-b,-a,bend]
		for v in shape:
			st.set_color(color)
			st.set_normal(normal)
			st.add_vertex(center+v)
	return st.commit()

func batch(id: String,transforms: Array,shape: Mesh,mat: Material,visibility: float,shadow: bool):
	var cells := {}
	for t: Transform3D in transforms:
		var k := floori(-t.origin.z/12.0)
		if not cells.has(k):
			cells[k]=[]
		cells[k].append(t)
	for k in cells:
		var items: Array = cells[k]
		var node := MultiMeshInstance3D.new()
		node.name=id+"_"+str(k)
		node.position=Vector3(0,items[0].origin.y,-k*12.0-6.0)
		var instances := MultiMesh.new()
		instances.transform_format=MultiMesh.TRANSFORM_3D
		instances.mesh=shape
		instances.instance_count=items.size()
		for i in items.size():
			var t: Transform3D = items[i]
			t.origin-=node.position
			instances.set_instance_transform(i,t)
		node.multimesh=instances
		node.material_override=mat
		node.visibility_range_end=visibility
		node.visibility_range_end_margin=4.0
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)

# Keep rope at waist height above the tread, not above the lower forest bed.
const RAIL_WAIST := 0.95
const RAIL_CLEARANCE := 0.155
const RAIL_HALF_WIDTH := 1.00
const RAIL_SAG := 0.045

func rail_boundary_at(course, side: float, d: float, limit: float) -> float:
	var result := -INF
	for stone in course.stones:
		if not stone.active or absf(d-float(stone.point.y))>limit+1.27:
			continue
		for i in stone.boundary.size():
			var a: Vector2 = stone.point+stone.boundary[i-1]
			var b: Vector2 = stone.point+stone.boundary[i]
			# Extreme footprint x within this longitudinal slice, not the stone's
			# bounding radius (which is especially misleading for tall outcrops).
			if absf(a.y-d)<=limit:
				result=maxf(result,side*a.x)
			if (a.y>b.y and a.y>=d-limit and b.y<=d+limit) or (b.y>a.y and b.y>=d-limit and a.y<=d+limit):
				var lo := clampf(d-limit,minf(a.y,b.y),maxf(a.y,b.y))
				var hi := clampf(d+limit,minf(a.y,b.y),maxf(a.y,b.y))
				result=maxf(result,side*lerpf(a.x,b.x,(lo-a.y)/(b.y-a.y)))
				result=maxf(result,side*lerpf(a.x,b.x,(hi-a.y)/(b.y-a.y)))
	return result

func rail_offset(course, side: float, d: float) -> float:
	# Widen the paired guide ropes only where the two real passing bays need it.
	var bay := 0.26*(1.0-smoothstep(0.65,2.1,absf(d-26.71))) + 0.26*(1.0-smoothstep(0.65,2.1,absf(d-56.97)))
	var center := Course.center(d)
	var projected := rail_boundary_at(course,side,d,0.37)-side*center
	var pinch := smoothstep(Course.NARROW_START-0.65,Course.NARROW_START+0.45,d)*(1.0-smoothstep(Course.NARROW_END-0.32,Course.NARROW_END+0.64,d))
	var stairs := smoothstep(Course.STAIRS-0.55,Course.STAIRS+0.6,d)*(1.0-smoothstep(Course.STAIRS_END-0.4,Course.STAIRS_END+0.65,d))
	var corridor := lerpf(RAIL_HALF_WIDTH,0.61,maxf(pinch,stairs))
	return side*maxf(corridor+bay,projected+RAIL_CLEARANCE)

func rail_tread_height(course, d: float) -> float:
	var closest := INF
	var y := Course.height(d)+0.12
	for id in course.steps:
		var stone = course.stones[id]
		var delta := absf(d-float(stone.point.y))
		if delta>closest:
			continue
		var top: Vector3 = course.top_at(stone,stone.point)
		if not top.is_finite():
			continue
		closest=delta
		y=top.y+Course.height(d)-Course.height(stone.point.y)
		if delta<0.04:
			break
	return y

func railing(course):
	var d0 := -0.82
	var d1 := Course.FINISH+0.66
	var nposts := ceili((d1-d0)/1.18)+1
	for side: float in [-1.0,1.0]:
		var last := Vector3.INF
		var last_d := d0
		for i in nposts:
			var d := lerpf(d0,d1,float(i)/float(nposts-1))
			var base:=floor_at(rail_offset(course,side,d),d)
			var terminal := i==0 or i==nposts-1
			var tie := Vector3(base.x,rail_tread_height(course,d)+RAIL_WAIST,base.z)
			var cap := tie+Vector3.UP*(0.115 if terminal else 0.085)
			piece(posts,base-Vector3.UP*0.20,cap,0.066 if terminal else 0.050)
			rail_post_count+=1
			piece(cuffs,tie-Vector3.UP*0.023,tie+Vector3.UP*0.023,0.072 if terminal else 0.056)
			if last.is_finite():
				if last.distance_to(tie)>2.2:
					rail_gaps+=1
				rail_links+=1
				if side<0.0:
					rail_left_links+=1
				else:
					rail_right_links+=1
				var prev := last
				for j in range(1,7):
					var u:=j/6.0
					var sample_d:=lerpf(last_d,d,u)
					var next:=last.lerp(tie,u)-Vector3.UP*(RAIL_SAG*4.0*u*(1.0-u))
					var boundary := rail_boundary_at(course,side,sample_d,0.09)
					if is_finite(boundary):
						# At tight bends take the safe outer arc, never cross a tread.
						if j<6 and side*next.x<boundary+0.115:
							next.x=side*(boundary+0.115)
						rail_min_clearance=minf(rail_min_clearance,side*next.x-boundary)
					piece(ropes,prev,next,0.012)
					prev=next
			last=tie
			last_d=d

func populate_forest_floor(course, wood: Material):
	rng.seed=1820071
	var rubble: Array[Transform3D] = []
	for side: float in [-1.0,1.0]:
		for i in 40:
			var d := i*3.0+rng.randf_range(-1.35,1.35)
			var opening := side>0 and d>16.0 and d<25.6
			var x := side*rng.randf_range(2.55,5.5)
			var base := floor_at(x,d)
			for j in range(4 if opening else 11):
				var xx := x+side*rng.randf_range(-0.42,1.9)
				var zz := d+rng.randf_range(-0.9,0.9)
				var p := floor_at(xx,zz)
				var k := rng.randf_range(0.19,0.52)
				litter.append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3(k,k*0.12,k*0.73)),p+Vector3.UP*0.04))
				if j<4 and not opening:
					k=rng.randf_range(0.19,0.45)
					fern_groups[(i+j)%4].append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*k),p))
				if j<2:
					k=rng.randf_range(0.18,0.41)
					rubble.append(Transform3D(Basis.from_euler(Vector3(0.18,rng.randf()*TAU,0.28)).scaled(Vector3(k,k*0.45,k*0.91)),p-Vector3.UP*0.045))
			if i%3==0 and not opening:
				for branch in 3:
					var sign_z := -1.0 if branch==1 else 1.0
					var end := floor_at(x+side*rng.randf_range(0.17,0.95),d+sign_z*rng.randf_range(0.3,1.02))
					var knee := base.lerp(end,0.38)+Vector3.UP*rng.randf_range(0.07,0.15)
					piece(root_wood,base+Vector3.UP*0.075,knee,0.04 if branch==0 else 0.026)
					piece(root_wood,knee,end-Vector3.UP*0.018,0.026 if branch==0 else 0.018)
	var bed := material("c6a585")
	bed.vertex_color_use_as_albedo=true
	bed.cull_mode=BaseMaterial3D.CULL_DISABLED
	batch("LitterClumps",litter,crown(),bed,21.0,false)
	batch("RootsAndBranches",root_wood,tube(0.47,6),wood,26.0,true)
	if course.outcrop_mesh!=null:
		batch("EmbeddedEdgeRubble",rubble,course.outcrop_mesh,course.outcrop_material,26.0,true)

func build(course):
	rng.seed=882491
	railing(course)
	for crown_spot: Vector3 in [Vector3(-3.35,2.9,4.6),Vector3(3.9,5.9,4.95),Vector3(-4.2,7.1,4.6),Vector3(4.7,10.7,5.1),Vector3(-4.5,12.6,5.2),Vector3(-4.0,16.8,4.7),Vector3(-5.4,21.7,5.4),Vector3(3.8,27.4,5.2),Vector3(3.9,31.5,5.9)]:
		tree(floor_at(crown_spot.x,crown_spot.y),crown_spot.z,true)
	for side in [-1,1]:
		var distance:=rng.randf_range(0.7,2.8)
		while distance<Course.FINISH:
			if not (distance>16.6 and distance<25.6 and side>0):
				tree(floor_at(side*rng.randf_range(3.0,6.35),distance),rng.randf_range(4.1,7.0))
			if int(distance)%3!=0:
				tree(floor_at(side*rng.randf_range(7.1,12.8),distance+rng.randf_range(-0.5,2.4)),rng.randf_range(4.9,9.0))
			distance+=rng.randf_range(2.7,4.4)
		for j in 82:
			var d:=rng.randf_range(-0.5,23.0 if j<25 else Course.FINISH)
			var p:=floor_at(side*rng.randf_range(2.03,4.2),d)
			var s:=rng.randf_range(0.35,0.74)
			fern_groups[j%4].append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*s),p))
	var wood=bark()
	var hemp:=material("705d48")
	var crown_mat:=material("ffffff")
	crown_mat.vertex_color_use_as_albedo=true
	crown_mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	populate_forest_floor(course,wood)
	place_shoulder_rocks(course)
	batch("Trees",trunks,tube(0.64,8),wood,93.0,true)
	batch("Branches",branches,tube(0.58,5),material("554234"),62.0,false)
	var cards:=preload("res://visual/leaf_cutouts.gd")
	var needles:=cards.material_for("019")
	var broadleaf:=cards.material_for("024")
	if needles != null and broadleaf != null:
		batch("Needles",leaves,cards.cluster(7118,false),needles,76.0,true)
		batch("BroadCanopy",broad_mass,cards.cluster(8197,true),broadleaf,55.0,true)
	else:
		batch("Canopy",leaves,crown(),crown_mat,76.0,true)
		batch("BroadCanopyPlumes",broad_mass,leaf_plume(),crown_mat,49.0,true)
	var core := SphereMesh.new()
	core.radial_segments = 6
	core.rings = 3
	if needles == null or broadleaf == null:
		batch("CanopyCore",mass,core,material("344b2e"),77.0,true)
	batch("Posts",posts,tube(0.85,7),wood,0.0,true)
	batch("Rope",ropes,tube(1.0,5),hemp,0.0,false)
	batch("Ties",cuffs,tube(0.95,7),hemp,0.0,false)
	if ResourceLoader.exists(FERN_PATH,"PackedScene"):
		var model := ResourceLoader.load(FERN_PATH,"PackedScene") as PackedScene
		if model:
			var ferns := model.instantiate()
			var m := ferns.find_children("*","MeshInstance3D",true,false)
			if m.size()>=4:
				for i in 4:
					batch("Ferns"+str(i),fern_groups[i],m[i].mesh,null,30.0,false)
				ferns.free()
				return
			ferns.free()
	var fallback := material("49613b")
	fallback.cull_mode=BaseMaterial3D.CULL_DISABLED
	for i in 4:
		batch("GroundLeaves"+str(i),fern_groups[i],leaf_plume(),fallback,27.0,false)


func place_shoulder_rocks(course):
	if course.outcrop_mesh == null:
		return
	var scatter: Array[Transform3D]=[]
	for entry in [Vector3(-5.45,4.8,1.34),Vector3(-6.1,5.65,0.76),Vector3(4.9,10.4,0.96),Vector3(-5.2,18.2,1.38),Vector3(-6.8,20.4,1.02),Vector3(-5.9,22.0,0.69),Vector3(6.5,26.0,0.88),Vector3(4.8,55.7,1.15),Vector3(-4.9,75.5,1.35)]:
		var at:=floor_at(entry.x,entry.y)-Vector3.UP*0.20
		var rot:=Basis.from_euler(Vector3(0.12*sin(entry.y),entry.y*1.89,0.14*cos(entry.x)))
		scatter.append(Transform3D(rot.scaled(Vector3.ONE*entry.z),at))
	batch("ShoulderGranite",scatter,course.outcrop_mesh,course.outcrop_material,53.0,true)