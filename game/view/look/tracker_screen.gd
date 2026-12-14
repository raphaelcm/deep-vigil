extends Control
## The hidden-movement screen, in the simple tracker style the creator chose (docs/ART_DIRECTION.md;
## mockup A in art_lab/dread_tracker.tscn). The board goes away; a one-colour scope centred on the
## squad sweeps round. Every living alien that has moved this alien turn, seen or unseen, shows as a
## soft blip where it stopped, give or take a tile, lit when the sweep passes and fading until the next pass. One big number: metres to
## the nearest movement. A soft ping on every hit.
##
## Contract
## - Reads: the view's shown unit positions (view.shown), the battle's unit list, the view's camera
##   (so up on the scope is up on the screen) and its _tile_pos().
## - Writes: its own drawing, its own title label (the view pulses it), its own ping player.
## - Called by: the view at the start of each alien turn (begin_alien_turn), so movement is counted
##   from then, across every time the screen comes up and goes away during that turn.
## - Does NOT touch: sim state; when the screen shows (the view's hidden layer decides, in playback);
##   playback timing; view/sound.gd.
## Senses movement only, like a motion tracker: an alien that hasn't moved this turn shows nothing.

const Unit = preload("res://sim/unit.gd")

const INK := Color(0.62, 1.0, 0.72)  # the one colour of the display
const RANGE_TILES := 24.0            # outer arc: most of a 30x30 map
const METRES_PER_TILE := 2.0         # an assumption: SPEC fixes no tile scale yet
const SWEEP_SEC := 2.4               # one turn of the sweep
const FADE_SEC := 1.6                # a blip's glow after the sweep passes

var view
var title: Label
var _started := false
var _base := {}       # alien id -> shown tile when the screen came up
var _contacts := {}   # alien id -> {at: Vector3, tile: Vector2i, pinged: float (secs, -1 = not yet)}
var _sweep := -PI / 2.0
var _rng := RandomNumberGenerator.new()
var _ping: AudioStreamPlayer


func _init(v) -> void:
	view = v
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	title = Label.new()
	title.text = "HIDDEN MOVEMENT"
	title.set_anchors_preset(Control.PRESET_TOP_WIDE)
	title.position.y = 36
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color(INK, 0.8))
	add_child(title)
	_ping = AudioStreamPlayer.new()
	_ping.stream = _ping_sound()
	_ping.volume_db = -12.0
	add_child(_ping)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var now := Time.get_ticks_msec() / 1000.0
	if not _started:  # shown without a turn start (demos): count from now
		_start()
	_sense()
	var before := _sweep
	var step := TAU * delta / SWEEP_SEC
	_sweep = fposmod(_sweep + step + PI, TAU) - PI
	var hit := false
	for id in _contacts:
		var c: Dictionary = _contacts[id]
		var a := _to_scope(c["at"]).angle()
		if fposmod(a - before, TAU) <= step:
			c["pinged"] = now
			hit = true
	if hit:
		_ping.play()
	queue_redraw()


## An alien turn begins: remember where every alien is, so all movement from here on shows.
func begin_alien_turn() -> void:
	_start()


func _start() -> void:
	_started = true
	_base.clear()
	_contacts.clear()
	_rng.seed = 7
	for u in view.battle.units:
		if u.side == Unit.Side.ALIEN and view.shown.has(u.id):
			_base[u.id] = view.shown[u.id]["pos"]


func _sense() -> void:
	for u in view.battle.units:
		if u.side != Unit.Side.ALIEN or not view.shown.has(u.id):
			continue
		var s: Dictionary = view.shown[u.id]
		if not s["alive"]:
			_contacts.erase(u.id)
			continue
		var tile: Vector2i = s["pos"]
		if tile == _base.get(u.id, tile) or (_contacts.has(u.id) and _contacts[u.id]["tile"] == tile):
			continue
		# A tracker senses movement, not exact positions: off by up to a tile.
		var at: Vector3 = view._tile_pos(tile) + Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1))
		_contacts[u.id] = {"at": at, "tile": tile, "pinged": -1.0}


func _centre() -> Vector3:
	var sum := Vector3.ZERO
	var n := 0
	for u in view.battle.units:
		if u.side == Unit.Side.VIGIL and view.shown.has(u.id) and view.shown[u.id]["alive"] and not u.get("extracted"):
			sum += view._tile_pos(view.shown[u.id]["pos"])
			n += 1
	return sum / n if n > 0 else Vector3.ZERO


## Ground offset from the squad to scope space, in tiles (up on the scope = up on the screen).
func _to_scope(p: Vector3) -> Vector2:
	var d := p - _centre()
	var r: Vector3 = view.cam.global_basis.x
	var f: Vector3 = -view.cam.global_basis.z
	r.y = 0.0
	f.y = 0.0
	return Vector2(d.dot(r.normalized()), -d.dot(f.normalized()))


func _draw() -> void:
	var vs := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, vs), Color.BLACK)
	var radius := minf(vs.x, vs.y) * 0.34
	var c := Vector2(vs.x / 2.0, vs.y / 2.0 - 10)
	var k := radius / RANGE_TILES
	draw_circle(c, radius + 14, Color(0.02, 0.05, 0.03))
	for i in range(1, 4):
		draw_arc(c, radius * i / 3.0, 0, TAU, 96, Color(INK, 0.22 if i < 3 else 0.45), 1.5 if i < 3 else 2.5, true)
	for a in range(0, 360, 30):  # bearing ticks
		var u := Vector2.from_angle(deg_to_rad(a))
		draw_line(c + u * (radius - 8), c + u * radius, Color(INK, 0.35), 1.5)
	var slices := 28
	for i in slices:  # the sweep and its fading tail
		var a0 := _sweep - deg_to_rad(70.0) * float(i) / slices
		var a1 := _sweep - deg_to_rad(70.0) * float(i + 1) / slices
		draw_colored_polygon(PackedVector2Array([c, c + Vector2.from_angle(a0) * radius, c + Vector2.from_angle(a1) * radius]),
			Color(INK, 0.32 * pow(1.0 - float(i) / slices, 2.0)))
	draw_line(c, c + Vector2.from_angle(_sweep) * radius, Color(INK, 0.9), 2.0, true)
	var now := Time.get_ticks_msec() / 1000.0
	var nearest := INF
	for id in _contacts:
		var ct: Dictionary = _contacts[id]
		if ct["pinged"] < 0.0:
			continue
		var off := _to_scope(ct["at"])
		nearest = minf(nearest, off.length())
		var fresh := exp(-(now - ct["pinged"]) / FADE_SEC)
		var p := c + off.limit_length(RANGE_TILES) * k
		for i in range(10, 0, -1):  # soft, blurred blip
			var t := float(i) / 10.0
			draw_circle(p, 26.0 * t * (1.6 - 0.6 * fresh), Color(INK, 0.11 * fresh * (1.0 - t * 0.7)))
		draw_circle(p, 6.0, Color(INK, 0.85 * fresh))
	draw_circle(c, 4.0, INK)  # the carrier: the squad
	var n := "--" if nearest == INF else "%02d" % int(round(nearest * METRES_PER_TILE))
	_label(c + Vector2(0, radius + 84), n, 80, 1.0)
	_label(c + Vector2(0, radius + 112), "METRES TO NEAREST MOVEMENT", 16, 0.6)


func _label(at: Vector2, text: String, size: int, alpha: float) -> void:
	var f := ThemeDB.fallback_font
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_string(f, at - Vector2(w / 2.0, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(INK, alpha))


## A short, soft ping, synthesized here so the screen needs no audio file (sound.gd is not this
## module's to change).
static func _ping_sound() -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * 0.35)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / rate
		var env := minf(1.0, t / 0.004) * exp(-t / 0.08)
		var v := sin(TAU * 1250.0 * t) * 0.8 + sin(TAU * 2500.0 * t) * 0.15
		data.encode_s16(i * 2, int(clampf(v * env, -1.0, 1.0) * 26000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = rate
	s.stereo = false
	s.data = data
	return s
