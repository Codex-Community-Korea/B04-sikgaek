extends Control
## Result presentation lifted from the B04 Map teammate finish view,
## identical in 301f5a5 and efc6ebf. Presentation only: the run shell owns
## routes, physical finish detection, accessibility settings and actions.
const GOLD = Color("ffcb79")
const WHITE = Color("fff7e7")
var panel := Control.new()
var action := Button.new()
var heading := Label.new()
var tag := Label.new()
var records := Control.new()
var clock := Label.new()
var falls := Label.new()
var font := SystemFont.new()
var shade := TextureRect.new()

func _ready():
	name = "TeamResult"
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var fade := GradientTexture2D.new()
	fade.gradient = Gradient.new()
	fade.gradient.offsets = PackedFloat32Array([0,0.32,0.57,0.78,1])
	fade.gradient.colors = PackedColorArray([Color("0b252400"),Color("0b252400"),Color("0b252492"),Color("0a2222ed"),Color("091f20fa")])
	shade.texture = fade
	add_child(panel)
	panel.name = "RecordComposition"
	panel.size = Vector2(400,460)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	font.font_names = PackedStringArray(["Malgun Gothic","Noto Sans CJK KR"])
	font.font_weight = 700
	place_label(panel,tag,0,25,400,36,17,GOLD)
	place_label(panel,heading,0,60,400,116,74,WHITE)
	panel.add_child(records)
	records.position = Vector2(0,198)
	records.size = Vector2(400,116)
	for i in 2:
		var caption := Label.new()
		place_label(records,caption,i*200,6,200,30,17,Color("b6cebf"))
		caption.text = ["걸린 시간","넘어진 횟수"][i]
		place_label(records,[clock,falls][i],i*200,36,200,68,38,WHITE)
	records.draw.connect(func():
		records.draw_line(Vector2(200,14),Vector2(200,97),Color("ffcb7966"),1.5))
	panel.draw.connect(func():
		for x in [24,300]:
			panel.draw_line(Vector2(x,43),Vector2(x+76,43),Color("ffcb7988"),1.5)
		panel.draw_polyline(PackedVector2Array([Vector2(176,13),Vector2(190,0),Vector2(203,13),Vector2(215,4),Vector2(225,13)]),GOLD,2.5,true))
	action.text = "메인 화면으로"
	action.name = "ReturnToTitle"
	action.focus_mode = Control.FOCUS_ALL
	panel.add_child(action)
	action.position = Vector2(45,344)
	action.size = Vector2(310,58)
	action.add_theme_font_override("font",font)
	action.add_theme_font_size_override("font_size",21)
	action.add_theme_color_override("font_disabled_color",Color("b5bdbb"))
	var muted := StyleBoxFlat.new()
	muted.bg_color = Color("78938a42")
	muted.set_corner_radius_all(7)
	action.add_theme_stylebox_override("normal",muted)
	var hover := muted.duplicate() as StyleBoxFlat
	hover.bg_color = Color("78938a65")
	action.add_theme_stylebox_override("hover",hover)
	action.add_theme_stylebox_override("pressed",hover)
	var focus := StyleBoxFlat.new()
	focus.bg_color = Color.TRANSPARENT
	focus.border_color = GOLD
	focus.set_border_width_all(2)
	focus.set_corner_radius_all(7)
	action.add_theme_stylebox_override("focus",focus)
	var restart := Label.new()
	restart.name = "RetryKey"
	place_label(panel,restart,0,408,400,40,16,WHITE)
	restart.text = "R  다시 걷기"
	resized.connect(layout)
	layout()

func layout():
	var size := get_viewport().get_visible_rect().size
	var scale_by := minf(size.x/1000.0,size.y/590.0)
	panel.scale = Vector2.ONE*scale_by
	panel.position = (size*Vector2(0.765,0.51)-panel.size*scale_by*0.5).round()

func place_label(parent: Control,item: Label,x: int,y: int,w: int,h: int,pt: int,ink: Color):
	parent.add_child(item)
	item.position = Vector2(x,y)
	item.size = Vector2(w,h)
	item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	item.add_theme_font_override("font",font)
	item.add_theme_font_size_override("font_size",pt)
	item.add_theme_color_override("font_color",ink)

func present(summary: Dictionary, return_action: Callable):
	tag.text = "구 간   테 스 트" if summary.get("debug_stage",false) else "하 산   완 료"
	heading.text = "클리어!"
	var elapsed := maxi(0,int(summary.get("elapsed_seconds",0.0)))
	clock.text = "%02d:%02d" % [int(elapsed/60.0),elapsed%60]
	falls.text = "%d회" % int(summary.get("falls",0))
	action.pressed.connect(return_action)
	panel.modulate.a = 0.0
	create_tween().tween_property(panel,"modulate:a",1.0,0.24)
