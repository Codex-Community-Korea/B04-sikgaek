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
