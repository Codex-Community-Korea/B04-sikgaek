extends SceneTree

# Exercise the real scene's HUD wiring regardless of renderer or input hardware.
const STAGE_SCENE := preload("res://player/trail/MountainTrail.tscn")
var passed := true

func _initialize():
	call_deferred("run")

func gate(result: bool, message: String):
	passed = passed and result
	print("%s: %s" % ["PASS" if result else "FAIL", message])

func run():
	root.size = Vector2i(640, 360)
	var stage = STAGE_SCENE.instantiate()
	root.add_child(stage)
	for i in 12:
		await physics_frame
	stage.intro = 0.0
	stage.set_physics_process(false)
	var bar = stage.progress_line
	gate(stage.get_node("HUD/Hint").text.is_empty(),"No opening shortcut list")
	gate(not bar.clock.visible,"Clock hidden before first step")
	bar.show_time(125)
	var clock_rect: Rect2 = bar.clock.get_global_rect()
	gate(bar.clock.visible and bar.clock.text=="02:05" and clock_rect.position.x==bar.position.x and clock_rect.position.y>0 and clock_rect.end.y<bar.position.y,"Clock above route icons")
	bar.clock.hide()
	gate(bar.position.x<40 and bar.position.y>root.size.y*0.65 and bar.get_rect().end.x<root.size.x*0.60,"Route icons on bottom left")
	var panel = stage.get_node("HUD/StageCues")
	panel.set_process(false)
	panel.captions_enabled = true
	var stops := [23.5, 39.3, 72.9, 102.0]
	var expected := ["좁은 길", "숲길", "비바람", "돌계단"]
	for i in stops.size():
		stage.distance_m = stops[i]
		stage.update_checkpoints(stops[i], false)
		panel._process(0.016)
		await process_frame
		panel._process(0.016)
		gate(panel.visible and panel.label.text.begins_with(expected[i]), "Approach cue %d" % (i+1))
		gate(bar.section==i and is_equal_approx(bar.meters,stops[i]), "Current section icon %d" % (i+1))
		gate(panel.position.x>=8.0 and panel.position.x+panel.size.x<=float(panel.get_viewport_rect().size.x)-8.0 and panel.position.y>=100.0, "Cue clear of edges and stage HUD")
		panel._process(3.3)
		gate(not panel.visible, "Disappears after 3.2s")
		panel._process(0.016)
		gate(not panel.visible, "Does not repeat on standstill")
	stage.update_checkpoints(bar.STOPS[-1],false)
	gate(bar.section==4,"Flag at route finish")
	var hazards = stage.get("stage_hazards")
	if hazards != null:
		hazards.gust_phase = 1
		panel._process(0.016)
		gate(panel.visible and panel.label.text.contains("옆바람"), "Wind warning matches gameplay")
		hazards.gust_phase = 2
		hazards.gust_side = -1
		panel._process(0.016)
		gate(panel.visible and panel.label.text.contains("오른쪽으로 버티기"), "Left gust cues right recovery")
		hazards.gust_side = 1
		panel._process(0.016)
		gate(panel.visible and panel.label.text.contains("왼쪽으로 버티기"), "Right gust cues left recovery")
		hazards.gust_phase = 0
		hazards.wildlife_phase = 1
		panel._process(0.016)
		gate(panel.visible and panel.label.text.contains("덤불"), "Deer verge warning")
		hazards.wildlife_phase = 2
		panel._process(0.016)
		gate(panel.visible and panel.label.text.contains("건너는 중"), "Deer on-trail cue")
		hazards.wildlife_phase = 0
	panel.preview_stage(2)
	panel._process(0.016)
	gate(panel.visible and panel.label.text.begins_with("비바람"), "Debug stage retains its approach cue")
	stage.distance_m = 0.0
	panel._process(0.016)
	stage.distance_m = 23.5
	panel._process(0.016)
	gate(panel.visible and panel.label.text.begins_with(expected[0]), "Reset restores guidance")
	stage.player.looking = true
	panel._process(0.016)
	gate(not panel.visible, "Scenic RMB hides text")
	stage.player.looking = false
	stage.player.complete = true
	panel._process(0.016)
	gate(not panel.visible, "Finish hides text")
	stage.player.complete = false
	panel.captions_enabled = false
	if hazards != null:
		var view := root.get_camera_3d()
		hazards.wildlife_phase = 1
		hazards.wildlife_side = -1
		hazards.wildlife_origin = view.global_position - view.global_basis.x * 2.0
		panel._process(0.24)
		gate(not panel.visible and panel.edge.visible and panel.edge_mode==1 and panel.edge_side==-1, "Muted/readable by default: no wildlife caption, left edge")
		hazards.wildlife_side = 1
		hazards.wildlife_origin = view.global_position + view.global_basis.x * 2.0
		panel._process(0.24)
		gate(not panel.visible and panel.edge.visible and panel.edge_side==1, "No wildlife caption, right edge")
		hazards.wildlife_phase = 0
		hazards.gust_phase = 1
		hazards.gust_side = 1.0
		panel._process(0.24)
		gate(not panel.visible and panel.edge.visible and panel.edge_mode==2 and panel.edge_side==-1, "Wind has distinct incoming edge, no caption")
		stage.player.looking = true
		panel._process(0.24)
		gate(not panel.edge.visible, "Scenic view hides event edge")
	quit(0 if passed else 1)
