extends Control
## The roster screen: every soldier on the books, their state, and the memorial. In "pick" mode it is
## also where the squad for a mission is chosen (up to 4, fit soldiers only).
## Reads: a CampaignFlow's roster (read-only) and, in pick mode, the incident being answered.
## Writes: nothing. Emits launch(ids) or back; view/game.gd acts on them.
## Does NOT touch: roster records, the campaign, battles.

signal launch(ids: Array)
signal back

const Ui = preload("res://view/campaign_ui.gd")
const Roster = preload("res://sim/roster.gd")
const Data = preload("res://sim/campaign_data.gd")
const Flow = preload("res://sim/campaign_flow.gd")

var flow
var incident: Dictionary = {}      # {} = just looking; else the incident the squad is for
var picked: Array = []
var _launch_btn: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func show_roster(f, for_incident: Dictionary = {}, preselect: Array = []) -> void:
	flow = f
	incident = for_incident
	picked = preselect.duplicate()
	_rebuild()


func _rebuild() -> void:
	for c in get_children():
		c.queue_free()
	var page := Ui.page(self)
	var top := Ui.hbox(page, 16)
	var picking := not incident.is_empty()
	if picking:
		var t: Dictionary = Data.INCIDENT_TYPES[incident["type"]]
		top.add_child(Ui.label("CHOOSE THE SQUAD", 30, Ui.C_EDGE))
		top.add_child(Ui.label("%s · %s · tier %d" % [t["name"], Ui.region_name(flow.campaign, incident["region"]) if incident["type"] != "descent" else "Antarctica", int(incident["difficulty"])], 20, Ui.C_DIM))
	else:
		top.add_child(Ui.label("ROSTER", 30, Ui.C_EDGE))
		top.add_child(Ui.label("%d on the books · %d missions flown · %d dead" % [flow.roster.active().size(), flow.roster.missions_run, flow.roster.memorial().size()], 18, Ui.C_DIM))
	Ui.spacer(top)
	var back_btn := Ui.button(top, "◂ Back", 16)
	back_btn.custom_minimum_size = Vector2(120, 42)
	back_btn.pressed.connect(func(): back.emit())
	if picking:
		_launch_btn = Ui.button(top, "", 17)
		_launch_btn.custom_minimum_size = Vector2(260, 42)
		_launch_btn.name = "Launch"
		_launch_btn.pressed.connect(func(): launch.emit(picked.duplicate()))
		_update_launch()
		if incident["type"] == "descent":
			var warn := Ui.card(page, Ui.C_BAD, Ui.C_CARD_HOT)
			warn.add_child(Ui.label("THE DESCENT IS ONE SHOT. If this squad does not come back, the campaign is lost. Take your best.", 17, Ui.C_BAD, true))
		else:
			page.add_child(Ui.label("Up to %d soldiers. Wounded and exhausted soldiers cannot fly. Soldiers always deploy at full health." % Roster.MAX_SQUAD, 15, Ui.C_DIM))

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	scroll.add_child(body)
	_table(body, picking)
	_memorial(body)


func _table(parent: Control, picking: bool) -> void:
	var box := Ui.card(parent)
	var grid := GridContainer.new()
	var heads := ["Soldier", "Class", "Rank (XP)", "Aim", "HP", "Move", "React", "Missions", "Kills", "Status"]
	if picking:
		heads.insert(0, "")
	grid.columns = heads.size()
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 8)
	box.add_child(grid)
	for h in heads:
		grid.add_child(Ui.label(h.to_upper(), 12, Ui.C_DIM))
	var soldiers: Array = flow.roster.active()
	for s in soldiers:
		var fit: bool = flow.roster.can_deploy(s)
		var tone: Color = Ui.C_TEXT if fit else Ui.C_DIM
		if picking:
			var cb := CheckBox.new()
			cb.disabled = not fit
			cb.button_pressed = picked.has(int(s["id"]))
			cb.name = "Pick%d" % int(s["id"])
			var sid: int = int(s["id"])
			cb.toggled.connect(func(on): _toggle(sid, on, cb))
			grid.add_child(cb)
		grid.add_child(Ui.label(flow.roster.display_name(s), 17, tone))
		grid.add_child(Ui.label(s["class"], 15, tone))
		var rank: int = int(s["rank"])
		var xp_text := "%s (%d" % [Roster.RANKS[rank], int(s["xp"])]
		xp_text += ("/%d)" % Roster.RANK_XP[rank + 1]) if rank + 1 < Roster.RANKS.size() else ")"
		grid.add_child(Ui.label(xp_text, 15, tone))
		grid.add_child(Ui.label(str(int(s["aim"])), 15, tone))
		grid.add_child(Ui.label(str(int(s["max_hp"])), 15, tone))
		grid.add_child(Ui.label("%.1f" % float(s["mobility"]), 15, tone))
		grid.add_child(Ui.label(str(int(s["reactions"])), 15, tone))
		grid.add_child(Ui.label(str(int(s["missions"])), 15, tone))
		grid.add_child(Ui.label(str(int(s["kills"])), 15, tone))
		var st := _status(s)
		grid.add_child(Ui.label(st[0], 15, st[1]))
	if soldiers.is_empty():
		box.add_child(Ui.label("Nobody left. Recruit from the strategy screen.", 16, Ui.C_BAD))


## [text, colour] for a soldier's readiness.
func _status(s: Dictionary) -> Array:
	var wd: int = int(s["wound_days"])
	var fat: int = int(s["fatigue"])
	if wd > 0:
		return ["wounded: %d day%s" % [wd, "s" if wd > 1 else ""], Ui.C_BAD]
	if fat >= Roster.FATIGUE_EXHAUSTED:
		var days: int = ceili(float(fat - Roster.FATIGUE_EXHAUSTED + 1) / Roster.FATIGUE_RECOVERY_PER_DAY)
		return ["exhausted: %d day%s" % [days, "s" if days > 1 else ""], Ui.C_WARN]
	if fat > 0:
		return ["fit (tired)", Ui.C_GOOD]
	return ["fit", Ui.C_GOOD]


func _memorial(parent: Control) -> void:
	var dead: Array = flow.roster.memorial()
	parent.add_child(Ui.heading("Memorial"))
	var box := Ui.card(parent)
	if dead.is_empty():
		box.add_child(Ui.label("No names yet.", 15, Ui.C_DIM))
		return
	for s in dead:
		var d: Dictionary = s["death"]
		var by: String = d["killed_by"]
		var mates: Array = (d["squadmates"] as Array).map(func(id): return flow.roster.get_soldier(int(id))["surname"])
		var row := Ui.hbox(box, 14)
		var n := Ui.label("✝ " + flow.roster.display_name(s), 17)
		n.custom_minimum_size = Vector2(300, 0)
		row.add_child(n)
		row.add_child(Ui.label("%s · %d mission%s · %d kill%s · %s in week %d%s" % [s["class"],
			int(s["missions"]), "" if int(s["missions"]) == 1 else "s", int(s["kills"]), "" if int(s["kills"]) == 1 else "s",
			"left behind" if by == "left_behind" else "killed " + Flow.cause_of_death(by), int(d["day"]) / 7 + 1,
			(", alongside " + ", ".join(mates)) if not mates.is_empty() else ""], 15, Ui.C_DIM))


func _toggle(id: int, on: bool, cb: CheckBox) -> void:
	if on and not picked.has(id):
		if picked.size() >= Roster.MAX_SQUAD:
			cb.set_pressed_no_signal(false)
			return
		picked.append(id)
	elif not on:
		picked.erase(id)
	_update_launch()


func _update_launch() -> void:
	if _launch_btn == null:
		return
	var descent: bool = incident.get("type", "") == "descent"
	_launch_btn.text = "%s  (%d/%d)" % ["Begin the Descent" if descent else "Launch", picked.size(), Roster.MAX_SQUAD]
	_launch_btn.disabled = picked.is_empty()
