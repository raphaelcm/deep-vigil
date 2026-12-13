extends Control
## The one strategy screen (M3): this week's incidents, the regions, research, purchases, the Bloom.
## Reads: a CampaignFlow (sim/campaign_flow.gd) and its campaign/roster, read-only.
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
	when.add_child(Ui.label("Council review %s" % ("at the end of this week" if weeks_left == 0 else "in %d week%s" % [weeks_left, "s" if weeks_left > 1 else ""]), 14, Ui.C_DIM))
	Ui.spacer(top)
	top.add_child(_stat("Credits", str(c.credits)))
	top.add_child(_stat("Research", "%d / week" % c.research_per_week()))
	var bloom_box := Ui.vbox(top, 2)
	var bloom_col: Color = Ui.C_BAD if c.bloom >= 60 else (Ui.C_WARN if c.bloom >= 30 else Color(0.55, 0.75, 0.45))
	bloom_box.add_child(Ui.label("THE BLOOM  %d / 100" % int(c.bloom), 14, bloom_col))
	bloom_box.add_child(Ui.bar(c.bloom, 100, bloom_col, 260, 14))
	bloom_box.add_child(Ui.label("At 100 the Earth is lost.", 12, Ui.C_DIM))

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
		for line in recent.slice(maxi(0, recent.size() - 4)):
			log_box.add_child(Ui.label(line, 14, Ui.C_DIM, true))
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
	head.add_child(Ui.label("Tier %d" % int(inc["difficulty"]), 15, Ui.C_WARN))
	var b := Ui.button(head, "Prepare the Descent…" if descent else "Answer…", 15)
	b.custom_minimum_size = Vector2(130, 34)
	b.disabled = blocker != ""
	b.name = "Answer%d" % int(inc["id"])
	var id: int = int(inc["id"])
	b.pressed.connect(func(): answer.emit(id))
	if descent:
		box.add_child(Ui.label("The source, under the ice. One shot: if the squad fails, the campaign is lost. Go when you are ready; it will wait.", 15, Ui.C_BAD, true))
	else:
		var left: int = int(inc["expires_week"]) - c.week
		box.add_child(Ui.label("Closes at the end of this week." if left <= 0 else "Open %d more week%s." % [left, "s" if left > 1 else ""], 14, Ui.C_DIM))
		var salvage: Array = t["salvage"]
		box.add_child(Ui.label("Win:  %s confidence %s, Bloom %s%s" % [region, Ui.signed(t["won_conf"]), Ui.signed(t["won_bloom"]),
			("  ·  salvage: " + ", ".join(salvage.map(func(s): return s.replace("_", " ")))) if not salvage.is_empty() else ""], 14, Ui.C_GOOD))
		box.add_child(Ui.label("Lose: %s confidence %s, Bloom %s  ·  each soldier lost costs %s more" % [region, Ui.signed(t["lost_conf"]), Ui.signed(t["lost_bloom"]), Ui.signed(-Data.DEATH_CONF_PENALTY)], 14, Ui.C_BAD))
		var ign := "Ignore: %s confidence %s, Bloom %s" % [region, Ui.signed(t["ignored_conf"]), Ui.signed(t["ignored_bloom"])]
		if int(t["ignored_conf_all"]) != 0:
			ign += ", every other region %s" % Ui.signed(t["ignored_conf_all"])
		if inc["type"] == "nest":
			ign = "While open: Bloom +%d every week. Ignored: %s confidence %s" % [Data.BLOOM_PER_OPEN_NEST_PER_WEEK, region, Ui.signed(t["ignored_conf"])]
		box.add_child(Ui.label(ign, 14, Ui.C_DIM))


# ---------------------------------------------------------------- regions

func _regions(col: VBoxContainer) -> void:
	var c = flow.campaign
	col.add_child(Ui.heading("The Council"))
	var box := Ui.card(col)
	for id in c.region_order:
		var r: Dictionary = c.regions[id]
		var row := Ui.hbox(box, 10)
		var n := Ui.label(r["name"], 16)
		n.custom_minimum_size = Vector2(140, 0)
		row.add_child(n)
		if r["defected"]:
			row.add_child(Ui.label("DEFECTED to the Concord", 15, Ui.C_BAD))
			continue
		var conf: int = int(r["confidence"])
		var col_: Color = Ui.C_GOOD if conf >= 50 else (Ui.C_WARN if conf >= 25 else Ui.C_BAD)
		row.add_child(Ui.bar(conf, 100, col_, 130, 12))
		row.add_child(Ui.label("%d" % conf, 15, col_))
		Ui.spacer(row)
		row.add_child(Ui.label("%d cr/mo" % (int(r["funding"]) * conf / 100), 14, Ui.C_DIM))
	box.add_child(HSeparator.new())
	box.add_child(Ui.label("Next funding: %d credits.  Mean confidence %d." % [c.monthly_income(), int(c.mean_confidence())], 15))
	var rules := "A region at 0 at a review defects. %d defections, or mean confidence under %d at two reviews in a row, and Vigil is finished." % [Data.DEFECTIONS_TO_LOSE, Data.COLLAPSE_BELOW]
	box.add_child(Ui.label(rules, 13, Ui.C_DIM, true))
	if c.collapse_streak > 0:
		box.add_child(Ui.label("The Directorate is losing faith: %d of %d failed reviews." % [c.collapse_streak, Data.COLLAPSE_REVIEWS_TO_LOSE], 15, Ui.C_BAD, true))

	col.add_child(Ui.heading("Base"))
	var base := Ui.card(col)
	base.add_child(Ui.label("Scientists: %d (each adds %d research a week)" % [c.scientists, Data.RESEARCH_PER_SCIENTIST], 15))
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
	if c.research_current == "":
		box.add_child(Ui.label("No project running. Pick one below.", 16, Ui.C_WARN))
	else:
		var r: Dictionary = Data.RESEARCH[c.research_current]
		var done: int = int(c.research_progress.get(c.research_current, 0))
		var row := Ui.hbox(box, 10)
		row.add_child(Ui.label(r["name"], 18))
		Ui.spacer(row)
		var left: int = int(r["cost"]) - done
		var weeks: int = ceili(float(left) / c.research_per_week())
		row.add_child(Ui.label("%d week%s" % [weeks, "s" if weeks != 1 else ""], 15, Ui.C_DIM))
		box.add_child(Ui.bar(done, int(r["cost"]), Ui.C_EDGE, 380, 10))
	var avail: Array = c.available_research()
	for id in Data.RESEARCH:
		if c.research_done.has(id) or id == c.research_current:
			continue
		var r: Dictionary = Data.RESEARCH[id]
		var row := Ui.hbox(box, 8)
		if avail.has(id):
			var b := Ui.button(row, "Start", 14)
			b.custom_minimum_size = Vector2(70, 30)
			var rid: String = id
			b.pressed.connect(func(): research.emit(rid))
			b.name = "Research_" + id
			var progress: int = int(c.research_progress.get(id, 0))
			row.add_child(Ui.label("%s  (%s%d pts)" % [r["name"], ("%d of " % progress) if progress > 0 else "", int(r["cost"])], 15))
		else:
			var spacer := Control.new()
			spacer.custom_minimum_size = Vector2(70, 26)
			row.add_child(spacer)
			var locked := Ui.label("%s: %s" % [r["name"], _needs(r)], 14, Ui.C_DIM, true)
			locked.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(locked)
	if not c.research_done.is_empty():
		box.add_child(HSeparator.new())
		for id in c.research_done:
			var r: Dictionary = Data.RESEARCH[id]
			var note := r["text"] as String
			if Flow.NOT_IN_BATTLE_YET.has(r["unlock"]):
				note += " (%s)" % Flow.NOT_IN_BATTLE_YET[r["unlock"]]
			box.add_child(Ui.label("✓ %s. %s" % [r["name"], note], 14, Ui.C_GOOD, true))
	col.add_child(Ui.heading("Recovered"))
	var items := Ui.card(col)
	var parts: Array = []
	for it in c.items:
		var n: int = int(c.items[it])
		parts.append(String(it).replace("_", " ") + (" ×%d" % n if n > 1 else ""))
	items.add_child(Ui.label(", ".join(parts) if not parts.is_empty() else "Nothing yet. Won fields yield salvage and bodies to study.", 14, Ui.C_DIM, true))


func _needs(r: Dictionary) -> String:
	var c = flow.campaign
	var need: Array = []
	for req in r["requires"]:
		if not c.research_done.has(req):
			need.append(Data.RESEARCH[req]["name"])
	for it in r["needs_items"]:
		if not c.items.has(it):
			need.append(String(it).replace("_", " "))
	return "needs " + ", ".join(need)
