class_name RLSfx
extends Node
## Procedural sound effects and an ambient music loop, synthesized to AudioStreamWAV at startup (no asset files needed).

const RATE := 22050

var _sounds := {}
var _players: Array = []
var _music: AudioStreamPlayer
var muted := false

func _ready() -> void:
	for i in 12:
		var p := AudioStreamPlayer.new()
		p.volume_db = -8.0
		add_child(p)
		_players.append(p)
	_build_sounds()
	_music = AudioStreamPlayer.new()
	_music.volume_db = -16.0
	add_child(_music)
	_music.stream = _build_music()

func play(name: String) -> void:
	if not _sounds.has(name):
		return
	for p in _players:
		if not p.playing:
			p.stream = _sounds[name]
			p.play()
			return
	_players[0].stream = _sounds[name]
	_players[0].play()

func set_music(on: bool) -> void:
	if on and not _music.playing:
		_music.play()
	elif not on and _music.playing:
		_music.stop()

func toggle_mute() -> bool:
	muted = not muted
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), muted)
	return muted

# ------------------------------------------------------------------ synthesis
func _buf(dur: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(dur * RATE))
	return b

## Adds a tone with a frequency sweep. env "decay" fades out over dur, "flat" holds (used for drones).
func _tone(b: PackedFloat32Array, freq: float, dur: float, wave: String, vol: float, slide_to: float = 0.0, delay: float = 0.0, env: String = "decay") -> void:
	var n0 := int(delay * RATE)
	var n1 := mini(b.size(), n0 + int(dur * RATE))
	var ph := 0.0
	for i in range(n0, n1):
		var t := float(i - n0) / RATE
		var f: float = freq if slide_to <= 0.0 else lerp(freq, slide_to, t / dur)
		ph += TAU * f / RATE
		var v := 0.0
		match wave:
			"sine":
				v = sin(ph)
			"square":
				v = 1.0 if sin(ph) > 0.0 else -1.0
			"tri":
				v = 2.0 / PI * asin(sin(ph))
			_:
				v = fmod(ph, TAU) / TAU * 2.0 - 1.0
		var e := 1.0 if env == "flat" else pow(1.0 - t / dur, 2.0)
		b[i] += v * vol * e

## Adds low-pass filtered noise with a decay envelope.
func _noise(b: PackedFloat32Array, dur: float, vol: float, cutoff: float, delay: float = 0.0) -> void:
	var n0 := int(delay * RATE)
	var n1 := mini(b.size(), n0 + int(dur * RATE))
	var y := 0.0
	var k := 1.0 - exp(-TAU * cutoff / RATE)
	for i in range(n0, n1):
		var t := float(i - n0) / RATE
		y += k * (randf_range(-1.0, 1.0) - y)
		b[i] += y * vol * pow(1.0 - t / dur, 2.0)

func _wav(b: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(b.size() * 2)
	for i in b.size():
		data.encode_s16(i * 2, int(clampf(b[i], -1.0, 1.0) * 32000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = false
	s.data = data
	if loop:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = b.size()
	return s

func _build_sounds() -> void:
	var b: PackedFloat32Array
	b = _buf(0.1)
	_tone(b, 520, 0.08, "square", 0.07, 270)
	_sounds["shoot"] = _wav(b)
	b = _buf(0.15)
	_noise(b, 0.12, 0.14, 1800)
	_tone(b, 300, 0.1, "tri", 0.07, 150)
	_sounds["melee"] = _wav(b)
	b = _buf(0.1)
	_tone(b, 220, 0.07, "square", 0.09, 120)
	_sounds["hit"] = _wav(b)
	b = _buf(0.3)
	_tone(b, 160, 0.25, "saw", 0.2, 70)
	_noise(b, 0.15, 0.2, 600)
	_sounds["hurt"] = _wav(b)
	b = _buf(0.25)
	_noise(b, 0.2, 0.22, 900)
	_tone(b, 110, 0.2, "sine", 0.14, 50)
	_sounds["kill"] = _wav(b)
	b = _buf(0.4)
	for i in 4:
		_tone(b, [523.0, 659.0, 784.0, 1046.0][i], 0.12, "tri", 0.11, 0.0, i * 0.06)
	_sounds["pickup"] = _wav(b)
	b = _buf(0.4)
	for i in 3:
		_tone(b, [392.0, 523.0, 659.0][i], 0.15, "tri", 0.11, 0.0, i * 0.08)
	_noise(b, 0.1, 0.1, 500)
	_sounds["chest"] = _wav(b)
	b = _buf(0.35)
	_tone(b, 90, 0.3, "sine", 0.2, 60)
	_noise(b, 0.25, 0.14, 300)
	_sounds["door"] = _wav(b)
	b = _buf(0.5)
	_noise(b, 0.45, 0.4, 400)
	_tone(b, 70, 0.4, "sine", 0.3, 30)
	_sounds["explode"] = _wav(b)
	b = _buf(0.25)
	_tone(b, 440, 0.2, "sine", 0.14, 740)
	_sounds["ability"] = _wav(b)
	b = _buf(0.1)
	_tone(b, 700, 0.06, "tri", 0.08, 900)
	_sounds["switch"] = _wav(b)
	b = _buf(1.1)
	_tone(b, 55, 0.9, "saw", 0.3, 40)
	_tone(b, 82, 0.9, "saw", 0.2, 62, 0.1)
	_noise(b, 0.6, 0.2, 200)
	_sounds["boss"] = _wav(b)
	b = _buf(1.0)
	for i in 5:
		_tone(b, [523.0, 659.0, 784.0, 1046.0, 1318.0][i], 0.35, "tri", 0.13, 0.0, i * 0.12)
	_sounds["win"] = _wav(b)
	b = _buf(1.3)
	for i in 4:
		_tone(b, [330.0, 262.0, 196.0, 131.0][i], 0.4, "saw", 0.11, 0.0, i * 0.18)
	_sounds["lose"] = _wav(b)
	b = _buf(0.5)
	_tone(b, 1200, 0.3, "sine", 0.1, 500)
	_noise(b, 0.2, 0.1, 3000)
	_sounds["freeze"] = _wav(b)
	b = _buf(0.2)
	_noise(b, 0.15, 0.28, 2500)
	_tone(b, 900, 0.12, "saw", 0.09, 300)
	_sounds["lightning"] = _wav(b)
	b = _buf(0.25)
	_tone(b, 660, 0.12, "sine", 0.12)
	_tone(b, 880, 0.12, "sine", 0.12, 0.0, 0.08)
	_sounds["heart"] = _wav(b)

func _build_music() -> AudioStreamWAV:
	var dur := 16.0
	var b := _buf(dur)
	_tone(b, 55.0, dur, "sine", 0.05, 0.0, 0.0, "flat")
	_tone(b, 82.41, dur, "tri", 0.022, 0.0, 0.0, "flat")
	var scale: Array = [110.0, 130.81, 146.83, 164.81, 196.0, 220.0, 261.63, 293.66]
	var t := 0.5
	while t < dur - 3.0:
		var f: float = scale.pick_random() * (2.0 if randf() < 0.3 else 1.0)
		_tone(b, f, 2.5, "sine", 0.045, 0.0, t)
		if randf() < 0.3:
			_tone(b, scale.pick_random() * 2.0, 1.2, "tri", 0.025, 0.0, t + 0.5)
		t += randf_range(1.2, 3.0)
	return _wav(b, true)
