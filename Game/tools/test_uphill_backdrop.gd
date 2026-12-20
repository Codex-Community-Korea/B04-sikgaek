extends SceneTree
## Uphill backdrop must read as trail, but must not mint any playable treads.
const Course = preload("res://route.gd")

func _initialize() -> void:
	call_deferred("_test")

func _test() -> void:
	var scene = load("res://player/trail/MountainTrail.tscn").instantiate()
	root.add_child(scene)
	for tick in 5:
		await physics_frame
	var verge = scene.get_node("Trailside")
	var approach = verge.get_node("UphillApproach")
	var farthest := 0.0
	var route_hits := 0
	var rejected := 0
	var props := 0
	for child in approach.get_children():
		if not child is MeshInstance3D:
			continue
		props+=1
		farthest = maxf(farthest,child.position.z)
		# Some front train stones deliberately meet the edge of the playable route.
		if child.position.z<1.1:
			continue
		var p: Vector3 = child.global_position+Vector3.UP*1.2
		var hit: Dictionary = scene.path.pick(p,Vector3.DOWN)
		if not hit.is_empty():
			route_hits+=1
		var boot: Dictionary = scene.player.terrain(p,Vector3.DOWN)
		if not boot.get("supported",false):
			rejected+=1
	var rope_chunks = verge.find_children("ApproachRope_*","MultiMeshInstance3D",false,false)
	var original_posts: int = verge.rail_post_count
	var centers = scene.path.start
	var first_id: int = scene.path.steps.front()
	var p: Vector3 = scene.path.top_at(scene.path.stones[first_id],scene.path.stones[first_id].point)
	var first: Dictionary = scene.path.pick(p+Vector3.UP*0.6,Vector3.DOWN)
	var legal: bool = scene.player.contact(first).get("supported",false)
	var good := props>=65 and farthest>=15.8 and route_hits==0 and rejected>=60
	good = good and original_posts==204 and centers.size()==2 and legal and rope_chunks.size()>0
	good = good and approach.find_children("*","CollisionObject3D",true,false).is_empty()
	print("UPHILL props=",props," m=",farthest," unselectable tests=",rejected," wrong route hits=",route_hits,
		" original posts=",original_posts," first landing=",legal," rope chunks=",rope_chunks.size())
	if not good:
		push_error("Uphill scenery regressed contact or continuity.")
	quit(0 if good else 1)
