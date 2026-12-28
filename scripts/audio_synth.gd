class_name SFAmbience
extends Node
## Audio synthesis: the city's soundscape is generated at runtime as looping 16-bit PCM streams, so
## the project ships no audio files for it. Layers: a city hum with swells and far-off car horns,
## wind, and rain that fades in when the wet-street weather toggle is on. Everything is deterministic
## (fixed seeds) and looped seamlessly by crossfading the tail into the head.

const RATE := 11025

var city: SFCity
var player: SFPlayer
var _city_player := AudioStreamPlayer.new()
var _wind_player := AudioStreamPlayer.new()
var _rain_player := AudioStreamPlayer.new()
var _rain := false
var _night := false
var _quality := "high"
var _rain_db := -60.0


func setup(city_: SFCity, player_: SFPlayer) -> void:
	city = city_
	player = player_
	for p in [_wind_player, _city_player, _rain_player]:
		p.bus = &"Master"
		add_child(p)
	_city_player.stream = _make_city()
	_wind_player.stream = _make_wind()
	_rain_player.stream = _make_rain()
	_city_player.volume_db = -10.0
	_wind_player.volume_db = -17.0
	_rain_player.volume_db = -60.0
	_city_player.play()
	_wind_player.play()


func set_rain(on: bool) -> void:
	_rain = on


func set_night(on: bool) -> void:
	_night = on


func set_quality(value: String) -> void:
	_quality = value


func _process(delta: float) -> void:
	if _city_player.stream == null:
		return
	# rain fades in and out smoothly; the rain voice is only mixed while it can be heard
	var want_rain := -5.0 if _rain else -60.0
	if _rain and not _rain_player.playing:
		_rain_player.volume_db = _rain_db
		_rain_player.play()
	_rain_db = move_toward(_rain_db, want_rain, delta * (80.0 if _rain else 30.0))
	if _rain_player.playing:
		_rain_player.volume_db = _rain_db
		if not _rain and _rain_db <= -58.0:
			_rain_player.stop()
	# the city is quieter and the wind more present at night; low graphics trim the wind layer
	var city_db := -12.0 if _night else -10.0
	var wind_db := -13.0 if _night else -17.0
	if _quality == "low":
		wind_db -= 7.0
	_city_player.volume_db = move_toward(_city_player.volume_db, city_db, delta * 8.0)
	_wind_player.volume_db = move_toward(_wind_player.volume_db, wind_db, delta * 8.0)


## Turns a mono float array (range about -1..1) into a looping 16-bit PCM AudioStreamWAV.
static func _wav(samples: PackedFloat32Array, n: int) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in n:
		bytes.encode_s16(i * 2, clampi(roundi(samples[i] * 32767.0), -32768, 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = bytes
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = n
	return wav


## Crossfades the extra `fade` tail samples into the head, so the loop point is seamless.
static func _loopify(raw: PackedFloat32Array, n: int, fade: int) -> PackedFloat32Array:
	for i in fade:
		var w := float(i) / float(fade)
		raw[i] = raw[i] * w + raw[n + i] * (1.0 - w)
	raw.resize(n)
	return raw


## City hum: two-stage low-passed traffic rumble, a mid-band wash of tyres and engines with slow
## swells, and two distant horns tuned a major third apart. Slow oscillators are advanced by a fixed
## rotation per sample instead of calling sin() every time, which keeps synthesis fast in GDScript.
static func _make_city() -> AudioStreamWAV:
	const SECONDS := 3.2
	const FADE := 0.35
	var n := int(SECONDS * RATE)
	var fade := int(FADE * RATE)
	var total := n + fade
	var raw := PackedFloat32Array()
	raw.resize(total)
	var rng := RandomNumberGenerator.new()
	rng.seed = 0x5F0C17
	var rumble := 0.0
	var rumble2 := 0.0
	var wash := 0.0
	var slow := 0.0
	var k := TAU / float(n)
	var a_s := sin(0.4)
	var a_c := cos(0.4)
	var a_ds := sin(k * 2.0)
	var a_dc := cos(k * 2.0)
	var b_s := sin(2.1)
	var b_c := cos(2.1)
	var b_ds := sin(k * 3.0)
	var b_dc := cos(k * 3.0)
	for i in total:
		var white := rng.randf() * 2.0 - 1.0
		rumble += (white - rumble) * 0.018
		rumble2 += (rumble - rumble2) * 0.05
		wash += (white - wash) * 0.16
		slow += (wash - slow) * 0.02
		var swell_a := 0.72 + 0.28 * a_s
		var swell_b := 0.78 + 0.22 * b_s
		raw[i] = (rumble2 * 12.0 * (0.65 + 0.35 * swell_b) + (wash - slow) * 0.5 * swell_a) * 0.3
		var next_a := a_s * a_dc + a_c * a_ds
		a_c = a_c * a_dc - a_s * a_ds
		a_s = next_a
		var next_b := b_s * b_dc + b_c * b_ds
		b_c = b_c * b_dc - b_s * b_ds
		b_s = next_b
	# two far-off car horns, tuned a major third apart like most real horns, overlaid on the bed
	for horn in [[0.55, 349.2, 440.0], [2.05, 293.7, 370.0]]:
		var start := int(float(horn[0]) * RATE)
		var length := int(0.42 * RATE)
		var f1 := TAU * float(horn[1]) / RATE
		var f2 := TAU * float(horn[2]) / RATE
		var trem := TAU * 5.5 / RATE
		for j in length:
			var t := float(j) / RATE
			var env := minf(t / 0.02, 1.0) * clampf((0.42 - t) / 0.12, 0.0, 1.0)
			env *= 0.75 + 0.25 * sin(trem * j)
			raw[start + j] += (sin(f1 * j) + sin(f2 * j) * 0.8) * env * 0.022
	return _wav(_loopify(raw, n, fade), n)


## Wind: band-passed noise whose brightness and loudness wander in slow gusts.
static func _make_wind() -> AudioStreamWAV:
	const SECONDS := 3.0
	var n := int(SECONDS * RATE)
	var fade := int(0.4 * RATE)
	var total := n + fade
	var raw := PackedFloat32Array()
	raw.resize(total)
	var rng := RandomNumberGenerator.new()
	rng.seed = 0x71D3
	var lp := 0.0
	var lp2 := 0.0
	var k := TAU / float(n)
	var g1_s := sin(1.0)
	var g1_c := cos(1.0)
	var g1_ds := sin(k * 2.0)
	var g1_dc := cos(k * 2.0)
	var g2_s := sin(2.4)
	var g2_c := cos(2.4)
	var g2_ds := sin(k * 5.0)
	var g2_dc := cos(k * 5.0)
	var cut_s := sin(0.7)
	var cut_c := cos(0.7)
	var cut_ds := sin(k * 3.0)
	var cut_dc := cos(k * 3.0)
	for i in total:
		var white := rng.randf() * 2.0 - 1.0
		var gust := 0.55 + 0.3 * g1_s + 0.15 * g2_s
		var coef := 0.06 + 0.07 * (0.5 + 0.5 * cut_s)
		lp += (white - lp) * coef
		lp2 += (lp - lp2) * 0.008
		raw[i] = (lp - lp2) * gust * 1.6
		var next_g1 := g1_s * g1_dc + g1_c * g1_ds
		g1_c = g1_c * g1_dc - g1_s * g1_ds
		g1_s = next_g1
		var next_g2 := g2_s * g2_dc + g2_c * g2_ds
		g2_c = g2_c * g2_dc - g2_s * g2_ds
		g2_s = next_g2
		var next_cut := cut_s * cut_dc + cut_c * cut_ds
		cut_c = cut_c * cut_dc - cut_s * cut_ds
		cut_s = next_cut
	return _wav(_loopify(raw, n, fade), n)


## Rain: high-passed white-noise hiss, a low rumble of water on roofs, and pitter-patter droplets.
static func _make_rain() -> AudioStreamWAV:
	const SECONDS := 2.4
	var n := int(SECONDS * RATE)
	var fade := int(0.3 * RATE)
	var raw := PackedFloat32Array()
	raw.resize(n + fade)
	var rng := RandomNumberGenerator.new()
	rng.seed = 0x2A17
	var lp := 0.0
	var low := 0.0
	var ping := 0.0
	var ping_phase := 0.0
	var ping_step := 0.0
	for i in n + fade:
		var white := rng.randf() * 2.0 - 1.0
		lp += (white - lp) * 0.3
		low += (white - low) * 0.006
		var v := (white - lp) * 0.22 + low * 6.0
		if ping <= 0.002 and rng.randf() < 0.004:
			ping = rng.randf_range(0.08, 0.22)
			ping_phase = 0.0
			ping_step = TAU * rng.randf_range(1400.0, 3200.0) / RATE
		if ping > 0.002:
			ping_phase += ping_step
			v += sin(ping_phase) * ping
			ping *= 0.9955
		raw[i] = v
	return _wav(_loopify(raw, n, fade), n)
