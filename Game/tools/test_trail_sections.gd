extends SceneTree
## Actual visible mesh and boot contact regression for the two new trail sections.
const Course = preload("res://route.gd")

func _initialize() -> void:
	call_deferred("_test")

func _test() -> void:
	var scene = load("res://player/trail/MountainTrail.tscn").instantiate()
	root.add_child(scene)
	await physics_frame
	var course = scene.path
	var player = scene.player
	var rails = scene.get_node("Trailside")
	var narrow := 0
	var stairs := 0
	var hidden := 0
	var half := 0
	var under := 0
	var checked := false
	var ok := true
	for id in course.stones.size():
		var rock = course.stones[id]
		if not rock.active:
			hidden+=1
			ok = ok and not rock.node.visible and not rock.shadow.visible
			ok = ok and not course.top_at(rock,rock.point).is_finite()
			continue
		if rock.trail_profile==0:
			continue
		var top: Vector3 = course.top_at(rock,rock.point)
		var above := top+Vector3.UP*0.65
		var hit: Dictionary = course.pick(above,Vector3.DOWN)
		var center: Dictionary = player.contact(hit)
		if hit.get("index",-1)!=id or not center.get("supported",false):
			print("BAD CENTER id=",id," pos=",rock.point," actual=",hit)
			ok = false
		if rock.trail_profile==1:
			narrow+=1
			continue
		stairs+=1
		ok = ok and float(center.get("support_share",0.0))>=0.94 and rock.cut_slope==0.0
		if not checked and rock.point.y>=106.0:
			var good := Vector2.INF
			var bad := Vector2.INF
			var half_ok := true
			var under_ok := true
			for x in range(-22,23):
				for d in range(-18,19):
					var p: Vector2 = rock.point+Vector2(x,d)*0.015
					var ground = course.pick(Course.slope(p)+Vector3.UP*0.42,Vector3.DOWN)
					if ground.get("index",-1)!=id or ground.normal.y<0.79:
						continue
					var contact: Dictionary = player.contact(ground)
					var share: float = contact.get("support_share",-1.0)
					if is_equal_approx(share,0.50):
						if not good.is_finite():
							good=p-rock.point
						half+=1
						half_ok=half_ok and contact.supported
					if share>=0.0 and share<0.50:
						if not bad.is_finite():
							bad=p-rock.point
						under+=1
						under_ok=under_ok and not contact.supported
			print("STAIR ",id," at ",rock.point," half accepts=",half," under-half rejects=",under,
				" sample accepted offset=",good," rejected offset=",bad)
			ok = ok and half_ok and under_ok
			checked=true
	var width: float = rails.rail_offset(course,1.0,24.55)-rails.rail_offset(course,-1.0,24.55)
	print("NARROW stones=",narrow," usable corridor width at 24.55m=",width,
		" STAIRS treads=",stairs," absent shoulder stones=",hidden, " bays=",scene.courtesy.bays.size(),
		" recommended route=",course.steps.size())
	ok = ok and narrow>=4 and stairs>=24 and hidden>0 and half>0 and under>0
	ok = ok and width<1.80 and scene.courtesy.bays.size()==2 and course.steps.size()==211
	if not ok:
		push_error("Trail section regulation failed; see real-route diagnostics.")
	quit(0 if ok else 1)
