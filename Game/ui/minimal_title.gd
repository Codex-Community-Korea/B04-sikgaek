extends Control

## Production title: a real captured game view, not a second playable world.
signal start_requested
signal quit_requested
const VIEW := preload("res://ui/descent_title_view.png")
const PREFS := "user://hasan_sign.cfg" # keep existing teammate settings
const VIEW_PREFS := "user://view_preferences.cfg"
const SAND := Color("edd2a0")
const BARK := Color("192821")
var heading := Label.new()
var eyebrow := Label.new()
var art_rule := ColorRect.new()
var sub_actions := HBoxContainer.new()
var menu_actions := VBoxContainer.new()
var start := Button.new()
var settings_button := Button.new()
var exit_button := Button.new()
var settings_panel := ColorRect.new()
var config_card := PanelContainer.new()
var config_content := VBoxContainer.new()
var volume_slider := HSlider.new()
var volume_title := Label.new()
var rear_toggle := CheckButton.new()
var fullscreen_toggle := CheckButton.new()
var back_button := Button.new()
var settings_title := Label.new()
var settings_loading := false
var column := VBoxContainer.new()
var confirmation := ColorRect.new()
var exit_card := PanelContainer.new()
var exit_text := Label.new()
var exit_confirm_button := Button.new()
var exit_cancel_button := Button.new()
var font := SystemFont.new()
var busy := false

func _ready():
	clip_contents=true
	font.font_names=PackedStringArray(["Malgun Gothic","Noto Sans CJK KR","Arial Unicode MS"])
	font.font_weight=700
	var wallpaper:=TextureRect.new()
	wallpaper.texture=VIEW
	wallpaper.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	wallpaper.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	wallpaper.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(wallpaper)
	wallpaper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim:=ColorRect.new()
	dim.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var fx:=Shader.new()
	fx.code="shader_type canvas_item; void fragment(){float v=1.0-smoothstep(0.0,0.70,UV.x); float corner=smoothstep(0.38,0.80,abs(UV.y-0.5)); COLOR=vec4(0.021,0.045,0.034,0.07+v*0.67+corner*0.08);}"
	var tone:=ShaderMaterial.new()
	tone.shader=fx
	dim.material=tone
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(column)
	column.mouse_filter=Control.MOUSE_FILTER_IGNORE
	eyebrow.text="산길 기록"
	eyebrow.add_theme_font_override("font",font)
	eyebrow.add_theme_color_override("font_color",SAND)
	column.add_child(eyebrow)
	art_rule.color=Color("d1b17a")
	art_rule.mouse_filter=Control.MOUSE_FILTER_IGNORE
	art_rule.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	column.add_child(art_rule)
	heading.text="하산"
	heading.mouse_filter=Control.MOUSE_FILTER_IGNORE
	heading.add_theme_font_override("font",font)
	heading.add_theme_color_override("font_color",Color("fff4dc"))
	heading.add_theme_color_override("font_shadow_color",Color(0,0,0,0.65))
	heading.add_theme_constant_override("shadow_offset_y",2)
	column.add_child(heading)
	add_child(menu_actions)
	menu_actions.mouse_filter=Control.MOUSE_FILTER_IGNORE
	start.text="시작하기     ›"
	start.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	start.add_theme_font_override("font",font)
	start.add_theme_color_override("font_color",Color("fff3dd"))
	start.add_theme_color_override("font_focus_color",Color("fff3dd"))
	start.add_theme_color_override("font_hover_color",Color("fff3dd"))
	start.add_theme_color_override("font_pressed_color",Color("fff3dd"))
	start.add_theme_stylebox_override("normal",glass(Color("344136e0"),Color("d6bd88")))
	start.add_theme_stylebox_override("hover",glass(Color("4f5a43f3"),Color("d6bd88")))
	start.add_theme_stylebox_override("pressed",glass(Color("5f6044f6"),Color("d6bd88")))
	var focus:=style(Color.TRANSPARENT)
	focus.set_border_width_all(2)
	focus.border_color=Color("fbf8e7")
	start.add_theme_stylebox_override("focus",focus)
	start.pressed.connect(begin)
	menu_actions.add_child(start)
	secondary_button(settings_button,"설정",open_settings)
	secondary_button(exit_button,"종료",ask_exit)
	menu_actions.add_child(sub_actions)
	sub_actions.add_child(settings_button)
	sub_actions.add_child(exit_button)
	for node in [settings_button,exit_button]:
		node.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		node.add_theme_stylebox_override("normal",glass(Color("152922cf"),Color("89a08c8c")))
		node.add_theme_stylebox_override("hover",glass(Color("344c3def"),Color("b3c1a5")))
	build_settings()
	build_exit()
	resized.connect(layout)
	layout()
	load_existing_prefs()

func secondary_button(node: Button, title: String, action: Callable):
	node.text=title
	node.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	node.add_theme_font_override("font",font)
	node.add_theme_color_override("font_color",Color("f5ecd8"))
	node.add_theme_stylebox_override("normal",style(Color("162822d8")))
	node.add_theme_stylebox_override("hover",style(Color("304b3d")))
	node.add_theme_stylebox_override("pressed",style(Color("46604d")))
	var focus := style(Color.TRANSPARENT)
	focus.border_color=SAND
	focus.set_border_width_all(2)
	node.add_theme_stylebox_override("focus",focus)
	node.pressed.connect(action)

const HostedDialogue := preload("res://player/trail/portable_dialogue_session.gd")
var portable_dialogue_settings: VBoxContainer

func build_settings():
	settings_panel.color=Color("0b1713d8")
	settings_panel.hide()
	add_child(settings_panel)
	settings_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center:=CenterContainer.new()
	settings_panel.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.add_child(config_card)
	var inset:=style(Color("172821"))
	inset.border_color=Color("6d7865")
	inset.set_border_width_all(1)
	inset.content_margin_top=14
	inset.content_margin_bottom=14
	config_card.add_theme_stylebox_override("panel",inset)
	config_card.add_child(config_content)
	for label in [settings_title,volume_title]:
		label.add_theme_font_override("font",font)
		label.add_theme_color_override("font_color",Color("f5ecd8"))
	settings_title.text="설정"
	volume_slider.max_value=100.0
	volume_slider.step=5.0
	volume_slider.value_changed.connect(func(value):
		volume_title.text="전체 음량  %d%%" % value
		if not settings_loading:
			AudioServer.set_bus_mute(0,value<=0.0)
			AudioServer.set_bus_volume_db(0,linear_to_db(maxf(0.001,value/100.0)))
			save_option(PREFS,"ui","volume",int(value)))
	rear_toggle.text="자동 후방 시점"
	rear_toggle.toggled.connect(func(enabled):
		if not settings_loading:
			save_option(VIEW_PREFS,"camera","automatic_rear",enabled))
	fullscreen_toggle.text="전체 화면"
	fullscreen_toggle.toggled.connect(func(enabled):
		if not settings_loading:
			if DisplayServer.get_name()!="headless":
				get_window().mode=Window.MODE_FULLSCREEN if enabled else Window.MODE_WINDOWED
			save_option(PREFS,"ui","full",enabled))
	for node in [rear_toggle,fullscreen_toggle]:
		node.add_theme_font_override("font",font)
	secondary_button(back_button,"돌아가기",close_settings)
	for node in [settings_title,volume_title,volume_slider,rear_toggle,fullscreen_toggle]:
		config_content.add_child(node)
	if HostedDialogue.available():
		portable_dialogue_settings=preload("res://ui/portable_dialogue_settings.gd").new()
		portable_dialogue_settings.configure(font)
		config_content.add_child(portable_dialogue_settings)
	config_content.add_child(back_button)

func save_option(path: String, section: String, key: String, value: Variant):
	var config:=ConfigFile.new()
	config.load(path)
	config.set_value(section,key,value)
	config.save(path)

func open_settings():
	if is_instance_valid(portable_dialogue_settings):
		portable_dialogue_settings.clean_input()
	if busy or confirmation.visible:
		return
	settings_loading=true
	var cam:=ConfigFile.new()
	cam.load(VIEW_PREFS)
	rear_toggle.button_pressed=bool(cam.get_value("camera","automatic_rear",true))
	fullscreen_toggle.button_pressed=get_window().mode==Window.MODE_FULLSCREEN
	var volume:=0 if AudioServer.is_bus_mute(0) else roundi(db_to_linear(AudioServer.get_bus_volume_db(0))*100.0)
	volume_slider.value=volume
	volume_title.text="전체 음량  %d%%" % volume
	settings_loading=false
	column.hide()
	menu_actions.hide()
	settings_panel.show()
	back_button.grab_focus()

func close_settings():
	if is_instance_valid(portable_dialogue_settings):
		portable_dialogue_settings.clean_input()
	settings_panel.hide()
	column.show()
	menu_actions.show()
	settings_button.grab_focus()

func build_exit():
	confirmation.color=Color("0b1713df")
	confirmation.hide()
	add_child(confirmation)
	confirmation.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center:=CenterContainer.new()
	confirmation.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.add_child(exit_card)
	var inset:=style(Color("172821"))
	inset.border_color=Color("6d7865")
	inset.set_border_width_all(1)
	inset.content_margin_top=13
	inset.content_margin_bottom=13
	exit_card.add_theme_stylebox_override("panel",inset)
	var stack:=VBoxContainer.new()
	stack.add_theme_constant_override("separation",8)
	exit_card.add_child(stack)
	exit_text.text="게임을 종료할까요?"
	exit_text.add_theme_font_override("font",font)
	exit_text.add_theme_color_override("font_color",Color("f5ecd8"))
	stack.add_child(exit_text)
	secondary_button(exit_cancel_button,"계속하기",cancel_exit)
	secondary_button(exit_confirm_button,"종료",func():quit_requested.emit())
	stack.add_child(exit_cancel_button)
	stack.add_child(exit_confirm_button)

func cancel_exit():
	confirmation.hide()
	exit_button.grab_focus.call_deferred()

func ask_exit():
	if busy or confirmation.visible:
		return
	confirmation.show()
	exit_cancel_button.grab_focus()

func glass(fill: Color, edge: Color) -> StyleBoxFlat:
	var box:=style(fill)
	box.set_corner_radius_all(6)
	box.border_color=edge
	box.set_border_width_all(1)
	return box

func style(fill: Color) -> StyleBoxFlat:
	var box:=StyleBoxFlat.new()
	box.bg_color=fill
	box.set_corner_radius_all(4)
	box.content_margin_left=19
	box.content_margin_right=19
	return box

func layout():
	var k := clampf(minf(size.x/850.0,size.y/550.0),0.78,2.08)
	column.position=Vector2(size.x*0.125,size.y*0.19)
	column.add_theme_constant_override("separation",roundi(8.0*k))
	menu_actions.position=Vector2(column.position.x,size.y*0.615)
	menu_actions.add_theme_constant_override("separation",roundi(13.0*k))
	eyebrow.add_theme_font_size_override("font_size",roundi(16.0*k))
	art_rule.custom_minimum_size=Vector2(35.0*k,maxf(2.0,2.0*k))
	heading.add_theme_font_size_override("font_size",roundi(81.0*k))
	sub_actions.add_theme_constant_override("separation",roundi(14.0*k))
	start.add_theme_font_size_override("font_size",roundi(23.0*k))
	start.custom_minimum_size=Vector2(240.0*k,maxf(44.0,50.0*k))
	for node in [settings_button,exit_button,back_button]:
		node.add_theme_font_size_override("font_size",roundi(19.0*k))
		node.custom_minimum_size.y=maxf(44.0,44.0*k)
	settings_title.add_theme_font_size_override("font_size",roundi(29.0*k))
	volume_title.add_theme_font_size_override("font_size",roundi(17.0*k))
	config_card.custom_minimum_size.x=minf(size.x-32.0,350.0*k)
	exit_card.custom_minimum_size.x=minf(size.x-32.0,300.0*k)
	exit_text.add_theme_font_size_override("font_size",roundi(24.0*k))
	for node in [exit_cancel_button,exit_confirm_button]:
		node.add_theme_font_size_override("font_size",roundi(19.0*k))
		node.custom_minimum_size.y=maxf(44.0,44.0*k)
	config_content.add_theme_constant_override("separation",roundi(6.0*k))
	volume_slider.custom_minimum_size.y=maxf(30.0,35.0*k)
	for node in [rear_toggle,fullscreen_toggle]:
		node.add_theme_font_size_override("font_size",roundi(17.0*k))
		node.custom_minimum_size.y=maxf(37.0,38.0*k)

func return_to_menu():
	busy=false
	settings_panel.hide()
	confirmation.hide()
	column.show()
	menu_actions.show()
	show()
	start.disabled=false
	layout()
	start.grab_focus.call_deferred()

func begin():
	if busy or not visible or confirmation.visible or settings_panel.visible:
		return
	busy=true
	start.disabled=true
	hide()
	start_requested.emit()

func _input(event: InputEvent):
	if busy or not is_visible_in_tree():
		return
	if confirmation.visible:
		# A hidden embedded host may route Escape through the parent viewport.
		# All other parent commands stay blocked while the confirmation owns input.
		if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_ESCAPE):
			get_viewport().set_input_as_handled()
			cancel_exit()
		return
	var back:=event.is_action_pressed("ui_cancel")
	var accept:=event.is_action_pressed("ui_accept")
	if event is InputEventKey and event.pressed and not event.echo:
		var key: Key=event.physical_keycode if event.physical_keycode else event.keycode
		back=back or key==KEY_ESCAPE
		accept=accept or key in [KEY_ENTER,KEY_KP_ENTER]
	elif event is InputEventJoypadButton and event.pressed:
		back=back or event.button_index==JOY_BUTTON_B
		accept=accept or event.button_index==JOY_BUTTON_A
	else:
		return
	if settings_panel.visible:
		if back:
			get_viewport().set_input_as_handled()
			close_settings()
		return
	if back:
		get_viewport().set_input_as_handled()
		ask_exit()
		return
	if event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down") or (
		event is InputEventKey and event.physical_keycode in [KEY_UP,KEY_DOWN]):
		var buttons: Array[Button]=[start,settings_button,exit_button]
		var index:=buttons.find(get_viewport().gui_get_focus_owner())
		var down: bool=event.is_action_pressed("ui_down") or (event is InputEventKey and event.physical_keycode==KEY_DOWN)
		buttons[posmod(index+(1 if down else -1),buttons.size())].grab_focus()
		get_viewport().set_input_as_handled()
	elif accept:
		get_viewport().set_input_as_handled()
		var focused:=get_viewport().gui_get_focus_owner()
		if focused==settings_button:
			open_settings()
		elif focused==exit_button:
			ask_exit()
		else:
			begin()

func load_existing_prefs():
	var config:=ConfigFile.new()
	if config.load(PREFS)!=OK:
		return
	var volume := clampf(float(config.get_value("ui","volume",80)),0.0,100.0)
	AudioServer.set_bus_mute(0,volume<=0.0)
	AudioServer.set_bus_volume_db(0,linear_to_db(maxf(0.001,volume/100.0)))
	if bool(config.get_value("ui","full",false)) and DisplayServer.get_name()!="headless":
		get_window().mode=Window.MODE_FULLSCREEN