extends Node3D
## Procedural sound: synthesizes every effect at startup (no audio files) and plays it at a world
## position, so the stereo field tells the player where an unseen thing happened.
## Reads: sound names and world positions from the view.
## Writes: only its own AudioStreamPlayer nodes.
## Does NOT touch: battle state, rendering, input, the camera.

const RATE := 22050

## name -> [stream, gain dB]
var bank := {}
var rng := RandomNumberGenerator.new()
var _noise := RandomNumberGenerator.new()
var _drone: AudioStreamPlayer
var _drone_tw: Tween


func _ready() -> void:
	rng.seed = 4242
	_noise.seed = 1977
	_build()
	_drone = AudioStreamPlayer.new()
	_drone.stream = bank["drone"][0]
	_drone.volume_db = -80.0
	add_child(_drone)


## Play `name` at world position `pos`. `pitch_var` randomizes pitch so repeats don't sound canned.
func play(name: String, pos: Vector3, db := 0.0, pitch_var := 0.08) -> void:
	if not bank.has(name):
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = bank[name][0]
	p.volume_db = bank[name][1] + db
	p.unit_size = 12.0
	p.max_distance = 90.0
	p.attenuation_filter_cutoff_hz = 3500.0
	p.pitch_scale = 1.0 + rng.randf_range(-pitch_var, pitch_var)
	p.position = pos
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


## Non-positional cue (radio, alarms).
func play_ui(name: String, db := 0.0) -> void:
	if not bank.has(name):
		return
	var p := AudioStreamPlayer.new()
	p.stream = bank[name][0]
	p.volume_db = bank[name][1] + db
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


## Low dread drone under the hidden-movement screen.
func drone(on: bool) -> void:
	if _drone_tw != null:
		_drone_tw.kill()
	if on and not _drone.playing:
		_drone.play()
	_drone_tw = create_tween()
	_drone_tw.tween_property(_drone, "volume_db", -16.0 if on else -80.0, 0.5 if on else 0.4)
	if not on:
		_drone_tw.tween_callback(_drone.stop)


# ---------------------------------------------------------------- synthesis

func _n() -> float:
	return _noise.randf_range(-1.0, 1.0)


func _buf(sec: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(sec * RATE))
	return b


func _add(name: String, b: PackedFloat32Array, db: float, loop := false) -> void:
	var peak := 0.0001
	for x in b:
		peak = maxf(peak, absf(x))
	var data := PackedByteArray()
	data.resize(b.size() * 2)
	for i in b.size():
		data.encode_s16(i * 2, int(clampf(b[i] / peak * 0.9, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = b.size()
	bank[name] = [w, db]


func _build() -> void:
	var tau := TAU / RATE

	# Boot step: dull thump with a little grit.
	var b := _buf(0.09)
	var lp := 0.0
	for i in b.size():
		var t := float(i) / RATE
		lp += 0.15 * (_n() - lp)
		b[i] = sin(80.0 * TAU * t) * exp(-t * 55.0) * 0.8 + lp * exp(-t * 90.0) * 1.5
	_add("step_boot", b, -20.0)

	# Bulwark: a heavy footfall you hear before you see it (docs/ALIENS.md §3.3).
	b = _buf(0.32)
	lp = 0.0
	for i in b.size():
		var t := float(i) / RATE
		lp += 0.05 * (_n() - lp)
		b[i] = sin(42.0 * TAU * t) * exp(-t * 14.0) * 1.0 + lp * exp(-t * 30.0) * 2.0
	_add("step_heavy", b, -12.0)

	# Bulwark voice: a low, wet grind.
	b = _buf(0.8)
	lp = 0.0
	for i in b.size():
		var t := float(i) / RATE
		lp += 0.08 * (_n() - lp)
		b[i] = (sin(55.0 * TAU * t + sin(7.0 * TAU * t) * 3.0) * 0.7 + lp * 1.5) * sin(PI * t / 0.8)
	_add("bulwark_voice", b, -10.0)

	# Whisperer: three soft, quick skitters.
	b = _buf(0.17)
	var prev := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var x := _n()
		var hp := x - prev
		prev = x
		var e := 0.0
		for c in [0.0, 0.055, 0.115]:
			if t >= c:
				e += exp(-(t - c) * 260.0)
		b[i] = hp * e
	_add("step_skitter", b, -22.0)

	# Rattler: hard clatter of chitin on concrete.
	b = _buf(0.24)
	var clicks := [0.0, 0.03, 0.07, 0.1, 0.15, 0.19]
	for i in b.size():
		var t := float(i) / RATE
		var v := 0.0
		for c in clicks:
			if t >= c:
				var d: float = t - c
				v += sin(d * 760.0 * TAU) * exp(-d * 140.0)
		b[i] = v + _n() * 0.15 * exp(-t * 20.0)
	_add("step_rattle", b, -17.0)

	# Rifle: crack + body + short room tail.
	_add("shot_rifle", _gunshot(0.42, 0.35, 110.0, 28.0), -6.0)
	_add("shot_lmg", _gunshot(0.32, 0.25, 85.0, 30.0), -6.0)
	_add("shot_marksman", _gunshot(0.85, 0.12, 70.0, 8.0), -4.0)

	# Bio-launcher: wet, falling spit.
	b = _buf(0.5)
	var ph := 0.0
	lp = 0.0
	for i in b.size():
		var t := float(i) / RATE
		lp += 0.05 * (_n() - lp)
		ph += (520.0 - 760.0 * t) * tau
		var env := exp(-t * 7.0) * (1.0 - exp(-t * 300.0))
		b[i] = (sin(ph) * (0.5 + 4.0 * lp) + lp * 3.0 * sin(t * 38.0 * TAU)) * env
	_add("shot_bio", b, -8.0)

	# Claws: swish then impact.
	b = _buf(0.32)
	prev = 0.0
	for i in b.size():
		var t := float(i) / RATE
		var x := _n()
		var hp := x - prev
		prev = x
		var swish := hp * (t * 30.0) * exp(-t * 30.0) * 1.6
		var thud := 0.0
		if t > 0.11:
			thud = sin((t - 0.11) * 70.0 * TAU) * exp(-(t - 0.11) * 25.0)
		b[i] = swish + thud
	_add("claws", b, -6.0)

	# Round hitting a body.
	b = _buf(0.16)
	lp = 0.0
	for i in b.size():
		var t := float(i) / RATE
		lp += 0.1 * (_n() - lp)
		b[i] = lp * 3.0 * exp(-t * 30.0) + sin(t * 60.0 * TAU) * exp(-t * 25.0)
	_add("hit_flesh", b, -8.0)

	# Ricochet / round striking hard cover.
	b = _buf(0.38)
	ph = 0.0
	for i in b.size():
		var t := float(i) / RATE
		ph += (2600.0 - 2400.0 * t) * tau
		b[i] = sin(ph) * exp(-t * 11.0) * 0.4 + _n() * exp(-t * 320.0)
	_add("ricochet", b, -16.0)

	# Cover collapsing: grainy rubble.
	b = _buf(1.1)
	lp = 0.0
	var gate := 1.0
	for i in b.size():
		var t := float(i) / RATE
		if i % 330 == 0:
			gate = _noise.randf_range(0.15, 1.0)
		lp += 0.08 * (_n() - lp)
		var thud := sin(t * 55.0 * TAU) * exp(-t * 14.0)
		b[i] = lp * 4.0 * gate * exp(-t * 3.2) + thud
	_add("crumble", b, -6.0)

	# Window shattering: a sharp crack, then a spill of small bright shards.
	b = _buf(0.7)
	var hp_prev := 0.0
	var shard := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var x := _n()
		var bright := x - hp_prev  # high-passed noise: glassy
		hp_prev = x
		if _noise.randf() < 0.004 * exp(-t * 5.0):
			shard = 1.0
		shard *= 0.996
		b[i] = bright * (exp(-t * 45.0) * 1.4 + shard * 0.5 * exp(-t * 2.5))
	_add("shatter", b, -8.0)

	# Explosion: crack, low boom, rumbling tail.
	b = _buf(1.7)
	lp = 0.0
	var brown := 0.0
	ph = 0.0
	for i in b.size():
		var t := float(i) / RATE
		brown = clampf(brown + _n() * 0.06, -1.0, 1.0) * 0.998
		lp += 0.2 * (brown - lp)
		ph += (60.0 - 25.0 * t) * tau
		b[i] = lp * 2.5 * exp(-t * 3.0) + sin(ph) * exp(-t * 5.0) + _n() * exp(-t * 60.0) * 0.8
	_add("explosion", b, 0.0)

	# Whisperer voice: breath through a throat that isn't human. Two drifting formants.
	_add("whisper_voice", _formant_hiss(1.1, 900.0, 2300.0, 1400.0, 7.0), -12.0)
	_add("whisper_pain", _formant_hiss(0.4, 2600.0, 1500.0, 1100.0, 14.0), -10.0)

	# Rattler voice: a clicking rattle over a low growl.
	b = _buf(0.95)
	var next_click := 0.0
	var last_click := -1.0
	ph = 0.0
	for i in b.size():
		var t := float(i) / RATE
		if t >= next_click:
			last_click = t
			next_click = t + 1.0 / (22.0 + 16.0 * t)
		var d := t - last_click
		var click := sin(d * 520.0 * TAU) * exp(-d * 90.0)
		ph += 64.0 * tau
		var saw := fmod(ph / TAU, 1.0) * 2.0 - 1.0
		var env := sin(PI * t / 0.95)
		b[i] = (click + saw * 0.35) * env
	_add("rattler_voice", b, -11.0)

	# Alien death: a falling, wavering shriek.
	b = _buf(0.95)
	ph = 0.0
	for i in b.size():
		var t := float(i) / RATE
		var f := 820.0 - 620.0 * t + sin(t * 9.0 * TAU) * 40.0
		ph += f * tau
		var saw := fmod(ph / TAU, 1.0) * 2.0 - 1.0
		b[i] = (saw * 0.6 + _n() * 0.4) * (1.0 - exp(-t * 60.0)) * exp(-t * 2.6)
	_add("alien_death", b, -8.0)

	# Contact: two-tone tracker chirp.
	b = _buf(0.32)
	for i in b.size():
		var t := float(i) / RATE
		var v := 0.0
		if t < 0.11:
			v = sin(t * 1500.0 * TAU) * sin(PI * t / 0.11)
		elif t > 0.15 and t < 0.27:
			v = sin(t * 1950.0 * TAU) * sin(PI * (t - 0.15) / 0.12)
		b[i] = v
	_add("contact", b, -14.0)

	# Soldier lost: steady vital tone that breaks into static.
	b = _buf(1.2)
	for i in b.size():
		var t := float(i) / RATE
		var v := sin(t * 880.0 * TAU) * 0.6 if t < 0.7 else 0.0
		if t >= 0.6:
			v += _n() * 0.5 * exp(-(t - 0.6) * 4.0)
		b[i] = v
	_add("signal_lost", b, -14.0)

	# Dread drone: beating low tones, a seamless 2-second loop.
	b = _buf(2.0)
	for i in b.size():
		var t := float(i) / RATE
		b[i] = sin(t * 46.0 * TAU) + sin(t * 47.5 * TAU) + 0.6 * sin(t * 92.0 * TAU) + 0.5 * sin(t * 95.0 * TAU) + 0.25 * sin(t * 184.5 * TAU)
	_add("drone", b, 0.0, true)


func _gunshot(sec: float, lp_a: float, body_hz: float, decay: float) -> PackedFloat32Array:
	var b := _buf(sec)
	var lp := 0.0
	for i in b.size():
		var t := float(i) / RATE
		lp += lp_a * (_n() - lp)
		b[i] = _n() * exp(-t * 380.0) + lp * 1.6 * exp(-t * decay) + sin(t * body_hz * TAU) * exp(-t * 22.0) * 0.8
	return b


## Noise through two resonant formants that sweep from f0 to f1 to f2, with tremolo.
func _formant_hiss(sec: float, f0: float, f1: float, f2: float, trem: float) -> PackedFloat32Array:
	var b := _buf(sec)
	var y1 := 0.0
	var y2 := 0.0
	var z1 := 0.0
	var z2 := 0.0
	var r := 0.992
	for i in b.size():
		var t := float(i) / RATE
		var u := t / sec
		var f := lerpf(f0, f1, u * 2.0) if u < 0.5 else lerpf(f1, f2, (u - 0.5) * 2.0)
		var x := _n()
		var c1 := 2.0 * r * cos(TAU * f / RATE)
		var y := (1.0 - r) * x + c1 * y1 - r * r * y2
		y2 = y1
		y1 = y
		var c2 := 2.0 * r * cos(TAU * f * 1.7 / RATE)
		var z := (1.0 - r) * x + c2 * z1 - r * r * z2
		z2 = z1
		z1 = z
		var env := pow(sin(PI * u), 2.0) * (0.65 + 0.35 * sin(t * trem * TAU))
		b[i] = (y + z * 0.7 + x * 0.02) * env
	return b
