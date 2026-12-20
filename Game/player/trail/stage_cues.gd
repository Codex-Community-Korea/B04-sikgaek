extends PanelContainer

# Guidance appears only at the first approach or while a real hazard is active.
const Course = preload("res://route.gd")
const ENTRY_METERS := [Course.NARROW_START - 0.45, Course.FOREST, Course.STORM, Course.STAIRS]
const ENTRY_CUES := [
	"좁은 길 · 넓은 곳에서 비켜주기",
	"숲길 · 고라니가 지나가면 잠깐 멈추기",
	"비바람 · 몸이 밀리는 반대쪽으로 버티기",
	"돌계단 · 발바닥 절반 이상 올려 딛기",
]
const WARM := Color("ffdbab")
const COOL := Color("c2e8f2")
var scene_root: Node
var label: Label
var entry_seen: Array[bool] = [false, false, false, false]
var hint_time := 0.0
var entry_tip := ""
var last_distance := 0.0

func _ready():
	scene_root = get_parent().get_parent()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var background := StyleBoxFlat.new()
	background.bg_color = Color(0.06, 0.10, 0.12, 0.85)
	background.border_color = Color(0.55, 0.64, 0.62, 0.45)
	background.set_border_width_all(1)
	background.set_corner_radius_all(5)
	background.content_margin_left = 13.0
	background.content_margin_right = 13.0
	background.content_margin_top = 6.0
	background.content_margin_bottom = 6.0
	add_theme_stylebox_override("panel", background)
	label = Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Malgun Gothic", "Noto Sans CJK KR"])
	font.font_weight = 600
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", 15)
	add_child(label)
	hide()

# Reuse the same briefing when explicit developer checkpoints skip an entry.
func preview_stage(index: int):
	if index < 0 or index >= ENTRY_CUES.size():
		return
	entry_seen[index] = true
	entry_tip = ENTRY_CUES[index]
	hint_time = 3.2
func _process(delta: float):
	var player = scene_root.get_node("Player")
	if not player.initialized or scene_root.intro > 0.0 or scene_root.tour.active or player.complete:
		hide()
		return
	var d: float = scene_root.distance_m
	if d < 1.0 and last_distance > 2.0:
		entry_seen.fill(false)
		hint_time = 0.0
		entry_tip = ""
	last_distance = d
	for i in ENTRY_METERS.size():
		var at: float = ENTRY_METERS[i]
		if not entry_seen[i] and d >= at:
			entry_seen[i] = true
			if d < at + 2.0:
				entry_tip = ENTRY_CUES[i]
				hint_time = 3.2
	hint_time = maxf(0.0, hint_time - delta)
	var text := entry_tip if hint_time > 0.0 else ""
	var tint := Color("edf0df")
	var events = scene_root.get("stage_hazards")
	if events != null and is_instance_valid(events):
		var gust_phase = events.get("gust_phase")
		var wildlife_phase = events.get("wildlife_phase")
		if gust_phase == 1:
			text = "옆바람이 불어옵니다"
			tint = COOL
		elif gust_phase == 2:
			var side = events.get("gust_side")
			text = "왼쪽으로 밀려요 · 오른쪽으로 버티기" if side == -1 else "오른쪽으로 밀려요 · 왼쪽으로 버티기"
			tint = COOL
		elif wildlife_phase == 1:
			text = "덤불에서 고라니가 나와요"
			tint = WARM
		elif wildlife_phase == 2:
			text = "고라니가 건너는 중 · 잠깐 멈추기"
			tint = WARM
	if player.looking or player.stumble or text.is_empty():
		hide()
		return
	if label.text != text:
		label.text = text
		label.add_theme_color_override("font_color", tint)
		reset_size()
	# Top center, beneath clock and progress; never covers the boots or PiP.
	position = Vector2(floorf((get_viewport_rect().size.x - size.x) * 0.5), 105.0)
	show()
