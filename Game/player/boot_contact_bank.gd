extends RefCounted
## Own the player boot WAV bank. No foliage here; NPC and weather are separate.
const BASE := "res://assets/audio/rock_steps/"
const STONE_COUNT := 6
const GRAVEL_COUNT := 4
const STONE_ORDER := [0,3,1,4,2,5]
const GRAVEL_ORDER := [2,0,3,1]
const MICRO_PITCH := [0.99,1.021,0.978,1.012,0.967,1.003,1.028]
const MICRO_DB := [-0.3,0.35,-0.7,0.0,0.55,-0.9,0.25]
static var stone: Array[AudioStreamWAV] = []
static var gravel: Array[AudioStreamWAV] = []

static func prepare() -> void:
	if not stone.is_empty():
		return
	for family: String in ["stone","gravel"]:
		var n := STONE_COUNT if family=="stone" else GRAVEL_COUNT
		var bank := stone if family=="stone" else gravel
		for i in n:
			var path := BASE+("%s_%02d.wav" % [family,i+1])
			var clip: AudioStreamWAV = load(path) as AudioStreamWAV if ResourceLoader.exists(path) else null
			bank.append(clip)

static func sample(gravel_contact: bool, count: int) -> AudioStreamWAV:
	prepare()
	return gravel[GRAVEL_ORDER[posmod(count,GRAVEL_COUNT)]] if gravel_contact else stone[STONE_ORDER[posmod(count,STONE_COUNT)]]

static func pitch(contact: int, wet: bool) -> float:
	var base: float = MICRO_PITCH[posmod(contact,MICRO_PITCH.size())]
	return base-0.035 if wet else base

static func gain(contact: int, gravel_contact: bool, wet: bool) -> float:
	var base := -5.6 if gravel_contact else -4.8
	return base + float(MICRO_DB[posmod(contact,MICRO_DB.size())])-(0.65 if wet else 0.0)