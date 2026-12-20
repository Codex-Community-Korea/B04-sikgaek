extends Control

signal start_requested
signal quit_requested
const ART = preload("res://ui/fork.png")
const BASE = Vector2(1672,941)
const ROWS = [401,472,543,614]
const YELLOW = Color("ffe000")
const PREFS = "user://hasan_sign.cfg"
@export var step_help := "Q 왼발   /   E 오른발"
var frame := Control.new()
var photo := TextureRect.new()
var selected := 0
var sub: ColorRect
var busy := false
var font := SystemFont.new()
var hits: Array[Button] = []

func _ready():
	clip_contents = true
	font.font_names = PackedStringArray(["Malgun Gothic","Noto Sans CJK KR"])
	font.font_weight = 700
	add_child(frame)
	frame.size = BASE
	frame.add_child(photo)
	photo.texture = ART
	photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	photo.size = BASE
	photo.material = ShaderMaterial.new()
	photo.material.shader = preload("res://ui/pointer.gdshader")
	for i in 4:
		var b := Button.new()
		frame.add_child(b)
		b.position = Vector2(553,ROWS[i]-35)
		b.size = Vector2(564,70)
		b.modulate.a = 0
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.mouse_entered.connect(choose.bind(i))
		b.pressed.connect(activate.bind(i))
		hits.append(b)
	resized.connect(fit)
	fit()
	var cfg := ConfigFile.new()
	if cfg.load(PREFS)==OK:
		volume(cfg.get_value("ui","volume",80))
		if cfg.get_value("ui","full",false): fullscreen(true)
	choose(0)

func fit():
	# Keep the four authored sign rows around 44 screen pixels tall even at 640.
	var cover := maxf(size.x/BASE.x,size.y/BASE.y)
	var readable := maxf(cover,minf(0.63,size.y/575.0))
	var k := minf(readable,minf(size.x/650.0,size.y/555.0))
	frame.scale = Vector2.ONE*k
	frame.position = ((size-BASE*k)*.5).round()
	# Compose around the whole title and command rows rather than image center.
	var focal_y := (size.y-525.0*k)*0.5-145.0*k
	frame.position.y=roundf(clampf(focal_y,minf(0.0,size.y-BASE.y*k),0.0))

func choose(i:int):
	if busy or sub!=null: return
	selected = posmod(i,4)
	photo.material.set_shader_parameter("row",selected)

func activate(i:int):
	if busy or sub!=null: return
	choose(i)
	if i==0:
		busy=true
		hide()
		start_requested.emit()
	else: panel(i)

func return_to_menu():
	frame.modulate=Color.WHITE
	fit()
	show()
	busy=false
	choose(0)

func _input(e):
	if busy or not is_visible_in_tree() or not (e is InputEventKey or e is InputEventJoypadButton) or not e.pressed or e.is_echo():
		return
	var is_pad: bool = e is InputEventJoypadButton
	var pad: int = e.button_index if is_pad else -1
	var keyboard: int = -1 if is_pad else (e.physical_keycode if e.physical_keycode else e.keycode)
	if keyboard==KEY_ESCAPE or pad==JOY_BUTTON_B or e.is_action_pressed("ui_cancel"):
		if sub!=null:
			close_panel()
		else:
			activate(3)
	elif sub!=null:
		return
	elif pad==JOY_BUTTON_DPAD_UP or keyboard==KEY_UP or e.is_action_pressed("ui_up"):
		choose(selected-1)
	elif pad==JOY_BUTTON_DPAD_DOWN or keyboard==KEY_DOWN or e.is_action_pressed("ui_down"):
		choose(selected+1)
	elif pad==JOY_BUTTON_A or keyboard in [KEY_ENTER,KEY_KP_ENTER] or e.is_action_pressed("ui_accept"):
		activate(selected)
	else:
		return
	get_viewport().set_input_as_handled()
func place(n:Control,y:float,h:float):
	sub.add_child(n)
	n.position=Vector2(46,y)
	n.size=Vector2(496,h)
	n.add_theme_font_override("font",font)
	n.add_theme_font_size_override("font_size",31)

func text_line(s:String,y:float):
	var l=Label.new()
	l.text=s
	place(l,y,55)
	return l

func command(s:String,y:float,fn:Callable):
	var b=Button.new()
	b.flat=true
	b.text=s
	b.alignment=HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_color_override("font_focus_color",YELLOW)
	b.add_theme_color_override("font_hover_color",YELLOW)
	b.pressed.connect(fn)
	place(b,y,62)
	return b

func panel(i:int):
	sub=ColorRect.new()
	frame.add_child(sub)
	sub.position=Vector2(542,137)
	sub.size=Vector2(588,536)
	sub.color=Color("003b21")
	for b in hits: b.disabled=true
	text_line(["","조작법","설정","게임을 종료할까요?"][i],24).modulate=YELLOW
	var bar=ColorRect.new()
	bar.color=Color.WHITE
	place(bar,99,3)
	var focus:Control
	if i==1:
		text_line("마우스로 발판을 조준하세요.",130)
		text_line(step_help,200)
		text_line("젖은 돌에서는 짧게 디디세요.",292)
		text_line("흔들리는 돌은 중앙을 밟으세요.",350)
	elif i==2:
		var l=text_line("전체 음량",135)
		var slider=HSlider.new()
		place(slider,206,54)
		slider.step=5
		slider.value=0 if AudioServer.is_bus_mute(0) else round(db_to_linear(AudioServer.get_bus_volume_db(0))*100)
		l.text="전체 음량     %d%%"%slider.value
		slider.value_changed.connect(func(v):
			volume(v)
			l.text="전체 음량     %d%%"%v)
		focus=slider
		var full=CheckButton.new()
		full.text="전체 화면"
		full.button_pressed=get_window().mode==Window.MODE_FULLSCREEN
		full.toggled.connect(fullscreen)
		place(full,300,70)
	else:
		command("종료",180,quit_game)
	var back=command("돌아가기" if i!=2 else "저장하고 돌아가기",440,close_panel)
	if focus==null: focus=back
	focus.grab_focus()

func volume(v):
	AudioServer.set_bus_mute(0,v==0)
	AudioServer.set_bus_volume_db(0,linear_to_db(maxf(.001,v/100.)))

func fullscreen(on):
	get_window().mode=Window.MODE_FULLSCREEN if on else Window.MODE_WINDOWED

func close_panel():
	if selected==2:
		var cfg=ConfigFile.new()
		cfg.set_value("ui","volume",0 if AudioServer.is_bus_mute(0) else round(db_to_linear(AudioServer.get_bus_volume_db(0))*100))
		cfg.set_value("ui","full",get_window().mode==Window.MODE_FULLSCREEN)
		if cfg.save(PREFS)!=OK: push_warning("설정 저장 실패")
	sub.queue_free()
	sub=null
	for b in hits: b.disabled=false
	choose(0)

func quit_game():
	if quit_requested.get_connections().is_empty(): get_tree().quit()
	else: quit_requested.emit()

