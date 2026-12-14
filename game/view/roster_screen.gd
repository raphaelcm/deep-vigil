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
const Words = preload("res://view/campaign_words.gd")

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


## Rebuild in place, keeping the squad picked so far (the creator key was pressed).
func refresh() -> void:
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
		var where: String = Ui.region_name(flow.campaign, incident["region"]) if incident["type"] != "descent" else "Antarctica"
		top.add_child(Ui.label("%s · %s%s" % [t["name"], where, (" · tier %d" % int(incident["difficulty"])) if Words.creator else ""], 20, Ui.C_DIM))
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
			page.add_child(Ui.label(Words.incident_report(Words.known_about(flow.campaign, incident)), 16, Ui.C_TEXT, true))
			page.add_child(Ui.label("Click soldiers to add them to the squad, up to %d. Wounded and exhausted soldiers can't fly." % Roster.MAX_SQUAD, 15, Ui.C_DIM))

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


const COLS := [["", 36], ["Soldier", 190], ["Class", 140], ["Rank (XP)", 170], ["Aim", 60], ["HP", 54],
	["Move", 70], ["React", 76], ["Missions", 96], ["Kills", 64], ["Status", 170]]
const C_ROW_PICKED := Color(0.85, 0.62, 0.25, 0.22)
const C_ROW_HOVER := Color(1, 1, 1, 0.06)


## One soldier per row. When picking, clicking anywhere on a row adds or removes that soldier.
func _table(parent: Control, picking: bool) -> void:
	var box := Ui.card(parent)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 2)
	box.add_child(rows)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 0)
	rows.add_child(head)
	for c in COLS:
		if c[0] == "" and not picking:
			continue
		var h := Ui.label(String(c[0]).to_upper(), 12, Ui.C_DIM)
		h.custom_minimum_size = Vector2(c[1], 0)
		head.add_child(h)
	var soldiers: Array = flow.roster.active()
	for s in soldiers:
		var fit: bool = flow.roster.can_deploy(s)
		var tone: Color = Ui.C_TEXT if fit else Ui.C_DIM
		var sid: int = int(s["id"])
		var row := PanelContainer.new()
		row.name = "Pick%d" % sid
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0, 0, 0, 0)
		sb.content_margin_top = 4
		sb.content_margin_bottom = 4
		sb.set_corner_radius_all(3)
		row.add_theme_stylebox_override("panel", sb)
		rows.add_child(row)
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 0)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(line)
		var cells: Array = []
		var rank: int = int(s["rank"])
		var xp_text := "%s (%d" % [Roster.RANKS[rank], int(s["xp"])]
		xp_text += ("/%d)" % Roster.RANK_XP[rank + 1]) if rank + 1 < Roster.RANKS.size() else ")"
		var st := _status(s)
		var mark := Ui.label("", 17, Ui.C_EDGE)
		if picking:
			cells.append(mark)
		cells.append(Ui.label(Flow.call_name(s), 17, tone))
		cells.append(Ui.label(s["class"], 15, tone))
		cells.append(Ui.label(xp_text, 15, tone))
		cells.append(Ui.label(str(int(s["aim"])), 15, tone))
		cells.append(Ui.label(str(int(s["max_hp"])), 15, tone))
		cells.append(Ui.label("%.1f" % float(s["mobility"]), 15, tone))
		cells.append(Ui.label(str(int(s["reactions"])), 15, tone))
		cells.append(Ui.label(str(int(s["missions"])), 15, tone))
		cells.append(Ui.label(str(int(s["kills"])), 15, tone))
		cells.append(Ui.label(st[0], 15, st[1]))
		var widths: Array = COLS.filter(func(c): return picking or c[0] != "")
		for k in cells.size():
			var cell: Label = cells[k]
			cell.custom_minimum_size = Vector2(widths[k][1], 0)
			cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
			line.add_child(cell)
		if not picking:
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			continue
		var paint := func(hover: bool) -> void:
			var on: bool = picked.has(sid)
			mark.text = "✓" if on else ""
			sb.bg_color = C_ROW_PICKED if on else (C_ROW_HOVER if hover and fit else Color(0, 0, 0, 0))
		paint.call(false)
		if not fit:
			row.tooltip_text = "Can't fly: %s" % st[0]
			continue
		row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		row.mouse_entered.connect(func(): paint.call(true))
		row.mouse_exited.connect(func(): paint.call(false))
		row.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				_toggle(sid)
				paint.call(true))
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
		var mates: Array = (d["squadmates"] as Array).map(func(id): return Flow.call_name(flow.roster.get_soldier(int(id))))
		var row := Ui.hbox(box, 14)
		var n := Ui.label("✝ " + Flow.ranked(s), 17)
		n.custom_minimum_size = Vector2(300, 0)
		row.add_child(n)
		row.add_child(Ui.label("%s · %d mission%s · %d kill%s · %s in week %d%s" % [s["class"],
			int(s["missions"]), "" if int(s["missions"]) == 1 else "s", int(s["kills"]), "" if int(s["kills"]) == 1 else "s",
			Flow.fate(by), int(d["day"]) / 7 + 1,
			(", alongside " + ", ".join(mates)) if not mates.is_empty() else ""], 15, Ui.C_DIM))


## Adds the soldier to the squad, or takes them off it. A full squad takes nobody new.
func _toggle(id: int) -> void:
	if picked.has(id):
		picked.erase(id)
	elif picked.size() < Roster.MAX_SQUAD:
		picked.append(id)
	_update_launch()


func _update_launch() -> void:
	if _launch_btn == null:
		return
	var descent: bool = incident.get("type", "") == "descent"
	_launch_btn.text = "%s  (%d/%d)" % ["Begin the Descent" if descent else "Launch", picked.size(), Roster.MAX_SQUAD]
	_launch_btn.disabled = picked.is_empty()
