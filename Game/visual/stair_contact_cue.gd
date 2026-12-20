extends RefCounted
## Per-tread answer for the preview; does not decide whether a step is legal.

static func overhang(route, hit: Dictionary) -> bool:
	var id: int=hit.get("index",-1)
	if id<0 or id>=route.stones.size() or route.stones[id].trail_profile!=2:
		return false
	var fraction: float=hit.get("support_share",-1.0)
	var face: Vector3=hit.get("face_normal",Vector3.ZERO)
	return fraction>=0.0 and fraction<0.5 and face.y>0.79 and not hit.get("supported",false)

static func render(layer: Control,camera: Camera3D,route,hit: Dictionary,at: Vector2) -> bool:
	if not overhang(route,hit):
		return false
	var stair=route.stones[hit.index]
	var solid: Vector3=route.top_at(stair,stair.point)
	if not solid.is_finite() or camera.is_position_behind(solid):
		return false
	var correction := camera.unproject_position(solid)-at
	if correction.length_squared()<4.0:
		return false
	var along := correction.normalized()
	var across := along.orthogonal()
	# A broken sole outline hangs over the edge. Its intact chalk segment faces
	# the same tread's center, distinguishing overhang from a too-distant target.
	var unit := clampf(layer.get_viewport_rect().size.y/540.0,0.74,1.25)
	var near := at+along*7.0*unit
	var far := at-along*8.2*unit
	var a := near+across*5.0*unit
	var b := near-across*5.0*unit
	var dark := Color(0.075,0.044,0.031,0.88)
	var chalk := Color(1.0,0.93,0.78,0.90)
	var amber := Color(1.0,0.58,0.31,0.88)
	layer.draw_polyline(PackedVector2Array([a-along*3.1*unit,a,b,b-along*3.1*unit]),dark,4.3*unit,true)
	layer.draw_polyline(PackedVector2Array([a-along*3.1*unit,a,b,b-along*3.1*unit]),chalk,1.8*unit,true)
	for notch: float in [-1.0,0.0,1.0]:
		var spot := far+across*notch*4.1*unit
		var from := spot-along*absf(notch)*1.9*unit-across*1.0*unit
		var to := from+across*2.0*unit
		layer.draw_line(from,to,dark,3.7*unit,true)
		layer.draw_line(from,to,amber,1.8*unit,true)
	return true
