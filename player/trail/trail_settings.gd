extends ColorRect

# Scene-local controls. Pausing here also freezes the route clock and rock motion.
var trail
var panel := PanelContainer.new()
var rows := VBoxContainer.new()

func build(scene, font: Font):
	trail = scene
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color(0.012,0.026,0.036,0.57)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.add_child(panel)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("182628")
	style.set_corner_radius_all(12)
	style.set_content_margin_all(26)
	panel.add_theme_stylebox_override("panel",style)
	panel.theme = Theme.new()
	panel.theme.default_font = font
	panel.theme.default_font_size = 16
	panel.add_child(rows)
	rows.add_theme_constant_override("separation",14)
	var title := Label.new()
	title.text = "하산    /    잠시 쉬기"
	title.add_theme_font_size_override("font_size",22)
	rows.add_child(title)
	rows.add_child(HSeparator.new())
	slider("밝기",0.75,1.55,1.1,func(v): trail.woods.env.tonemap_exposure = v)
	slider("바위 표면 굴곡",0,1,0.55,change_relief)
	slider("카메라 기울기",0,1,1,func(v): trail.player.camera_roll = v)
	var aa := CheckButton.new()
	aa.text = "윤곽선 부드럽게  ·  MSAA 4×"
	aa.button_pressed = true
	aa.toggled.connect(change_aa)
	rows.add_child(aa)
	change_aa(true)
	var shadows := CheckButton.new()
	shadows.text = "햇빛 그림자"
	shadows.button_pressed = true
	shadows.toggled.connect(func(on): trail.woods.sun.shadow_enabled = on)
	rows.add_child(shadows)
	var help := Label.new()
	help.text = "Q / E  들기  →  마우스 조준  →  키 떼서 착지\nA / D  기운 쪽 반대로 버티기      Space  발 회수\nV  시점 전환      우클릭  둘러보기      R  처음부터"
	help.modulate = Color("c1d5c8")
	help.add_theme_constant_override("line_spacing",6)
	rows.add_child(help)
	var resume := Button.new()
	resume.text = "계속 걷기    Esc"
	resume.custom_minimum_size.y = 42
	resume.pressed.connect(toggle)
	rows.add_child(resume)
	hide()

func slider(caption: String, low: float, high: float, initial: float, callback: Callable):
	var row := HBoxContainer.new()
	rows.add_child(row)
	var label := Label.new()
	label.text = caption
	label.custom_minimum_size.x = 155
	row.add_child(label)
	var control := HSlider.new()
	control.min_value = low
	control.max_value = high
	control.step = 0.01
	control.value = initial
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	control.value_changed.connect(callback)
	row.add_child(control)

func change_relief(value: float):
	for mat in trail.path.palette:
		mat.set_shader_parameter("detail",value)

func change_aa(enabled: bool):
	get_viewport().msaa_3d = Viewport.MSAA_4X if enabled else Viewport.MSAA_DISABLED

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode == KEY_ESCAPE or event.keycode == KEY_ESCAPE):
		toggle()
		get_viewport().set_input_as_handled()

func toggle():
	visible = not visible
	get_tree().paused = visible
	if visible:
		var p = trail.player
		p.buffered = -1
		if p.holding:
			p.withdraw(false)
		p.left = false
		p.right = false
		p.precise = false
		p.looking = false
		p.need_target = true
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if visible else Input.MOUSE_MODE_CAPTURED
