extends Node3D
const KIT = preload("res://assets/granite_v4/kit.gd")
var kit = KIT.new()

func _ready():
	var course = $Route.path
	for i in course.stones.size():
		var s = course.stones[i]
		var view = kit.make_stone(i, s.kind, s.half_size*2, s.yaw)
		view.position += course.top_at(s, s.point)
		# Preserve the original node's transform and movement in this preview.
		view.transform = s.node.transform.affine_inverse() * view.transform
		s.node.layers = 0
		s.node.add_child(view)
