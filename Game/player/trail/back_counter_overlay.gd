extends Control

# Show the actual physical key only while a rear view needs counter-steer.
# Side of arrow is camera projection; key identity stays in player space.
var world: Node
var letter := ""
var hint_letters := "--caption-hazards" in OS.get_cmdline_user_args()
var screen_direction := Vector2.ZERO
var badge_position := Vector2.ZERO
var feedback_state := 0
var strength := 0.0
var font := SystemFont.new()

func setup(scene: Node):
	world = scene
	name = "BackViewCounter"
	# Keep the correction above the render-only rear observer.
	z_index = 12
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	font.font_names = PackedStringArray(["Malgun Gothic","Noto Sans CJK KR"])
	font.font_weight = 700
	hide()

func clear():
	letter = ""
	hide()

func _process(_delta: float):
	if not is_instance_valid(world):
		return
	var p = world.player
	var active: Camera3D = get_viewport().get_camera_3d()
	var back: Camera3D = world.get_node("Rear")
	# A small PiP is not the player's view. Manual V still works with P off.
	var behind: bool = active==back or (
		active==world.cinematic and (
			world.rear_selected or (world.automatic_rear and world.camera_blend>=0.72)
		)
	)
	if not behind or not p.initialized or p.looking or p.stumble or p.complete or world.tour.active or world.intro>0.0:
		clear()
		return
	# The run's one-shot A/D HUD owns both skid and gust instructions.
	# Do not fall back to a differently styled arrow after a key was seen.
	var lesson = world.get("opening_tutorial")
	if lesson!=null and lesson.has_method("owns_balance_guidance") and lesson.owns_balance_guidance():
		clear()
		return
	var drift: float = signf(p.skid)
	if drift==0.0 and p.holding and absf(p.wind_pressure)>0.27 and absf(p.sway)>0.17:
		# With both boots planted the gust does not push the balance input.
		drift=signf(p.sway)
	if drift==0.0:
		clear()
		return
	var correct_side := -drift
	letter = "A" if correct_side<0.0 else "D"
	var held: int = int(p.right)-int(p.left)
	feedback_state = 0 if held==0 else (1 if signf(held)==correct_side else -1)
	strength = smoothstep(0.25,0.95,absf(p.sway))
	var shoulder: Vector3 = p.pelvis+Vector3.UP*0.67
	var world_correction: Vector3 = p.facing.x*correct_side
	if active.is_position_behind(shoulder):
		clear()
		return
	var origin := active.unproject_position(shoulder)
	var right := active.unproject_position(shoulder+world_correction*0.68)
	var projected := right-origin
	if projected.length()<4.0:
		projected=Vector2(world_correction.dot(active.global_basis.x),-world_correction.dot(active.global_basis.y))
	if projected.length_squared()<0.0004:
		clear()
		return
	screen_direction=projected.normalized()
	var extent := get_viewport_rect().size
	var spacing := clampf(extent.x*0.115,68.0,130.0)
	badge_position=origin+screen_direction*spacing
	badge_position.x=clampf(badge_position.x,69.0,maxf(69.0,extent.x-69.0))
	badge_position.y=clampf(badge_position.y,113.0,maxf(113.0,extent.y*0.73))
	show()
	queue_redraw()

func _draw():
	if letter.is_empty():
		return
	var toward := screen_direction
	var cross := Vector2(-toward.y,toward.x)
	var badge := badge_position
	var ink := Color("faf0bd")
	if feedback_state==1:
		ink=Color("c7ffe8")
	elif feedback_state<0:
		ink=Color("ff953f")
	var dark := Color(0.035,0.052,0.06,0.94)
	var shaft: float = lerpf(24.0,39.0,strength) if feedback_state<0 else 29.0
	var arrow_tail := badge+toward*(15.0 if hint_letters else 7.0)
	var arrow_tip := arrow_tail+toward*shaft
	var head_base := arrow_tip-toward*14.0
	draw_line(arrow_tail,head_base,dark,10.0,true)
	draw_line(arrow_tail,head_base,ink,5.0,true)
	draw_colored_polygon(PackedVector2Array([arrow_tip+toward*3.0,head_base+cross*12.5,head_base-cross*12.5]),dark)
	draw_colored_polygon(PackedVector2Array([arrow_tip,head_base+cross*8.0,head_base-cross*8.0]),ink)
	if hint_letters:
		draw_circle(badge,17.0,dark,true,-1.0,true)
		draw_arc(badge,16.5,0.0,TAU,40,ink,1.5,true)
		draw_string(font,badge+Vector2(-6.0,6.0),letter,HORIZONTAL_ALIGNMENT_LEFT,-1.0,17,ink)
	else:
		# An open pair of crossbars reads as a direction, not an unsolicited key prompt.
		for i in 2:
			var brace := badge-toward*(float(i)*7.0)
			draw_line(brace+cross*6.0,brace-cross*6.0,dark,6.0,true)
			draw_line(brace+cross*5.0,brace-cross*5.0,ink,2.5,true)
