extends Control
## The one strategy screen (M3): this week's incidents, the regions, research, purchases, the Bloom.
## Reads: a CampaignFlow (sim/campaign_flow.gd) and its campaign/roster, read-only.
## Player text is plain words (view/campaign_words.gd); the exact numbers show only with the creator key
## (F9, Words.creator).
## Writes: nothing. Every player choice is a signal; view/game.gd applies it to the flow and calls show_flow().
## Does NOT touch: campaign, roster or battle state.

signal answer(incident_id: int)
signal research(id: String)
signal buy(id: String)
signal open_roster
signal end_week

const Ui = preload("res://view/campaign_ui.gd")
const Data = preload("res://sim/campaign_data.gd")
const Flow = preload("res://sim/campaign_flow.gd")
const Words = preload("res://view/campaign_words.gd")

var flow
var recent: Array = []        # last report's lines, shown at the bottom


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func show_flow(f, recent_lines: Array = []) -> void:
	flow = f
	recent = recent_lines
	for c in get_children():
		c.queue_free()
	_build()


## Rebuild with the same flow (the creator key was pressed).
func refresh() -> void:
	show_flow(flow, recent)


func _build() -> void:
	var c = flow.campaign
	var page := Ui.page(self)

	# --- top bar: when we are, and the two numbers that end campaigns
	var top := Ui.hbox(page, 18)
	top.add_child(Ui.label("WEEK %d" % c.week, 30, Ui.C_EDGE))
	var when := Ui.vbox(top, 0)
	when.add_child(Ui.label("Month %d · Act %d: %s" % [c.month(), c.act, c.act_name()], 17))
	var review_week: int = c.month() * Data.WEEKS_PER_MONTH
	var weeks_left: int = review_week - c.week
	when.add_child(Ui.label("The Council meets %s" % ("at the end of this week" if weeks_left == 0 else "in %d week%s" % [weeks_left, "s" if weeks_left > 1 else ""]), 14, Ui.C_DIM))
	Ui.spacer(top)
	if Words.creator:
		top.add_child(Ui.label("CREATOR VIEW (F9)", 14, Ui.C_WARN))
	top.add_child(_stat("Credits", str(c.credits)))
	if Words.creator:
		top.add_child(_stat("Research", "%d / week" % c.research_per_week()))
	var bloom_box := Ui.vbox(top, 2)
	var bloom_col: Color = Ui.C_BAD if c.bloom >= 60 else (Ui.C_WARN if c.bloom >= 30 else Color(0.55, 0.75, 0.45))
	bloom_box.add_child(Ui.label(("THE BLOOM  %d / 100" % int(c.bloom)) if Words.creator else "THE BLOOM: " + Words.bloom_words(c.bloom), 14, bloom_col))
	bloom_box.add_child(Ui.bar(c.bloom, 100, bloom_col, 260, 14))
	bloom_box.add_child(Ui.label("When the bar fills, the Earth is lost.", 12, Ui.C_DIM))

	# --- three columns
	var cols := Ui.hbox(page, 18)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(570, 0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cols.add_child(scroll)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 10)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(left)
	var mid := Ui.vbox(cols, 10)
	mid.custom_minimum_size = Vector2(400, 0)
	var right := Ui.vbox(cols, 10)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_incidents(left)
	_regions(mid)
	_research(right)

	# --- bottom: last week, roster, end week
	var bottom := Ui.hbox(page, 16)
	var log_box := Ui.vbox(bottom, 2)
	log_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not recent.is_empty():
		log_box.add_child(Ui.heading("Since last week"))
		for e in recent.slice(maxi(0, recent.size() - 4)):
			log_box.add_child(Ui.label(_line(e), 14, Ui.C_DIM, true))
	var fit: int = flow.deployable().size()
	var roster_btn := Ui.button(bottom, "Roster  (%d fit of %d)" % [fit, flow.roster.active().size()], 17)
	roster_btn.custom_minimum_size = Vector2(220, 48)
	roster_btn.size_flags_vertical = Control.SIZE_SHRINK_END
	roster_btn.pressed.connect(func(): open_roster.emit())
	var end_btn := Ui.button(bottom, "End week  ▸", 18)
	end_btn.custom_minimum_size = Vector2(200, 48)
	end_btn.size_flags_vertical = Control.SIZE_SHRINK_END
	end_btn.pressed.connect(func(): end_week.emit())
	end_btn.name = "EndWeek"


## A "since last week" entry: a campaign event (worded for the player) or a plain line.
func _line(e) -> String:
	return Words.event_text(e, flow.campaign, Words.creator) if e is Dictionary else String(e)


func _stat(name_: String, value: String) -> Control:
	var v := VBoxContainer.new()
	v.add_child(Ui.label(name_.to_upper(), 12, Ui.C_DIM))
	v.add_child(Ui.label(value, 22))
	return v


# ---------------------------------------------------------------- incidents

func _incidents(col: VBoxContainer) -> void:
	var c = flow.campaign
	col.add_child(Ui.heading("Incidents this week"))
	var blocker: String = flow.launch_blocker()
	if c.incidents.is_empty():
		col.add_child(Ui.label("Nothing on the board this week.", 15, Ui.C_DIM))
	for inc in c.incidents:
		_incident_card(col, inc, blocker)
	var status := "The dropship is ready. One mission a week; the rest go unanswered." if blocker == "" else blocker
	col.add_child(Ui.label(status, 14, Ui.C_DIM if blocker == "" else Ui.C_WARN, true))


func _incident_card(col: VBoxContainer, inc: Dictionary, blocker: String) -> void:
	var c = flow.campaign
	var t: Dictionary = Data.INCIDENT_TYPES[inc["type"]]
	var region: String = Ui.region_name(c, inc["region"])
	var descent: bool = inc["type"] == "descent"
	var box := Ui.card(col, Ui.C_BAD if descent else Ui.C_EDGE, Ui.C_CARD_HOT if descent else Ui.C_CARD)
	var head := Ui.hbox(box, 10)
	head.add_child(Ui.label(t["name"], 20))
	head.add_child(Ui.label(region if not descent else "Antarctica", 20, Ui.C_DIM))
	Ui.spacer(head)
	var b := Ui.button(head, "Prepare the Descent…" if descent else "Answer…", 15)
	b.custom_minimum_size = Vector2(130, 34)
	b.disabled = blocker != ""
	b.name = "Answer%d" % int(inc["id"])
	var id: int = int(inc["id"])
	b.pressed.connect(func(): answer.emit(id))
	var tones := {"text": Ui.C_TEXT, "good": Ui.C_GOOD, "bad": Ui.C_BAD, "dim": Ui.C_DIM, "warn": Ui.C_WARN}
	var first := true
	for line in Words.incident_card(c, inc, Words.creator):
		box.add_child(Ui.label(line[0], 15 if first else 14, tones[line[1]], true))
		first = false


# ---------------------------------------------------------------- regions

func _regions(col: VBoxContainer) -> void:
	var c = flow.campaign
	col.add_child(Ui.heading("The Council"))
	var box := Ui.card(col)
	var head := Ui.hbox(box, 10)
	var pad := Ui.label("", 12)
	pad.custom_minimum_size = Vector2(140, 0)
	head.add_child(pad)
	head.add_child(Ui.label("TRUST IN VIGIL", 12, Ui.C_DIM))
	Ui.spacer(head)
	head.add_child(Ui.label("PAYS A MONTH", 12, Ui.C_DIM))
	for id in c.region_order:
		var r: Dictionary = c.regions[id]
		var row := Ui.hbox(box, 10)
		var n := Ui.label(r["name"], 16)
		n.custom_minimum_size = Vector2(140, 0)
		row.add_child(n)
		if r["defected"]:
			row.add_child(Ui.label("Has gone over to the aliens", 15, Ui.C_BAD))
			continue
		var conf: int = int(r["confidence"])
		var col_: Color = Ui.C_GOOD if conf >= 50 else (Ui.C_WARN if conf >= 25 else Ui.C_BAD)
		row.add_child(Ui.bar(conf, 100, col_, 130, 12))
		row.add_child(Ui.label(("%d" % conf) if Words.creator else Words.trust_words(conf), 15, col_))
		Ui.spacer(row)
		row.add_child(Ui.label("%d credits" % (int(r["funding"]) * conf / 100), 14, Ui.C_DIM))
	box.add_child(HSeparator.new())
	box.add_child(Ui.label("Next month's funding: %d credits." % c.monthly_income(), 15))
	var rules := "Nations pay for Vigil while they trust it. A nation that loses all trust goes over to the aliens. If %d nations go, or trust stays very low month after month, Vigil is shut down." % Data.DEFECTIONS_TO_LOSE
	box.add_child(Ui.label(rules, 13, Ui.C_DIM, true))
	if c.collapse_streak > 0:
		box.add_child(Ui.label("The Council is close to shutting Vigil down. Win them back before the next meeting.", 15, Ui.C_BAD, true))

	col.add_child(Ui.heading("Base"))
	var base := Ui.card(col)
	if Words.creator:
		base.add_child(Ui.label("Scientists: %d (each adds %d research a week)" % [c.scientists, Data.RESEARCH_PER_SCIENTIST], 15))
	else:
		base.add_child(Ui.label("Scientists: %d. More scientists finish research sooner." % c.scientists, 15, Ui.C_TEXT, true))
	var row2 := Ui.hbox(base, 8)
	for id in ["recruit", "scientist"]:
		var p: Dictionary = Data.PURCHASES[id]
		var b := Ui.button(row2, "%s  (%d cr)" % [p["name"], int(p["cost"])], 15)
		b.disabled = c.credits < int(p["cost"]) or c.state != "running"
		var pid: String = id
		b.pressed.connect(func(): buy.emit(pid))


# ---------------------------------------------------------------- research

func _research(col: VBoxContainer) -> void:
	var c = flow.campaign
	col.add_child(Ui.heading("Research"))
	var box := Ui.card(col)
	# Only what the scientists could start now: projects that need things Vigil hasn't found
	# stay hidden, because nobody at Vigil knows they exist yet.
	var avail: Array = c.available_research().filter(func(id): return id != c.research_current)
	if c.research_current == "":
		if avail.is_empty():
			box.add_child(Ui.label("Nothing to study yet. Bring back alien bodies or technology from the field and the scientists will have work.", 15, Ui.C_DIM, true))
		else:
			box.add_child(Ui.label("The scientists are waiting. Pick a project.", 16, Ui.C_WARN))
	else:
		var r: Dictionary = Data.RESEARCH[c.research_current]
		var done: int = int(c.research_progress.get(c.research_current, 0))
		var row := Ui.hbox(box, 10)
		row.add_child(Ui.label(r["name"], 18))
		Ui.spacer(row)
		var left: int = int(r["cost"]) - done
		var weeks: int = ceili(float(left) / c.research_per_week())
		row.add_child(Ui.label("%d week%s left" % [weeks, "s" if weeks != 1 else ""], 15, Ui.C_DIM))
		box.add_child(Ui.bar(done, int(r["cost"]), Ui.C_EDGE, 380, 10))
	for id in avail:
		var r: Dictionary = Data.RESEARCH[id]
		var row := Ui.hbox(box, 8)
		var b := Ui.button(row, "Start", 14)
		b.custom_minimum_size = Vector2(70, 30)
		var rid: String = id
		b.pressed.connect(func(): research.emit(rid))
		b.name = "Research_" + id
		var left: int = int(r["cost"]) - int(c.research_progress.get(id, 0))
		var weeks: int = ceili(float(left) / c.research_per_week())
		row.add_child(Ui.label("%s  (about %d week%s)" % [r["name"], weeks, "s" if weeks != 1 else ""], 15))
	if not c.research_done.is_empty():
		box.add_child(HSeparator.new())
		for id in c.research_done:
			var r: Dictionary = Data.RESEARCH[id]
			var note := r["text"] as String
			if Flow.NOT_IN_BATTLE_YET.has(r["unlock"]):
				note += " (%s)" % (Flow.NOT_IN_BATTLE_YET[r["unlock"]] if Words.creator else "not ready for the field yet")
			box.add_child(Ui.label("✓ %s. %s" % [r["name"], note], 14, Ui.C_GOOD, true))
	col.add_child(Ui.heading("In storage"))
	var items := Ui.card(col)
	var parts: Array = []
	for it in c.items:
		var n: int = int(c.items[it])
		parts.append(String(it).replace("_", " ") + (" ×%d" % n if n > 1 else ""))
	items.add_child(Ui.label(", ".join(parts) if not parts.is_empty() else "Empty. Alien bodies and technology your soldiers bring back from missions are kept here for the scientists to study.", 14, Ui.C_DIM, true))
