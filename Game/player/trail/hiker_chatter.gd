extends CanvasLayer
## Flavor captions only. No functional advice, calls, files outside this game, or user data.
const BANK_PATH := "res://player/trail/hiker_dialogue.json"
const DEFAULTS := {
	"queue": ["뒤에 한 분 더 오네요.", "잠깐 쉬었다 갈까요?"],
	"wait": ["잠깐만요.", "천천히 가셔도 돼요.", "저도 잠깐 쉴게요."],
	"pass": ["저 먼저 지나갈게요.", "고맙습니다!", "조심히 내려가세요."],
	"grumble": ["오늘 이 길이 왜 이렇게 막히지…", "아이고, 오늘따라 길이 밀리네…"]
}
const Course = preload("res://route.gd")
# Temperament keys follow the physical scheduler; only reviewed flavor.
const PROFILES := {
	"0": {"queue":["오늘 유독 사람이 많네요.","뒤에도 발소리가 들려요."],"wait":["휴, 잠깐 숨 좀 돌릴게요.","기다리니 땀이 식네요."],"pass":["아, 한결 낫네요. 고맙습니다.","덕분에 쭉 갈 수 있겠네요."]},
	"1": {"queue":["어쩌다 보니 같이 내려가네요.","뒤에 한 분이 붙었네요."],"wait":["저는 여기서 잠깐 서 있을게요.","발 디딜 데를 보고 있어요."],"pass":["아, 고맙습니다.","길이 좀 트이네요."]},
	"2": {"queue":["다들 천천히 내려오네요.","뒤에 한 분 더 계시네요."],"wait":["괜찮아요. 저도 쉬려던 참이에요.","여기서 잠깐 바람 쐬죠."],"pass":["고마워요. 이따 아래서 봐요.","좋은 산행 하세요."]},
	"3": {"queue":["숲이 조용하니 발소리만 나네요.","뒤에 또 누가 오시네요."],"wait":["새소리가 꽤 가까이 들리네요.","숲 냄새가 좋네요."],"pass":["먼저 내려가 볼게요.","고마워요. 길 끝에서 봬요."]}
}
const RAIN_LINES := ["바람 타고 빗물이 오네요.","나뭇잎에 비 맞는 소리네요."]
const LIFE := 1.55
const COOLDOWN := 2.65
const GRUMBLE_WAIT_S := 6.80
const MAX_PER_ENCOUNTER := 2

var bank: Dictionary = DEFAULTS.duplicate(true)
var chosen_events := {}
var profiles: Dictionary = PROFILES.duplicate(true)
var last_phrase: String = ""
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
var long_wait_s := 0.0
var held_steps := -1
var held_left := Vector3.INF
var held_right := Vector3.INF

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
		var accepted := valid_lines(loaded.get(topic,[]))
		if not accepted.is_empty():
			bank[topic] = accepted
	var overrides: Variant = loaded.get("profiles",{})
	if overrides is Dictionary:
		for role: String in PROFILES:
			if overrides.get(role) is not Dictionary:
				continue
			for topic: String in DEFAULTS:
				var accepted := valid_lines(overrides[role].get(topic,[]))
				if not accepted.is_empty():
					profiles[role][topic] = accepted

func valid_lines(entries: Variant) -> Array[String]:
	var accepted: Array[String] = []
	if entries is not Array:
		return accepted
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
	return accepted

func context_line(event: String, role: int, actor: Node3D) -> String:
	var options: Array = profiles.get(str(role),{}).get(event,bank[event])
	# Rain flavor only when the actual rain is active where this walker stands.
	if event=="wait" and -actor.global_position.z>=Course.STORM and scene_root.rain.emitting:
		options = RAIN_LINES
	var pick := posmod(role+displayed_total,options.size())
	if options.size()>1 and options[pick]==last_phrase:
		pick = posmod(pick+1,options.size())
	return String(options[pick])

func reset_encounter(clear_counters := false) -> void:
	lines_in_encounter = 0
	long_wait_s = 0.0
	held_steps = -1
	held_left = Vector3.INF
	held_right = Vector3.INF
	chosen_events.clear()
	event_name = ""
	cooldown = 0.0
	remaining = 0.0
	speaker = null
	panel.hide()
	if clear_counters:
		displayed_total = 0
		last_phrase = ""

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
	caption.text = context_line(event,profile,actor)
	last_phrase = caption.text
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
	var head := actor.global_position+Vector3.UP*0.68
	if rear.visible and rear.modulate.a>0.35 and rear.size.x<extent.x*0.52:
		var lens: Camera3D = rear.lens
		var dim := Vector2(rear.buffer.size)
		if not lens.is_position_behind(head) and dim.x>0.0 and dim.y>0.0:
			var tiny := lens.unproject_position(head)
			if Rect2(Vector2(8,8),dim-Vector2(16,16)).has_point(tiny):
				var projected_x: float = rear.feed.global_position.x+(tiny.x/dim.x)*rear.feed.size.x
				return Vector2(clampf(projected_x+57.0,rear.position.x+56.0,rear.position.x+rear.size.x),rear.position.y-7.0)
	var camera := vp.get_camera_3d()
	if camera == null:
		return Vector2.INF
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

func observe_long_wait(delta: float) -> void:
	var hiker = get_parent()
	var walker = scene_root.player
	var grounded_wait: bool = walker.initialized and not walker.complete and not walker.stumble and not walker.holding and walker.phase==walker.Phase.READY and hiker.state==hiker.State.WAIT and hiker.temperament==0 and not hiker.wildlife_waiting and hiker.active_bay.get("index",-1)>=0 and hiker.nearby()
	if not grounded_wait or not walker.contacts[0].supported or not walker.contacts[1].supported:
		long_wait_s = 0.0
		held_steps = -1
		return
	var left: Vector3 = walker.contacts[0].position
	var right: Vector3 = walker.contacts[1].position
	if held_steps!=walker.steps or left.distance_to(held_left)>0.022 or right.distance_to(held_right)>0.022:
		long_wait_s = 0.0
		held_steps = walker.steps
		held_left = left
		held_right = right
	long_wait_s += delta
	if long_wait_s>=GRUMBLE_WAIT_S:
		try_event("grumble",hiker.actor.body,hiker.temperament)

func tick(delta: float) -> void:
	cooldown = maxf(0.0,cooldown-delta)
	remaining = maxf(0.0,remaining-delta)
	observe_long_wait(delta)
	if remaining<=0.0 or not is_instance_valid(speaker) or not speaker.is_visible_in_tree():
		panel.hide()
		return
	var at := anchor_for(speaker)
	if at.is_finite():
		refresh_position(at)
	else:
		panel.hide()