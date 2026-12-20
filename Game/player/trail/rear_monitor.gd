extends Panel

## A render-only observer. It never owns gameplay input, aim, or audio.
const SOLE_LAYER := 1 << 2
# Switch main camera only under an opaque, fully expanded observer frame.
const COVERED_AT := 0.90
const MAIN_HANDOFF_AT := 0.915
const FADE_AFTER := 0.96
var buffer := SubViewport.new()
var lens := Camera3D.new()
var feed := TextureRect.new()
var caption := Label.new()
var light := ColorRect.new()
var dock := Rect2()
var extent := Vector2.ZERO
var transition := 0.0
var handoff := false
var cover_painted := false
var cut_hold := false
var opacity := 0.0
var settled := false
var updates := 0

func setup(hud: CanvasLayer, owner_view: Viewport, font: Font, sky: Environment) -> void:
	name = "RearMonitor"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color("182326")
	plate.border_color = Color("86999a")
	plate.set_border_width_all(1)
	plate.set_corner_radius_all(4)
	add_theme_stylebox_override("panel",plate)
	hud.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	buffer.name = "ObserverBuffer"
	buffer.world_3d = owner_view.find_world_3d()
	buffer.transparent_bg = false
	buffer.gui_disable_input = true
	buffer.audio_listener_enable_3d = false
	buffer.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(buffer)
	lens.fov = 58.0
	lens.near = 0.18
	lens.far = 75.0
	lens.environment = sky
	buffer.add_child(lens)
	lens.make_current()
	feed.texture = buffer.get_texture()
	feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	feed.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	feed.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(feed)
	caption.add_theme_font_override("font",font)
	caption.add_theme_font_size_override("font_size",12)
	caption.add_theme_color_override("font_color",Color("d7e2db"))
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(caption)
	light.mouse_filter = Control.MOUSE_FILTER_IGNORE
	light.size = Vector2(5,5)
	add_child(light)
	owner_view.size_changed.connect(_layout.bind(owner_view))
	_layout(owner_view)
	RenderingServer.frame_post_draw.connect(_after_draw)
	reset()

func _layout(view: Viewport) -> void:
	extent = view.get_visible_rect().size
	var w := clampf(extent.x*0.32,145.0,510.0)
	var h := roundf(w*9.0/16.0)
	var margin := clampf(extent.x*0.016,8.0,20.0)
	dock=Rect2(Vector2(extent.x-w-margin,extent.y-h-23.0-margin),Vector2(w,h+23.0))
	buffer.size = Vector2i(int(clampf(w,192.0,384.0)),int(clampf(w*9.0/16.0,108.0,216.0)))
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	_place(0.0)
	settled=false

func _place(progress: float) -> void:
	var fill:=Rect2(Vector2.ZERO,extent)
	var box:=Rect2(dock.position.lerp(fill.position,progress),dock.size.lerp(fill.size,progress))
	position=box.position
	size=box.size
	var edge:=lerpf(2.0,0.0,progress)
	feed.position=Vector2.ONE*edge
	feed.size=Vector2(box.size.x-2.0*edge,box.size.y-lerpf(23.0,0.0,progress))
	caption.position=Vector2(15.0,box.size.y-20.0)
	light.position=Vector2(7.0,box.size.y-12.0)
	caption.modulate.a=1.0-smoothstep(0.04,0.35,progress)
	light.modulate.a=caption.modulate.a

func reset() -> void:
	settled = false
	opacity = 0.0
	transition = 0.0
	handoff = false
	cover_painted = false
	cut_hold = false
	modulate.a = 0.0
	hide()
	buffer.render_target_update_mode = SubViewport.UPDATE_DISABLED

func _after_draw() -> void:
	cover_painted=visible and modulate.a>=0.999 and absf(size.x-extent.x)<0.5 and absf(size.y-extent.y)<0.5
	cut_hold=false

func hold_cover_through_cut() -> void:
	cut_hold=true

func tick(delta: float, show_monitor: bool, target: Camera3D, pressure: bool, storm: bool, steady: bool, takeover: float=0.0, presentation: Camera3D=null, pending_cut: bool=false) -> void:
	if DisplayServer.get_name()=="headless":
		return
	transition=0.0 if steady or not show_monitor else smoothstep(0.0,1.0,takeover)
	var force_cover := show_monitor and (pending_cut or cut_hold)
	handoff=transition>=0.998 and not force_cover
	opacity=(1.0 if show_monitor else 0.0) if steady else move_toward(opacity,1.0 if show_monitor else 0.0,delta*(9.0 if show_monitor else 13.0))
	var coverage:=1.0 if force_cover else 1.0-smoothstep(FADE_AFTER,0.998,transition)
	visible=(opacity>0.0 or force_cover) and not handoff
	modulate.a=1.0 if force_cover else opacity*coverage
	_place(1.0 if force_cover else clampf(transition/COVERED_AT,0.0,1.0))
	if not visible:
		buffer.render_target_update_mode=SubViewport.UPDATE_DISABLED
		if not handoff:
			settled=false
		return
	var goal := target.global_transform
	var focus_fov := target.fov
	if (transition>0.0 or force_cover) and is_instance_valid(presentation):
		# Just before handoff, both images show exactly the same view.
		var alignment:=1.0 if force_cover else smoothstep(0.22,0.88,transition)
		goal=goal.interpolate_with(presentation.global_transform,alignment)
		focus_fov=lerpf(focus_fov,presentation.fov,alignment)
	if not settled or steady or transition>0.0 or force_cover:
		lens.global_transform=goal
		settled=true
	else:
		lens.global_transform=lens.global_transform.interpolate_with(goal,1.0-exp(-12.0*delta))
	lens.fov=focus_fov
	lens.cull_mask=target.cull_mask & ~SOLE_LAYER
	lens.far=target.far
	caption.text=("후방  /  빗길" if storm else "후방") + "  ·  P 끄기"
	light.color=Color("e2b269") if pressure else (Color("9dc2d6") if storm else Color("b2c9ad"))
	buffer.render_target_update_mode=SubViewport.UPDATE_WHEN_VISIBLE
	updates+=1