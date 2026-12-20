extends RefCounted
## One authored body-contact effect; no music, voice, or external assets.
## The little grit release uses the two existing CC0 Fission9 boot banks.
const Boots = preload("res://player/boot_contact_bank.gd")
const RATE := 44100
const LENGTH := 0.478
const PEAK_DBFS := -11.8

static func pcm(clip: AudioStreamWAV, data: PackedByteArray, at: float) -> float:
	if clip==null or data.is_empty() or at<0.0:
		return 0.0
	var index := at*float(clip.mix_rate)
	var i := floori(index)
	if (i+1)*2+1>=data.size():
		return 0.0
	return lerpf(float(data.decode_s16(i*2)),float(data.decode_s16((i+1)*2)),index-float(i))/32768.0

static func make() -> AudioStreamWAV:
	var stone: AudioStreamWAV = Boots.sample(false,1)
	var gravel: AudioStreamWAV = Boots.sample(true,3)
	var hard := stone.data if stone!=null else PackedByteArray()
	var rough := gravel.data if gravel!=null else PackedByteArray()
	var count := roundi(float(RATE)*LENGTH)
	var waveform := PackedFloat32Array()
	waveform.resize(count)
	var peak := 0.0
	var body_low := 0.0
	var gravel_mid := 0.0
	var gravel_low := 0.0
	for i in count:
		var t := float(i)/float(RATE)
		# One compressed mass contact, then a lower level sole/clothing release.
		# No repeating stomp and no impact at the moment an ordinary skid starts.
		var thud := (0.62*sin(TAU*(86.0*t-61.0*t*t))+0.28*sin(TAU*(143.0*t-104.0*t*t)))*exp(-22.0*t)
		var strike := pcm(stone,hard,0.017+t*0.79)
		body_low = lerpf(body_low,strike,0.087)
		var release_t := t-0.054
		var roll := pcm(gravel,rough,0.108+release_t*0.83) if release_t>0.0 else 0.0
		gravel_mid = lerpf(gravel_mid,roll,0.19)
		gravel_low = lerpf(gravel_low,roll,0.022)
		var release_env := smoothstep(0.0,0.035,release_t)*(1.0-smoothstep(0.17,0.35,release_t))
		var end := 1.0-smoothstep(0.35,LENGTH,t)
		var sample := (0.65*thud+0.87*body_low+0.67*(gravel_mid-gravel_low)*release_env)*smoothstep(0.0,0.008,t)*end
		waveform[i] = sample
		peak = maxf(peak,absf(sample))
	var bytes := PackedByteArray()
	bytes.resize(count*2)
	var gain := db_to_linear(PEAK_DBFS)/maxf(0.00001,peak)
	for i in count:
		bytes.encode_s16(i*2,roundi(waveform[i]*gain*32767.0))
	var effect := AudioStreamWAV.new()
	effect.format = AudioStreamWAV.FORMAT_16_BITS
	effect.mix_rate = RATE
	effect.data = bytes
	effect.resource_name = "Shoulder contact and material release"
	return effect