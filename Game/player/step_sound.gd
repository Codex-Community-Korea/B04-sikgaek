extends RefCounted

static func make_sound() -> AudioStreamWAV:
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = 22050
	var data := PackedByteArray()
	data.resize(11024)
	var rng := RandomNumberGenerator.new()
	rng.seed = 78
	var low := 0.0
	for i in range(5512):
		var t := float(i) / sound.mix_rate
		low = lerpf(low, rng.randf_range(-1, 1), 0.23)
		var tap := sin(TAU * (98 - 145 * t) * t) * exp(-28 * t)
		var grit := low * (exp(-35*t) + 0.5 * exp(-50 * absf(t - 0.054)))
		data.encode_s16(i*2, int(clampf(0.55 * tap + grit, -1, 1) * 29000))
	sound.data = data
	return sound

static func pulse() -> AudioStreamWAV:
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = 22050
	var data := PackedByteArray()
	data.resize(14400)
	for i in 7200:
		var t := float(i)/sound.mix_rate
		var envelope := exp(-absf(t-0.04)*48)+0.54*exp(-absf(t-0.175)*51)
		data.encode_s16(i*2,int(sin(TAU*79*t)*envelope*26000))
	sound.data = data
	return sound

# Single close brush-and-leaf flourish, not a wildlife vocalization.
# Endpoint envelopes keep the procedural one-shot free of start/stop clicks.
static func wildlife() -> AudioStreamWAV:
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = 22050
	var count := int(sound.mix_rate * 0.52)
	var data := PackedByteArray()
	data.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20043
	var smooth := 0.0
	var slow := 0.0
	for i in count:
		var t := float(i) / sound.mix_rate
		var raw := rng.randf_range(-1.0,1.0)
		smooth = lerpf(smooth,raw,0.16)
		slow = lerpf(slow,raw,0.037)
		var attack := smoothstep(0.0,0.033,t)
		var end := 1.0-smoothstep(0.35,0.519,t)
		var brushes := 0.60*exp(-absf(t-0.08)*17.0) + 0.84*exp(-absf(t-0.17)*25.0) + 0.59*exp(-absf(t-0.295)*19.0)
		var leaf := 0.50*(raw-smooth)+0.64*(smooth-slow)
		var twig := 0.09*sin(TAU*(245.0*t-67.0*t*t))*exp(-absf(t-0.189)*80.0)
		data.encode_s16(i*2,int(clampf((leaf*brushes+twig)*attack*end,-0.86,0.86)*25000.0))
	sound.data = data
	return sound


const FOREST_COUNT := 22
const FOREST_BASE := "res://assets/audio/forest_steps/footstep_forest_%02d.wav"
# Peaks from the checked-in team timings.csv. Leave the source audio untouched.
const FOREST_PEAKS_DB := [-2.81,-5.21,-6.77,-1.31,-5.53,-6.32,-3.21,-3.44,-4.02,-3.29,-4.56,-1.72,-3.23,-5.37,-3.59,-4.35,-4.50,-1.85,-4.51,-3.22,-1.39,-3.48]
static var forest_bank: Array[AudioStreamWAV] = []

static func prepare_forest_bank():
	if not forest_bank.is_empty():
		return
	forest_bank.resize(FOREST_COUNT)
	for i in FOREST_COUNT:
		var location := FOREST_BASE % (i+1)
		if ResourceLoader.exists(location):
			forest_bank[i] = load(location) as AudioStreamWAV

static func forest_step(contact_count: int) -> AudioStreamWAV:
	prepare_forest_bank()
	return forest_bank[posmod(contact_count * 7, FOREST_COUNT)]

static func forest_volume_db(contact_count: int) -> float:
	# Match nominal source peaks to -12 dBFS before 3D attenuation.
	return -12.0-FOREST_PEAKS_DB[posmod(contact_count * 7, FOREST_COUNT)]

