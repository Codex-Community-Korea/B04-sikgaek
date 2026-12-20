extends SceneTree
## Run from the Game directory: Godot --headless --path . -s res://tools/test_rail_fit.gd

func _initialize() -> void:
	call_deferred("_test")

func _test() -> void:
	var scene = load("res://player/trail/MountainTrail.tscn").instantiate()
	root.add_child(scene)
	await physics_frame
	var rails = scene.get_node("Trailside")
	var course = scene.path
	var half_widths := PackedFloat32Array()
	var heights := PackedFloat32Array()
	var closest := INF
	var smallest_burial := INF
	var insufficient_bays := 0
	for i in rails.posts.size():
		var post: Transform3D = rails.posts[i]
		var tie: Transform3D = rails.cuffs[i]
		var d := -post.origin.z
		var center: float = rails.Course.center(d)
		var shoulder := post.origin.x-center
		half_widths.append(absf(shoulder))
		var ground: Vector3 = rails.ground_surface(shoulder,d)
		smallest_burial=minf(smallest_burial,ground.y-(post.origin.y-post.basis.y.y*0.5))
		heights.append(tie.origin.y-0.0015-rails.rail_tread_height(course,d))
	# Test actual built rope segments, including points between render vertices.
	var nearest_height := INF
	for rope: Transform3D in rails.ropes:
		for fraction: float in [-0.5,0.0,0.5]:
			var pos: Vector3 = rope.origin+rope.basis.y*fraction
			var d := -pos.z
			var side: float = signf(pos.x-rails.Course.center(d))
			var edge: float = rails.rail_boundary_at(course,side,d,0.0)
			if is_finite(edge):
				closest=minf(closest,pos.x*side-edge-rope.basis.x.length())
			if fraction==0.0:
				nearest_height=minf(nearest_height,pos.y-rails.rail_tread_height(course,d))
	for bay: Dictionary in scene.courtesy.bays:
		var d: float = bay.meters
		var p: Vector3 = bay.position
		var outward: float = bay.side
		var shoulder: float = rails.rail_offset(course,outward,d)
		var margin: float = outward*(rails.Course.center(d)+shoulder-p.x)
		print("BAY ",d," rail-to-foothold=",margin)
		if margin<0.30:
			insufficient_bays+=1
	half_widths.sort()
	heights.sort()
	var median_half_width := half_widths[half_widths.size()/2]
	var min_height := heights[0]
	for d: float in [0.0,1.7,19.6,29.8,53.8,70.1,97.0,115.0]:
		print("SECTION ",d," bank offsets=",Vector2(rails.rail_offset(course,-1.0,d),rails.rail_offset(course,1.0,d)))
	var max_height := heights[-1]
	print("RAIL posts=",rails.posts.size()," spans L/R=",rails.rail_left_links,"/",rails.rail_right_links,
		" gaps=",rails.rail_gaps," median half-width=",median_half_width,
		" tie-height min/max=",min_height,"/",max_height," min sag height=",nearest_height,
		" min tread clearance=",closest," min post burial=",smallest_burial,
		" decorative collisions=",rails.find_children("*","CollisionObject3D",true,false).size())
	var good: bool = rails.rail_left_links==rails.rail_right_links and rails.rail_left_links>90 and rails.rail_gaps==0
	good = good and median_half_width<1.75 and min_height>=0.92 and max_height<=0.98 and nearest_height>=0.65
	good = good and closest>=0.075 and smallest_burial>=0.17 and scene.courtesy.bays.size()==2 and insufficient_bays==0
	good = good and rails.find_children("*","CollisionObject3D",true,false).is_empty()
	if not good:
		push_error("RAIL FIT regression: check measurements above.")
	quit(0 if good else 1)
