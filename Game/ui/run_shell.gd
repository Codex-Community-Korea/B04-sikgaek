extends Node

# Team title stays standalone. This adapter only wires production navigation.
const SIGN_PATH := "res://ui/sign.tscn"
const TRAIL_PATH := "res://player/trail/MountainTrail.tscn"
const DEBUG_DIRECT := ["--verify","--playtest","--tour","--rear"]
enum Mode { TITLE, RUN, PAUSED, RESULT }
const SHADE := Color(0.018,0.034,0.027,0.67)
const IVORY := Color("eceddb")
const ACCENT := Color("e6c17c")
var mode := Mode.TITLE
var trail
var sign
var surface: CanvasLayer
var card: Control
var first_action: Button
var summary: Dictionary = {}
var font := SystemFont.new()
var saved_capture := Input.MOUSE_MODE_CAPTURED

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	var args := OS.get_cmdline_user_args()
	for flag: String in DEBUG_DIRECT:
		if flag in args:
			# Keep the original entry node and existing F7/tour/verifier timings.
			get_tree().change_scene_to_file.call_deferred(TRAIL_PATH)
			return
	font.font_names=PackedStringArray(["Malgun Gothic","Noto Sans CJK KR"])
	font.font_weight=600
	surface=CanvasLayer.new()
	surface.layer=24
	add_child(surface)
	var pack := load(SIGN_PATH) as PackedScene
	sign=pack.instantiate() as Control
	sign.start_requested.connect(start_run)
	sign.quit_requested.connect(quit_game)
	surface.add_child(sign)
	title_screen()

func quit_game():
	get_tree().quit()

func capture_mouse(value: Input.MouseMode):
	if DisplayServer.get_name()!="headless":
		Input.mouse_mode=value

func title_screen():
	close_card()
	get_tree().paused=false
	if is_instance_valid(trail):
		trail.hide()
		trail.queue_free()
		trail=null
	mode=Mode.TITLE
	sign.return_to_menu()
	capture_mouse(Input.MOUSE_MODE_VISIBLE)

func start_run():
	if mode!=Mode.TITLE:
		return
	var pack:=load(TRAIL_PATH) as PackedScene
	trail=pack.instantiate()
	# IMPORTANT: the shell receives ESC while paused; its playable child must not.
	trail.process_mode=Node.PROCESS_MODE_PAUSABLE
	trail.ui_managed_escape=true
	trail.use_custom_ending_ui()
	trail.run_finished.connect(show_result)
	trail.restart_requested.connect(close_result_from_run)
	mode=Mode.RUN
	sign.hide()
	add_child(trail)
	capture_mouse(Input.MOUSE_MODE_CAPTURED)

func request_resume():
	if mode!=Mode.PAUSED:
		return
	close_card()
	mode=Mode.RUN
	get_tree().paused=false
	# Releases consumed by the pause UI should not leave steering or hover stuck.
	var p=trail.player
	p.left=false
	p.right=false
	if p.holding:
		var key: Key = KEY_Q if p.moving==0 else KEY_E
		if not Input.is_physical_key_pressed(key):
			p.withdraw(false)
	if p.looking and not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		p.end_look()
	capture_mouse(saved_capture)

func request_retry():
	close_card()
	mode=Mode.RUN
	get_tree().paused=false
	trail.request_restart()
	capture_mouse(Input.MOUSE_MODE_CAPTURED)

func close_result_from_run():
	if mode==Mode.RESULT:
		close_card()
		mode=Mode.RUN
		capture_mouse(Input.MOUSE_MODE_CAPTURED)

func _input(event: InputEvent):
	var cancel := event.is_action_pressed("ui_cancel")
	if event is InputEventJoypadButton and event.pressed and mode in [Mode.PAUSED,Mode.RESULT] and is_instance_valid(card):
		if event.button_index==JOY_BUTTON_B:
			cancel=true
		elif event.button_index==JOY_BUTTON_A:
			var focus := get_viewport().gui_get_focus_owner()
			if focus is Button and card.is_ancestor_of(focus) and not focus.disabled:
				get_viewport().set_input_as_handled()
				focus.pressed.emit()
				return
		elif event.button_index in [JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN]:
			var buttons := card.find_children("*","Button",true,false)
			if not buttons.is_empty():
				var offset := -1 if event.button_index==JOY_BUTTON_DPAD_UP else 1
				var index := buttons.find(get_viewport().gui_get_focus_owner())
				buttons[posmod(index+offset,buttons.size())].grab_focus()
				get_viewport().set_input_as_handled()
				return
	if event is InputEventKey and event.pressed and not event.echo:
		var key: Key=event.physical_keycode if event.physical_keycode else event.keycode
		cancel=cancel or key==KEY_ESCAPE
		if mode==Mode.RESULT and key==KEY_R:
			get_viewport().set_input_as_handled()
			request_retry()
			return
	if not cancel or (event is InputEventKey and event.echo) or mode==Mode.TITLE:
		return
	match mode:
		Mode.RUN:
			if is_instance_valid(trail) and trail.player.initialized and not get_tree().paused and not trail.tour.active and not trail.player.complete:
				get_viewport().set_input_as_handled()
				show_pause()
		Mode.PAUSED:
			get_viewport().set_input_as_handled()
			request_resume()
		Mode.RESULT:
			get_viewport().set_input_as_handled()
			title_screen()

func show_pause():
	saved_capture=Input.mouse_mode
	mode=Mode.PAUSED
	get_tree().paused=true
	capture_mouse(Input.MOUSE_MODE_VISIBLE)
	var column:=create_card("잠깐 쉬어가기","조작과 진행 시간은 멈춰 있어요.")
	first_action=button(column,"계속 걷기",request_resume)
	button(column,"처음부터 다시",request_retry)
	button(column,"메인 메뉴",title_screen)
	first_action.grab_focus.call_deferred()

func show_result(data: Dictionary):
	mode=Mode.RESULT
	summary=data.duplicate(true)
	var elapsed:=float(summary.get("elapsed_seconds",0.0))
	var route_distance:=float(summary.get("distance_m",0.0))
	var footfalls:=int(summary.get("steps",0))
	var detail: String="%d:%05.2f   ·   %.1fm" % [floori(elapsed/60.0),fmod(elapsed,60.0),route_distance]
	var caption: String="경로 테스트 기록" if summary.get("debug_stage",false) else "좋은 하산이었어요."
	var column:=create_card("하산 완료",caption)
	label(column,detail,32,ACCENT)
	label(column,"%d걸음   ·   넘어짐 %d회" % [footfalls,int(summary.get("falls",0))],14,IVORY)
	first_action=button(column,"다시 걷기",request_retry)
	button(column,"메인 메뉴",title_screen)
	first_action.grab_focus.call_deferred()
	capture_mouse(Input.MOUSE_MODE_VISIBLE)

func close_card():
	if card!=null:
		card.hide()
		card.queue_free()
		card=null
		first_action=null

func create_card(heading: String, kicker: String) -> VBoxContainer:
	close_card()
	var overlay:=ColorRect.new()
	overlay.name="RunOverlay"
	overlay.color=SHADE
	overlay.mouse_filter=Control.MOUSE_FILTER_STOP
	surface.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card=overlay
	var center:=CenterContainer.new()
	overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shell:=PanelContainer.new()
	center.add_child(shell)
	shell.custom_minimum_size=Vector2(350,0)
	var wood:=StyleBoxFlat.new()
	wood.bg_color=Color("14241f")
	wood.border_color=Color("586451")
	wood.set_border_width_all(1)
	wood.set_corner_radius_all(6)
	wood.content_margin_top=17
	wood.content_margin_bottom=17
	wood.content_margin_left=21
	wood.content_margin_right=21
	shell.add_theme_stylebox_override("panel",wood)
	var column:=VBoxContainer.new()
	column.add_theme_constant_override("separation",9)
	shell.add_child(column)
	label(column,heading,27,IVORY)
	label(column,kicker,14,ACCENT)
	var line:=HSeparator.new()
	column.add_child(line)
	return column

func label(column: Control, text: String, points: int, ink: Color):
	var node:=Label.new()
	node.text=text
	node.add_theme_font_override("font",font)
	node.add_theme_font_size_override("font_size",points)
	node.add_theme_color_override("font_color",ink)
	column.add_child(node)

func button(column: Control, text: String, action: Callable) -> Button:
	var node:=Button.new()
	node.text=text
	node.alignment=HORIZONTAL_ALIGNMENT_LEFT
	node.custom_minimum_size=Vector2(0,36)
	node.add_theme_font_override("font",font)
	node.add_theme_font_size_override("font_size",17)
	node.add_theme_color_override("font_focus_color",ACCENT)
	node.add_theme_color_override("font_hover_color",ACCENT)
	node.pressed.connect(action)
	column.add_child(node)
	return node