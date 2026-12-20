extends Node3D
@export var first_person := false
@onready var sk: Skeleton3D = $Hiker/Rig/Skeleton3D

func _ready():
	$Hiker/Rig/Skeleton3D/Headgear.visible = not first_person
	$Hiker/Rig/Skeleton3D/Shell.visible = not first_person

func aim(id: int, child: int, target: Vector3):
	var pose = sk.get_bone_global_pose(id)
	var axis = sk.get_bone_global_pose(child).origin - pose.origin
	pose.basis = Basis(Quaternion(axis.normalized(),(target-pose.origin).normalized())) * pose.basis
	sk.set_bone_global_pose(id,pose)

# Ankle target and forward knee pole in Skeleton3D coordinates.
func place_leg(side: String, ankle: Vector3, foot_pitch := 0.0, toe_pitch := 0.0):
	var a = sk.find_bone("Thigh_"+side)
	var b = sk.find_bone("Shin_"+side)
	var c = sk.find_bone("Foot_"+side)
	var d = sk.find_bone("Toe_"+side)
	var hip = sk.get_bone_global_pose(a).origin
	var l = sk.get_bone_rest(b).origin.length()
	var r = sk.get_bone_rest(c).origin.length()
	var span = ankle-hip
	var dist = clampf(span.length(),absf(l-r)+0.001,l+r-0.0001)
	var axis = span.normalized() if span.length()>0.0001 else Vector3.DOWN
	var pole = Vector3.BACK.slide(axis)
	if pole.length_squared()<0.0001: pole=Vector3.UP.slide(axis)
	var along = (dist*dist+l*l-r*r)/(2.0*dist)
	var knee = hip+axis*along+pole.normalized()*sqrt(maxf(0.0,l*l-along*along))
	aim(a,b,knee)
	aim(b,c,hip+axis*dist)
	var foot = sk.get_bone_global_pose(c)
	foot.basis = Basis(Vector3.RIGHT,foot_pitch)*sk.get_bone_global_rest(c).basis
	sk.set_bone_global_pose(c,foot)
	var toe = sk.get_bone_global_pose(d)
	toe.basis = Basis(Vector3.RIGHT,foot_pitch+toe_pitch)*sk.get_bone_global_rest(d).basis
	sk.set_bone_global_pose(d,toe)
	return foot.origin.distance_to(ankle)

