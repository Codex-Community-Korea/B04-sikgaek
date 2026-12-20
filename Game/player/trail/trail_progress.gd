extends Control

const Course = preload("res://route.gd")
const STOPS = preload("res://player/trail/route_flyover.gd").BOUNDARIES
const INK := Color("102122ed")
const IVORY := Color("fff6e1")
const GOLD := Color("ffca70")
const SKY := Color("a6e0f2")
var meters := 0.0
var section := 0
var viewing := false
var clock := Label.new()

func _ready():
	name = "TrailProgress"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	# Draw only the clock numerals. The route strip below keeps its own style.
	clock.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	clock.add_theme_color_override("font_outline_color",Color("111917dc"))
	clock.add_theme_constant_override("outline_size",3)
	clock.add_theme_color_override("font_shadow_color",Color("0b1317a6"))
	clock.add_theme_constant_override("shadow_offset_x",0)
	clock.add_theme_constant_override("shadow_offset_y",1)
	clock.add_theme_color_override("font_color",IVORY)
	clock.add_theme_font_size_override("font_size",17)
	clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clock.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	clock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clock.size = Vector2(82,34)
	clock.hide()
	add_child(clock)
	get_viewport().size_changed.connect(layout)
	layout()

func layout():
	var viewport_size := get_viewport_rect().size
	var margin := clampf(viewport_size.x*0.018,10,30)
	var width := minf(clampf(viewport_size.x*0.29,236,555),viewport_size.x*0.55)
	offset_left = margin
	offset_right = margin+width
	offset_bottom = -margin
	offset_top = offset_bottom-ceilf(46*icon_scale())
	var k := clampf(minf(viewport_size.x/800.0,viewport_size.y/500.0),0.90,2.1)
	clock.add_theme_font_size_override("font_size",roundi(18.0*k))
	clock.size=Vector2(94.0,36.0)*k
	clock.position = Vector2(0,-8*k-clock.size.y)
	queue_redraw()

func icon_scale() -> float:
	return clampf(size.x/300.0,0.72,1.70)

func show_time(seconds: int):
	clock.visible=seconds>=0 and not viewing
	if clock.visible:
		clock.text = "%02d:%02d" % [int(seconds/60.0),seconds%60]

func update_position(distance: float, preview: bool):
	if distance==meters and preview==viewing:
		return
	meters = distance
	viewing = preview
	section = 0
	for i in range(1,STOPS.size()):
		if meters>=STOPS[i]:
			section = i
	queue_redraw()

func _draw():
	var unit := icon_scale()
	var start := Vector2(16*unit,size.y-7*unit)
	var length := size.x-32*unit
	var end := start+Vector2.RIGHT*length
	var here := start+Vector2.RIGHT*length*meters/Course.FINISH
	var accent := SKY if viewing else GOLD
	draw_line(start,end,INK,5*unit,true)
	draw_line(start,end,Color("efeee1c0"),1.8*unit,true)
	if meters>0:
		draw_line(start,here,accent,3*unit,true)
	for i in STOPS.size():
		var at := start+Vector2.RIGHT*length*float(STOPS[i])/Course.FINISH
		draw_circle(at,4.3*unit,INK,true,-1,true)
		draw_circle(at,2.3*unit,accent if i<=section else IVORY,true,-1,true)
	draw_circle(here,7*unit,INK,true,-1,true)
	draw_circle(here,5.3*unit,accent,true,-1,true)
	draw_circle(here,2.4*unit,INK,true,-1,true)
	for i in STOPS.size():
		var pos := start+Vector2(length*float(STOPS[i])/Course.FINISH,-23*unit)
		draw_set_transform(pos.round(),0,Vector2.ONE*unit)
		var tint := accent if i==section else IVORY
		match i:
			0: rocks(tint)
			1:
				pine(Vector2(6,9),0.75,tint)
				pine(Vector2(-4,9),1.0,tint)
			2: rain(tint)
			3: stairs(tint)
			4: flag(tint)

func silhouette(points: PackedVector2Array, tint: Color):
	points.append(points[0])
	draw_polyline(points,INK,3.5,true)
	points.resize(points.size()-1)
	draw_colored_polygon(points,tint)

func rocks(tint: Color):
	silhouette(PackedVector2Array([Vector2(-13,7),Vector2(-11,-1),Vector2(-5,-8),Vector2(3,-9),Vector2(9,0),Vector2(7,7)]),tint)
	draw_polyline(PackedVector2Array([Vector2(-10,-1),Vector2(-3,0),Vector2(3,-8)]),INK,1.5,true)
	draw_line(Vector2(-3,0),Vector2(-2,7),INK,1.5,true)
	silhouette(PackedVector2Array([Vector2(2,8),Vector2(4,2),Vector2(10,0),Vector2(14,8)]),tint)

func pine(base: Vector2, s: float, tint: Color):
	var tree := PackedVector2Array([Vector2(0,-22),Vector2(6,-13),Vector2(3,-13),Vector2(8,-5),Vector2(1.6,-5),Vector2(1.6,0),Vector2(-1.6,0),Vector2(-1.6,-5),Vector2(-8,-5),Vector2(-3,-13),Vector2(-6,-13)])
	for j in tree.size():
		tree[j] = base+tree[j]*s
	silhouette(tree,tint)

func rain(tint: Color):
	for border in [true,false]:
		var extra := 1.7 if border else 0.0
		var color := INK if border else tint
		for c in [Vector3(-7,-3,4.5),Vector3(0,-6,7.5),Vector3(8,-3,4.5)]:
			draw_circle(Vector2(c.x,c.y),c.z+extra,color,true,-1,true)
		draw_rect(Rect2(-7,-4,15,5.5+extra),color)
		for x in [-6,1,8]:
			draw_line(Vector2(x,4),Vector2(x-3,10),color,2.5+extra*1.6,true)

func stairs(tint: Color):
	silhouette(PackedVector2Array([Vector2(-12,9),Vector2(-12,3),Vector2(-4,3),Vector2(-4,-3),Vector2(4,-3),Vector2(4,-9),Vector2(12,-9),Vector2(12,9)]),tint)
	draw_line(Vector2(-4,3),Vector2(12,3),INK,1.6,true)
	draw_line(Vector2(4,-3),Vector2(12,-3),INK,1.6,true)

func flag(tint: Color):
	var pole := Vector2(0,-13)
	draw_line(pole,Vector2(0,14),INK,5.5,true)
	draw_line(pole,Vector2(0,14),tint,2.5,true)
	silhouette(PackedVector2Array([Vector2(1,-12),Vector2(15,-8),Vector2(1,-2)]),tint)
