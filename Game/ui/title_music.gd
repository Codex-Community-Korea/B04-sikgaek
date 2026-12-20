extends AudioStreamPlayer
## Short title-only excerpt. Master shares the existing title volume/mute.
const LENGTH: float = 25.0
const NOMINAL: float = -26.0
var title: Control

func _ready() -> void:
	title = get_parent() as Control
	title.visibility_changed.connect(_sync_to_title)
	_sync_to_title()

func _sync_to_title() -> void:
	if not title.is_visible_in_tree():
		stop()
		set_process(false)
		return
	volume_db = NOMINAL
	play()
	set_process(true)

func _process(_delta: float) -> void:
	var seconds_left: float = LENGTH - get_playback_position()
	if not playing or seconds_left <= 0.10:
		stop()
		set_process(false)
		return
	volume_db = NOMINAL + linear_to_db(clampf(seconds_left / 3.0, 0.01, 1.0))
