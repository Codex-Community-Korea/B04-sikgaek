extends CanvasLayer
## Flavor only. Local lines are immediate, and the optional relay never drives movement.
const HostedDialogue := preload("res://player/trail/portable_dialogue_session.gd")
const BANK_PATH := "res://player/trail/hiker_dialogue.json"
const DEFAULTS := {
	"queue": ["뒤에 한 분 더 오네요.", "잠깐 쉬었다 갈까요?"],
	"wait": ["잠깐만요.", "천천히 가셔도 돼요.", "저도 잠깐 쉴게요."],
	"pass": ["저 먼저 지나갈게요.", "고맙습니다!", "조심히 내려가세요."],
	"grumble": ["하아… 또 막히네.", "아, 진짜 한 발을 못 가네.", "이러다 해 지겠네…"],
	"brush": ["앗, 죄송해요.", "어이쿠, 어깨가…"]
}
const Course = preload("res://route.gd")
# Temperament keys follow the physical scheduler; only reviewed flavor.
const PROFILES := {
	"0": {"brush":["아, 진짜 좁네…","아이, 어깨야!","어휴, 좀…"],"queue":["오늘 유독 사람이 많네요.","뒤에도 발소리가 들려요."],"wait":["휴, 잠깐 숨 좀 돌릴게요.","기다리니 땀이 식네요."],"pass":["잠깐 실례합니다.","먼저 갈게요."]},
	"1": {"queue":["어쩌다 보니 같이 내려가네요.","뒤에 한 분이 붙었네요."],"wait":["저는 여기서 잠깐 서 있을게요.","발 디딜 데를 보고 있어요."],"pass":["아, 고맙습니다.","길이 좀 트이네요."]},
	"2": {"queue":["다들 천천히 내려오네요.","뒤에 한 분 더 계시네요."],"wait":["괜찮아요. 저도 쉬려던 참이에요.","여기서 잠깐 바람 쐬죠."],"pass":["고마워요. 이따 아래서 봐요.","좋은 산행 하세요."]},
	"3": {"queue":["숲이 조용하니 발소리만 나네요.","뒤에 또 누가 오시네요."],"wait":["새소리가 꽤 가까이 들리네요.","숲 냄새가 좋네요."],"pass":["먼저 내려가 볼게요.","고마워요. 길 끝에서 봬요."]}
}
const RAIN_LINES := ["바람 타고 빗물이 오네요.","나뭇잎에 비 맞는 소리네요."]
const LIFE := 1.55
const COOLDOWN := 2.65
const GRUMBLE_WAIT_S := 3.15
const MAX_PER_ENCOUNTER := 2
const LOOPBACK_URL := "http://127.0.0.1:8765/dialogue"
const LOOPBACK_LIMIT := 0.80
const LOOPBACK_EVENTS := ["queue","wait","pass","grumble","brush"]
const ROLE_KEYS := ["brisk","calm","calm","reserved"]
const BLOCKED_GUIDANCE := ["왼쪽","오른쪽","누르","화면","키를","밟으","뛰어","피하","따라와"]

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

var hosted_dialogue := false
var caption_life := LIFE
var loopback: HTTPRequest
var loopback_token := ""
var loopback_enabled := false
var loopback_sent := 0
var loopback_applied := 0
var _caption_epoch := 0
var _pending_epoch := -1
var _pending_actor := 0
var _pending_started_ms := 0

func setup(world: Node) -> void:
	scene_root = world
	layer = 11
	muted = "--no-hiker-chatter" in OS.get_cmdline_user_args()
	text_guard.compile("^[가-힣ㄱ-ㅎㅏ-ㅣ .,!?…·~]{1,24}$")
	load_optional_bank()
	setup_loopback()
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

func setup_loopback() -> void:
	if muted:
		return
	hosted_dialogue = HostedDialogue.enabled()
	if not hosted_dialogue:
		if "--ai-hiker-chatter" not in OS.get_cmdline_user_args():
			return
		# The game receives only the local handshake token, never a provider key.
		var token := OS.get_environment("HASAN_DIALOGUE_TOKEN")
		var gate := RegEx.new()
		gate.compile("^[A-Za-z0-9_-]{24,128}$")
		if gate.search(token)==null or token.contains("\n") or token.contains("\r"):
			return
		loopback_token = token
	loopback = HTTPRequest.new()
	loopback.name = "OptionalLoopbackDialogue"
	loopback.timeout = HostedDialogue.TIMEOUT if hosted_dialogue else LOOPBACK_LIMIT
	loopback.max_redirects = 0
	loopback.body_size_limit = HostedDialogue.REQUEST_BYTES
	loopback.use_threads = true
	add_child(loopback)
	loopback.request_completed.connect(receive_loopback)
	loopback_enabled = true

func clear_pending_loopback() -> void:
	if _pending_epoch>=0 and is_instance_valid(loopback):
		loopback.cancel_request()
	_pending_epoch = -1
	_pending_actor = 0
	_pending_started_ms = 0

func ask_loopback(event: String, role: int, actor: Node3D) -> void:
	if not loopback_enabled or event not in LOOPBACK_EVENTS or role<0 or role>=ROLE_KEYS.size():
		return
	if hosted_dialogue and _pending_epoch>=0:
		return
	clear_pending_loopback()
	var weather := "clear"
	var distance := -actor.global_position.z
	if scene_root.rain.emitting and distance>=Course.STORM:
		weather = "rain"
	elif scene_root.stage_hazards.gust_phase>0 and distance>=Course.STORM:
		weather = "wind"
	var wait := "none" if event in ["pass","brush"] else ("long" if event=="grumble" else "brief")
	var payload := {"event":event,"temperament":ROLE_KEYS[role],"weather":weather,"wait":wait}
	var headers := PackedStringArray(["Content-Type: application/json","Accept: application/json","Authorization: Bearer "+loopback_token])
	var url: String = LOOPBACK_URL
	if hosted_dialogue:
		headers=HostedDialogue.request_headers_if_ready()
		if headers.is_empty():
			return
		url=HostedDialogue.ENDPOINT
	_pending_epoch = _caption_epoch
	_pending_actor = actor.get_instance_id()
	_pending_started_ms = Time.get_ticks_msec()
	var err := loopback.request(url,headers,HTTPClient.METHOD_POST,JSON.stringify(payload))
	if err==OK:
		loopback_sent += 1
	else:
		clear_pending_loopback()

func decode_loopback_line(text: String) -> String:
	var content: Variant = JSON.parse_string(text)
	if content is not Dictionary or content.size()!=1 or not content.has("line") or content.line is not String:
		return ""
	var phrase: String = content.line
	if phrase!=phrase.strip_edges() or phrase.contains("\r") or phrase.contains("\n") or phrase.contains("  ") or text_guard.search(phrase)==null:
		return ""
	for cue: String in BLOCKED_GUIDANCE:
		if phrase.contains(cue):
			return ""
	return phrase

func receive_loopback(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var epoch := _pending_epoch
	var actor_id := _pending_actor
	var started := _pending_started_ms
	_pending_epoch = -1
	_pending_actor = 0
	_pending_started_ms = 0
	if hosted_dialogue and epoch>=0:
		HostedDialogue.report_response(code)
	var deadline: float = HostedDialogue.TIMEOUT if hosted_dialogue else LOOPBACK_LIMIT
	var min_read: float = 0.45 if hosted_dialogue else LIFE-LOOPBACK_LIMIT
	if result!=HTTPRequest.RESULT_SUCCESS or code!=200 or body.size()>HostedDialogue.REQUEST_BYTES or epoch!=_caption_epoch or epoch<0 or not panel.visible or remaining<min_read or Time.get_ticks_msec()-started>int(deadline*1000.0):
		return
	if not is_instance_valid(speaker) or speaker.get_instance_id()!=actor_id or not speaker.is_visible_in_tree() or not anchor_for(speaker).is_finite():
		return
	var hiker = get_parent()
	if hiker.wildlife_waiting or scene_root.player.stumble:
		return
	var crossing := event_name in ["pass","brush"]
	if crossing and (hiker.state!=hiker.State.PASSING or hiker.actor.body!=speaker):
		return
	if not crossing and hiker.state!=hiker.State.WAIT:
		return
	var phrase := decode_loopback_line(body.get_string_from_utf8())
	if phrase.is_empty():
		return
	caption.text = phrase
	last_phrase = phrase
	loopback_applied += 1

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
	clear_pending_loopback()
	_caption_epoch += 1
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
		loopback_sent = 0
		loopback_applied = 0
		last_phrase = ""

func try_event(event: String, actor: Node3D, profile: int) -> void:
	if muted or not bank.has(event) or chosen_events.has(event):
		return
	# A real shoulder impact may interrupt chatter. Grumbling gets one beat
	# even if the two quieter lines have already played.
	if event!="brush" and (cooldown>0.0 or (event!="grumble" and lines_in_encounter>=MAX_PER_ENCOUNTER)):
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
	caption_life = (HostedDialogue.TIMEOUT+0.50) if hosted_dialogue and HostedDialogue.enabled() else LIFE
	remaining = caption_life
	_caption_epoch += 1
	refresh_position(place)
	ask_loopback(event,profile,actor)

func anchor_for(actor: Node3D) -> Vector2:
	var vp := get_viewport()
	var extent := vp.get_visible_rect().size
	var rear = scene_root.rear_monitor
	if extent.x<=24 or extent.y<=72:
		return Vector2.INF
	var head := actor.to_global(Vector3(0,0.68,0))
	if rear.visible and rear.modulate.a>0.35 and rear.size.x<extent.x*0.52:
		var lens: Camera3D = rear.lens
		var dim := Vector2(rear.buffer.size)
		if not lens.is_position_behind(head) and dim.x>0.0 and dim.y>0.0:
			var tiny := lens.unproject_position(head)
			if Rect2(Vector2(8,8),dim-Vector2(16,16)).has_point(tiny):
				var projected_x: float = rear.feed.global_position.x+(tiny.x/dim.x)*rear.feed.size.x
				return Vector2(projected_x,rear.position.y-7.0)
	var camera := vp.get_camera_3d()
	if camera == null:
		return Vector2.INF
	if camera.is_position_behind(head):
		return Vector2.INF
	var at := camera.unproject_position(head)
	if not Rect2(Vector2(12,45),extent-Vector2(24,72)).has_point(at):
		return Vector2.INF
	var crown := camera.unproject_position(actor.to_global(Vector3(0,0.84,0)))
	return crown-Vector2(0,7)

func refresh_position(at: Vector2) -> void:
	panel.reset_size()
	var fit := panel.get_combined_minimum_size()
	var extent := get_viewport().get_visible_rect().size
	var left := at.x-fit.x*0.5
	# Keep the text off the cap if the speaker reaches the HUD at the top.
	var beside := at.x+42.0 if at.x<extent.x*0.5 else at.x-fit.x-42.0
	left = lerpf(beside,left,smoothstep(42.0,78.0,at.y-fit.y))
	panel.position = Vector2(clampf(left,6.0,maxf(6.0,extent.x-fit.x-6.0)),clampf(at.y-fit.y,48.0,maxf(48.0,extent.y-fit.y-6.0)))
	panel.modulate.a = minf(smoothstep(0.0,0.16,caption_life-remaining),smoothstep(0.0,0.21,remaining))
	panel.show()

func observe_long_wait(delta: float) -> void:
	var hiker = get_parent()
	var walker = scene_root.player
	var grounded_wait: bool = walker.initialized and not walker.complete and not walker.stumble and not walker.holding and walker.phase==walker.Phase.READY and hiker.state==hiker.State.WAIT and hiker.temperament==0 and not hiker.wildlife_waiting and hiker.nearby()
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
