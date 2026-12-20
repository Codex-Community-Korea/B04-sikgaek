extends Control

const WALK_STEPS := 4
const BALANCE_KEYS := ["A","D"]
const GOLD := Color("ffcf80")
const CREAM := Color("fff9ea")
var trail
var walker
var font: Font
var box := StyleBoxFlat.new()
var mouse := StyleBoxFlat.new()
var keycap := StyleBoxFlat.new()
var retired := false
var staged := false
var balance_seen := {"A":false,"D":false}
var balance_episode := ""
var balance_episode_allowed := false
var prompt := ""

func setup(scene, hud_font: Font):
	trail = scene
	walker = trail.player
	font = hud_font
	# RearMonitor expands into an opaque sibling in this HUD canvas.
	z_index = 12
	resized.connect(queue_redraw)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.bg_color = Color("10272999")
	box.border_color = Color("fff4dada")
	box.set_border_width_all(2)
	box.set_corner_radius_all(10)
	box.shadow_color = Color("09111055")
	box.shadow_size = 5
	mouse.bg_color = Color.TRANSPARENT
	mouse.border_color = CREAM
	mouse.set_border_width_all(2)
	mouse.set_corner_radius_all(11)
	keycap.set_corner_radius_all(6)
	trail.restart_requested.connect(reset_prompts)

func walking() -> bool:
	return not retired and not staged and walker.steps<WALK_STEPS

func counter_key(skid: float) -> String:
	return "A" if skid>0 else "D"

func reset_prompts() -> void:
	staged = false
	balance_seen = {"A":false,"D":false}
	balance_episode = ""
	balance_episode_allowed = false

func owns_balance_guidance() -> bool:
	return true

func balance_key_now() -> String:
	if not walker.initialized or walker.complete or walker.stumble or walker.return_time>0:
		return ""
	# Ground cuts and a real shoulder shove deliberately share walker.skid.
	if walker.skid!=0.0:
		return counter_key(walker.skid)
	# A planted gust penalty uses its stored correction sign even if the
	# gust itself has already moved on. Ordinary ambience has no instruction.
	if walker.wind_falter_time>0.005 and walker.wind_falter_sign!=0.0:
		return counter_key(walker.wind_falter_sign)
	if walker.wind_counter_required and absf(walker.wind_pressure)>=0.76:
		return counter_key(walker.wind_pressure)
	if walker.holding and absf(walker.wind_pressure)>0.27 and absf(walker.sway)>0.17:
		return counter_key(walker.sway)
	return ""

func current_key() -> String:
	if not walker.initialized or walker.complete or walker.stumble or walker.return_time>0:
		return ""
	if trail.tour.active or walker.looking or trail.intro>0:
		return ""
	var key := balance_key_now()
	if not key.is_empty():
		if key==balance_episode:
			return key if balance_episode_allowed else ""
		return "" if balance_seen.get(key,false) else key
	if retired:
		return ""
	if trail.distance_m>3.5 or not walking() or walker.phase!=walker.Phase.READY:
		return ""
	var foot: int = walker.preview_foot()
	if foot<0:
		foot = walker.moving if walker.holding else walker.next
	return "Q" if foot==0 else "E"

func _process(_delta):
	# The team's first-play aid steps out after an actual fall.
	if walker.stumble:
		retired = true
	var current_episode := balance_key_now()
	if current_episode!=balance_episode:
		balance_episode = current_episode
		balance_episode_allowed = not current_episode.is_empty() and not balance_seen.get(current_episode,false)
	var key := current_key()
	# Walking follows the projected foothold even while the same key stays selected.
	if prompt!=key or key in ["Q","E"]:
		prompt = key
		queue_redraw()

func draw_walk_prompt(unit: float):
	var camera := get_viewport().get_camera_3d()
	if not camera or camera.is_position_behind(walker.cursor_world):
		return
	var at := camera.unproject_position(walker.cursor_world)
	var valid: bool = walker.preview_legal()
	var direction := 1 if at.y>size.y*0.48 else -1
	var center := at-Vector2(0,direction*78*unit)
	center.x = clampf(center.x,70*unit,size.x-70*unit)
	draw_set_transform(center.round(),0,Vector2.ONE*unit)
	var edge := direction*29
	var tip := clampf((at.x-center.x)/unit,-48,48)
	draw_colored_polygon(PackedVector2Array([Vector2(tip-7,edge),Vector2(tip+7,edge),Vector2(tip,edge+direction*7)]),CREAM)
	draw_style_box(box,Rect2(-61,-29,122,58))
	draw_style_box(mouse,Rect2(-45,-17,23,34))
	draw_line(Vector2(-33.5,-11),Vector2(-33.5,-4),GOLD,3,true)
	draw_polyline(PackedVector2Array([Vector2(-8,-6),Vector2(-2,0),Vector2(-8,6)]),GOLD,2.5,true)
	keycap.bg_color = GOLD if walker.holding and valid else (CREAM if valid else Color("fff9ea88"))
	draw_style_box(keycap,Rect2(10,-20,40,40))
	var baseline := (font.get_ascent(27)-font.get_descent(27))*0.5
	draw_string(font,Vector2(10,baseline),prompt,HORIZONTAL_ALIGNMENT_CENTER,40,27,Color("102729"))
	if not valid and not walker.preview_too_far():
		var label_pos := Vector2(-90,-41 if direction>0 else 56)
		var message := "가까운 돌을 조준하세요" if walker.preview_too_far() else "돌 위로 이동"
		draw_string_outline(font,label_pos,message,HORIZONTAL_ALIGNMENT_CENTER,180,17,5,Color("091110cc"))
		draw_string(font,label_pos,message,HORIZONTAL_ALIGNMENT_CENTER,180,17,CREAM)

func _draw():
	if prompt.is_empty():
		return
	var unit := clampf(minf(size.x/1280.0,size.y/720.0),0.73,2.03)
	if prompt not in BALANCE_KEYS:
		draw_walk_prompt(unit)
		return
	# Saturate the per-run ledger when drawn, not when the player succeeds
	# or a hidden camera/tour briefly reports an actionable skid.
	balance_seen[prompt] = true
	# Counter-steer is a physical key in the walker's frame. One tutorial
	# badge takes focus; the ordinary rear overlay resumes after onboarding.
	var direction := -1 if prompt=="A" else 1
	var center := size*0.5+Vector2(direction*size.x*0.25,-68*unit)
	draw_set_transform(center.round(),0,Vector2.ONE*unit)
	draw_style_box(box,Rect2(-42,-42,84,84))
	var baseline := (font.get_ascent(46)-font.get_descent(46))*0.5
	draw_string(font,Vector2(-42,baseline),prompt,HORIZONTAL_ALIGNMENT_CENTER,84,46,CREAM)
	var arrow := PackedVector2Array()
	for v: Vector2 in [Vector2(-48,-6),Vector2(13,-6),Vector2(13,-21),Vector2(48,0),Vector2(13,21),Vector2(13,6),Vector2(-48,6)]:
		arrow.append(Vector2(v.x*direction,v.y+78))
	draw_colored_polygon(arrow,GOLD)
