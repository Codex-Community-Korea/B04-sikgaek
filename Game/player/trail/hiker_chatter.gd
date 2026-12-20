extends CanvasLayer
## Flavor captions only. No functional advice, calls, files outside this game, or user data.
const BANK_PATH := "res://player/trail/hiker_dialogue.json"
const DEFAULTS := {
	"queue": ["뒤에 한 분 더 오네요.", "잠깐 쉬었다 갈까요?"],
	"wait": ["잠깐만요.", "천천히 가셔도 돼요.", "저도 잠깐 쉴게요."],
	"pass": ["저 먼저 지나갈게요.", "고맙습니다!", "조심히 내려가세요."]
}
const LIFE := 1.55
const COOLDOWN := 2.65
const MAX_PER_ENCOUNTER := 2

var bank: Dictionary = DEFAULTS.duplicate(true)
var chosen_events := {}
var caption := Label.new()
var panel := PanelContainer.new()
var text_guard := RegEx.new()
var muted := false
var displayed_total := 0
var lines_in_encounter := 0
var event_name := ""
var remaining := 0.0
var cooldown := 0.0
var speaker: Node3D
var scene_root: Node

func setup(world: Node) -> void:
	scene_root = world
	layer = 11
	muted = "--no-hiker-chatter" in OS.get_cmdline_user_args()
	text_guard.compile("^[가-힣ㄱ-ㅎㅏ-ㅣ .,!?…·~]{1,24}$")
	load_optional_bank()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color("1b2929f0")
	paper.border_color = Color("9aaea0")
	paper.set_border_width_all(1)
	paper.set_corner_radius_all(5)
	paper.content_margin_left = 9
	paper.content_margin_right = 9
	paper.content_margin_top = 5
	paper.content_margin_bottom = 5
	panel.add_theme_stylebox_override("panel",paper)
	add_child(panel)
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.add_theme_font_size_override("font_size",15)
	caption.add_theme_color_override("font_color",Color("f1f3dd"))
	var korean := SystemFont.new()
	korean.font_names = PackedStringArray(["Malgun Gothic","Noto Sans CJK KR"])
	caption.add_theme_font_override("font",korean)
	panel.add_child(caption)
	panel.hide()

func load_optional_bank() -> void:
	if not FileAccess.file_exists(BANK_PATH):
		return
	var loaded: Variant = JSON.parse_string(FileAccess.get_file_as_string(BANK_PATH))
	if loaded is not Dictionary:
		return
	for topic: String in DEFAULTS:
		var entries: Variant = loaded.get(topic,[])
		if entries is not Array:
			continue
		var accepted: Array[String] = []
		for entry: Variant in entries:
			if entry is not String:
				continue
			var line: String = entry.strip_edges()
			if line.contains("\n") or line.contains("\r") or text_guard.search(line)==null:
				continue
			if not accepted.has(line):
				accepted.append(line)
			if accepted.size()>=8:
				break
		if not accepted.is_empty():
			bank[topic] = accepted

func reset_encounter(clear_counters := false) -> void:
	lines_in_encounter = 0
	chosen_events.clear()
	event_name = ""
	cooldown = 0.0
	remaining = 0.0
	speaker = null
	panel.hide()
	if clear_counters:
		displayed_total = 0

func try_event(event: String, actor: Node3D, profile: int) -> void:
	if muted or not bank.has(event) or cooldown>0.0 or lines_in_encounter>=MAX_PER_ENCOUNTER or chosen_events.has(event):
		return
	if not actor.is_visible_in_tree():
		return
	var place := anchor_for(actor)
	if not place.is_finite():
		return
	event_name = event
	speaker = actor
	var candidates: Array = bank[event]
	caption.text = String(candidates[posmod(profile+(displayed_total*2),candidates.size())])
	chosen_events[event] = true
	displayed_total += 1
	lines_in_encounter += 1
	cooldown = COOLDOWN
	remaining = LIFE
	refresh_position(place)

func anchor_for(actor: Node3D) -> Vector2:
	var vp := get_viewport()
	var extent := vp.get_visible_rect().size
	var rear = scene_root.rear_monitor
	if rear.visible and rear.modulate.a>0.35 and rear.size.x<extent.x*0.52:
		return Vector2(rear.position.x+rear.size.x,rear.position.y-7.0)
	var camera := vp.get_camera_3d()
	if camera == null:
		return Vector2.INF
	var head := actor.global_position+Vector3.UP*0.78
	if camera.is_position_behind(head):
		return Vector2.INF
	var at := camera.unproject_position(head)
	if not Rect2(Vector2(12,45),extent-Vector2(24,72)).has_point(at):
		return Vector2.INF
	return at+Vector2(62,-11)

func refresh_position(at: Vector2) -> void:
	panel.reset_size()
	var fit := panel.get_combined_minimum_size()
	var extent := get_viewport().get_visible_rect().size
	panel.position = Vector2(clampf(at.x-fit.x,6.0,maxf(6.0,extent.x-fit.x-6.0)),clampf(at.y-fit.y,39.0,extent.y-fit.y-6.0))
	panel.modulate.a = minf(smoothstep(0.0,0.16,LIFE-remaining),smoothstep(0.0,0.21,remaining))
	panel.show()

func tick(delta: float) -> void:
	cooldown = maxf(0.0,cooldown-delta)
	remaining = maxf(0.0,remaining-delta)
	if remaining<=0.0 or not is_instance_valid(speaker) or not speaker.is_visible_in_tree():
		panel.hide()
		return
	var at := anchor_for(speaker)
	if at.is_finite():
		refresh_position(at)
	else:
		panel.hide()