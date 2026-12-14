extends Node
## The game's entry and the campaign's screen flow (M3).
##   title → strategy screen ⇄ roster screen → squad pick → tactical battle (view/main.tscn)
##   → debrief → strategy → End week → week report → … → the Descent (warned, player-timed) → ending.
## Reads: player input on its screens; the tactical view's mission_over(MissionResult) signal.
## Writes: a CampaignFlow (sim/campaign_flow.gd) through its verbs only, the save file
##   (user://campaign/save.json, written after every change), and `battle` (the running battle, or
##   null) for the Playtest recorder, which records whatever battle the current scene exposes.
## Does NOT touch: campaign/roster internals, battle rules, the tactical view's internals (it sets
##   `mission` before the view starts and listens for mission_over).
##
## Old single-mission arguments (--seed, --shot, --demo*, --autoplay) skip all this and open the
## tactical view directly, so earlier tools keep working. `--campaign-shots=DIR` runs a scripted tour
## and saves a screenshot of each screen (verification; see _shots()).
##
## F9 is the creator key: on the campaign screens it shows the exact numbers (tier, confidence, Bloom,
## salvage) next to the plain words players see (view/campaign_words.gd). Off by default, never saved.

const Flow = preload("res://sim/campaign_flow.gd")
const Data = preload("res://sim/campaign_data.gd")
const Ui = preload("res://view/campaign_ui.gd")
const UiStyle = preload("res://view/ui_style.gd")
const Words = preload("res://view/campaign_words.gd")
const StrategyScreen = preload("res://view/strategy_screen.gd")
const RosterScreen = preload("res://view/roster_screen.gd")
const TacticalScene = preload("res://view/main.tscn")
const Unit = preload("res://sim/unit.gd")

var save_path := "user://campaign/save.json"
var flow = null
var battle = null            # the running battle, for the Playtest recorder; null between missions
var tactical = null          # the tactical view node while a mission is on
var recent: Array = []       # the last report's events (or plain lines), shown at the bottom of the strategy screen
var ui: CanvasLayer
var modal: CanvasLayer = null
var screen: Control = null


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--seed=") or a.begins_with("--shot=") or a.begins_with("--demo") or a == "--autoplay":
			get_tree().change_scene_to_file.call_deferred("res://view/main.tscn")
			return
	ui = CanvasLayer.new()
	ui.layer = 40
	add_child(ui)
	for a in args:
		if a.begins_with("--campaign-shots="):
			_shots(a.substr(17))
			return
	_title()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F9 and tactical == null:
		Words.creator = not Words.creator
		if screen != null and screen.has_method("refresh"):
			screen.refresh()
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- screens

func _clear() -> void:
	_close_modal()
	if screen != null:
		screen.queue_free()
		screen = null


func _title() -> void:
	_clear()
	screen = Control.new()
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(screen)
	var page := Ui.page(screen)
	var center := CenterContainer.new()
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(center)
	var box := Ui.vbox(center, 14)
	box.custom_minimum_size = Vector2(460, 0)
	box.add_child(Ui.label("DEEP VIGIL", 54, Ui.C_EDGE))
	box.add_child(Ui.label("Hold the line until the dark ends.", 18, Ui.C_DIM))
	box.add_child(HSeparator.new())
	var saved = Flow.load_file(save_path)
	if saved != null:
		var c = saved.campaign
		var what := "week %d, act %d" % [c.week, c.act] if c.state == "running" else "ended"
		var cont := Ui.button(box, "Continue campaign  (%s)" % what, 18)
		cont.pressed.connect(func(): _continue(saved))
		cont.grab_focus.call_deferred()
	var new_btn := Ui.button(box, "New campaign", 18)
	new_btn.pressed.connect(func():
		if saved != null and saved.campaign.state == "running":
			_confirm("Start over?", "Your campaign in progress will be replaced.", "Start a new campaign", _new_campaign)
		else:
			_new_campaign())
	var single := Ui.button(box, "Single mission", 18)
	single.pressed.connect(func(): get_tree().change_scene_to_file("res://view/main.tscn"))
	var quit := Ui.button(box, "Quit", 18)
	quit.pressed.connect(func(): get_tree().quit())


func _new_campaign(seed: int = -1) -> void:
	flow = Flow.new(seed if seed >= 0 else randi_range(1, 999999))
	recent = ["Vigil is stood up. Eight soldiers, one dropship, and a Council that wants results."]
	_save()
	_strategy()


func _continue(f) -> void:
	flow = f
	recent = []
	if not flow.pending.is_empty():
		var p: Dictionary = flow.pending
		_modal("MISSION IN PROGRESS", Ui.C_WARN, [["The squad was on the ground at %s, %s when the game closed. The mission starts again from the drop." % [p["name"], _region(p["region"])], Ui.C_TEXT]],
			[["Fly the mission", func(): _start_battle(flow.pending)]])
		return
	_strategy()


func _strategy() -> void:
	_clear()
	if flow.campaign.state != "running":
		_ending()
		return
	var s := StrategyScreen.new()
	screen = s
	ui.add_child(s)
	s.show_flow(flow, recent)
	s.answer.connect(_on_answer)
	s.research.connect(func(id):
		flow.set_research(id)
		_save()
		s.show_flow(flow, recent))
	s.buy.connect(func(id):
		if id == "recruit":
			var r: Dictionary = flow.recruit()
			if not r.is_empty():
				recent.append("Enlisted: %s, %s." % [Flow.ranked(r), r["class"]])
		elif flow.hire_scientist():
			recent.append("Hired a scientist.")
		_save()
		s.show_flow(flow, recent))
	s.open_roster.connect(func(): _roster({}))
	s.end_week.connect(_on_end_week)


func _roster(incident: Dictionary) -> void:
	_clear()
	var r := RosterScreen.new()
	screen = r
	ui.add_child(r)
	r.show_roster(flow, incident, flow.suggested_squad() if not incident.is_empty() else [])
	r.back.connect(_strategy)
	r.launch.connect(func(ids): _on_launch(incident, ids))


func _on_answer(incident_id: int) -> void:
	var inc: Dictionary = flow.campaign.find_incident(incident_id)
	if not inc.is_empty():
		_roster(inc)


func _on_launch(incident: Dictionary, ids: Array) -> void:
	if incident["type"] == "descent":
		_confirm("BEGIN THE DESCENT?",
			"This is the last mission. The squad goes down the shafts under the ice and does not come back up unless it wins. If it fails, the campaign is lost.",
			"Begin the Descent", func(): _launch(incident, ids), Ui.C_BAD)
	else:
		_launch(incident, ids)


func _launch(incident: Dictionary, ids: Array) -> void:
	var setup: Dictionary = flow.launch(int(incident["id"]), ids)
	if setup.is_empty():
		_strategy()
		return
	_save()
	_start_battle(setup)


func _start_battle(setup: Dictionary) -> void:
	_clear()
	tactical = TacticalScene.instantiate()
	tactical.mission = {"seed": int(setup["seed"]), "squad": setup["squad"], "name": setup["name"],
		"region_name": _region(setup["region"]), "aliens": setup.get("aliens", [])}
	tactical.mission_over.connect(_on_mission_over)
	add_child(tactical)
	battle = tactical.battle


func _on_mission_over(result: Dictionary) -> void:
	var setup: Dictionary = flow.pending.duplicate(true)
	var events: Array = flow.finish(result)
	_save()
	var outcome: String = result.get("outcome", "defeat")
	var won: bool = outcome == "victory"
	var lines: Array = []
	for r in setup.get("squad", []):
		for e in result.get("soldiers", []):
			if int(e["roster_id"]) == int(r["roster_id"]):
				var s: Dictionary = flow.roster.get_soldier(int(r["roster_id"]))
				if e["alive"]:
					lines.append(["%s: %s, %d/%d HP, %d kill%s." % [Flow.ranked(s), "got out on the dropship" if e.get("extracted", false) else "came home",
						int(e["hp_end"]), int(e["hp_start"]), int(e["kills"]), "" if int(e["kills"]) == 1 else "s"], Ui.C_TEXT])
				elif e.get("left_behind", false):
					lines.append(["%s: captured, left behind when the dropship lifted off." % Flow.ranked(s), Ui.C_BAD])
				else:
					lines.append(["%s: did not come home." % Flow.ranked(s), Ui.C_BAD])
	lines.append(["", Ui.C_DIM])
	recent = []
	for e in events:
		var col: Color = Ui.C_DIM
		match e["type"]:
			"death":
				col = Ui.C_BAD
			"promotion", "callsign":
				col = Ui.C_GOOD
			"wound":
				col = Ui.C_WARN
			"mission", "act", "end":
				col = Ui.C_TEXT
		lines.append([Words.event_text(e, flow.campaign, Words.creator), col])
		recent.append(e)
	var head: String = {"victory": "AREA SECURE", "evacuated": "EVACUATED"}.get(outcome, "SQUAD LOST")
	var col: Color = Ui.C_GOOD if won else (Ui.C_WARN if outcome == "evacuated" else Ui.C_BAD)
	_modal("%s · %s" % [head, setup.get("name", "")], col, lines, [["Return to base", _end_battle]])


func _end_battle() -> void:
	battle = null
	if tactical != null:
		tactical.queue_free()
		tactical = null
	_strategy()


func _on_end_week() -> void:
	var warn: Array = []
	if flow.launch_blocker() == "" and not flow.campaign.incidents.is_empty():
		var n: int = flow.campaign.incidents.filter(func(i): return i["type"] != "descent").size()
		if n > 0:
			warn.append("The dropship has not flown. %d incident%s may go unanswered." % [n, "s" if n > 1 else ""])
	if flow.campaign.research_current == "" and not flow.campaign.available_research().is_empty():
		warn.append("No research project is running.")
	if warn.is_empty():
		_do_end_week()
	else:
		_confirm("End the week?", " ".join(warn), "End week", _do_end_week)


func _do_end_week() -> void:
	var week: int = flow.campaign.week
	var events: Array = flow.end_week()
	_save()
	recent = events.duplicate()
	var lines: Array = []
	for e in events:
		var col: Color = Ui.C_TEXT
		match e["type"]:
			"ignored":
				col = Ui.C_WARN
			"research":
				col = Ui.C_GOOD
			"act":
				col = Ui.C_EDGE
			"end":
				col = Ui.C_BAD
		lines.append([Words.event_text(e, flow.campaign, Words.creator), col])
	if lines.is_empty():
		lines.append(["A quiet week. The squad rests.", Ui.C_DIM])
	_modal("END OF WEEK %d" % week, Ui.C_EDGE, lines, [["Continue", _strategy]])


func _ending() -> void:
	_clear()
	var c = flow.campaign
	screen = Control.new()
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(screen)
	var page := Ui.page(screen)
	var won: bool = c.state == "won"
	var e: Dictionary = c.ending
	page.add_child(Ui.label("CAMPAIGN %s%s" % ["WON" if won else "LOST", (": " + String(e.get("epithet", "")).to_upper()) if won else ""], 40, Ui.C_GOOD if won else Ui.C_BAD))
	var text := ""
	for line in c.story:
		if "CAMPAIGN " in line:
			text = line.substr(line.find(": ") + 2)
	page.add_child(Ui.label(text, 20, Ui.C_TEXT, true))
	page.add_child(Ui.label("%d weeks · missions: %d won, %d lost · %d of %d nations held · the Bloom %s" % [
		int(e.get("week", c.week)), c.missions_won, c.missions_lost, int(e.get("regions_held", 0)), c.region_order.size(),
		("at %d" % int(c.bloom)) if Words.creator else Words.bloom_words(c.bloom)], 17, Ui.C_DIM))
	var cols := Ui.hbox(page, 24)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left := Ui.vbox(cols, 6)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_child(Ui.heading("Memorial"))
	var dead: Array = flow.roster.memorial()
	if dead.is_empty():
		left.add_child(Ui.label("Nobody was lost.", 16, Ui.C_DIM))
	for s in dead:
		var by: String = s["death"]["killed_by"]
		left.add_child(Ui.label("✝ %s · %s · %s" % [Flow.ranked(s), _record(s),
			Flow.fate(by)], 16))
	var right := Ui.vbox(cols, 6)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_child(Ui.heading("Who came home"))
	var alive: Array = flow.roster.active().duplicate()
	alive.sort_custom(func(a, b): return int(a["kills"]) > int(b["kills"]))
	for s in alive.slice(0, 10):
		right.add_child(Ui.label("%s · %s" % [Flow.ranked(s), _record(s)], 16))
	var row := Ui.hbox(page, 12)
	Ui.spacer(row)
	var again := Ui.button(row, "New campaign", 17)
	again.custom_minimum_size = Vector2(220, 46)
	again.pressed.connect(func(): _new_campaign())
	var title := Ui.button(row, "Title screen", 17)
	title.custom_minimum_size = Vector2(200, 46)
	title.pressed.connect(_title)


# ---------------------------------------------------------------- modals

## A centred panel over whatever is on screen. lines: [[text, colour], ...]; buttons: [[label, callable], ...].
func _modal(title: String, color: Color, lines: Array, buttons: Array) -> void:
	_close_modal()
	modal = CanvasLayer.new()
	modal.layer = 60
	add_child(modal)
	var root := UiStyle.backdrop(modal)
	var box := UiStyle.panel(root, 760)
	box.add_child(UiStyle.title(title, color))
	box.add_child(HSeparator.new())
	for l in lines:
		if l[0] == "":
			box.add_child(HSeparator.new())
		else:
			box.add_child(Ui.label(l[0], 16, l[1], true))
	var row := Ui.hbox(box, 12)
	Ui.spacer(row)
	var first: Button = null
	for b in buttons:
		var btn := Ui.button(row, b[0], 17)
		btn.custom_minimum_size = Vector2(200, 44)
		var cb: Callable = b[1]
		btn.pressed.connect(func():
			_close_modal()
			cb.call())
		if first == null:
			first = btn
	if first != null:
		first.grab_focus.call_deferred()


func _confirm(title: String, text: String, yes: String, on_yes: Callable, color: Color = Ui.C_EDGE) -> void:
	_modal(title, color, [[text, Ui.C_TEXT]], [[yes, on_yes], ["Cancel", func(): pass]])


func _close_modal() -> void:
	if modal != null:
		modal.queue_free()
		modal = null


# ---------------------------------------------------------------- helpers

func _record(s: Dictionary) -> String:
	var m: int = int(s["missions"])
	var k: int = int(s["kills"])
	return "%d mission%s, %d kill%s" % [m, "" if m == 1 else "s", k, "" if k == 1 else "s"]


func _region(id: String) -> String:
	return Ui.region_name(flow.campaign, id)


func _save() -> void:
	if flow != null:
		flow.save(save_path)


# ---------------------------------------------------------------- scripted tour (verification)

func _snap(dir: String, name_: String) -> void:
	await get_tree().create_timer(0.4).timeout
	await get_tree().process_frame
	await get_tree().process_frame
	var path := dir.path_join(name_)
	get_viewport().get_texture().get_image().save_png(path)
	print("campaign-shots: ", path)


func _press(text_prefix: String) -> void:
	for n in modal.find_children("*", "Button", true, false):
		if (n as Button).text.begins_with(text_prefix):
			(n as Button).pressed.emit()
			return
	push_error("campaign-shots: no button " + text_prefix)


## Plays a new campaign through every screen and saves screenshots to dir: one real battle in the
## tactical view (driven through the view, like view/autoplay.gd), then headless battles to move the
## weeks on, then research pushed to the Descent (state set directly: this is a screenshot harness,
## not a balance run), the Descent's warning, and the ending.
func _shots(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	save_path = "user://campaign/shots_save.json"
	Engine.time_scale = 1.0
	_title()
	await _snap(dir, "00_title.png")
	_new_campaign(4)
	await _snap(dir, "01_strategy.png")
	Words.creator = true
	screen.refresh()
	await _snap(dir, "01b_strategy_creator_key.png")
	Words.creator = false
	screen.refresh()
	_roster({})
	await _snap(dir, "02_roster.png")
	var inc: Dictionary = flow.campaign.incidents[0]
	_roster(inc)
	await _snap(dir, "03_squad_pick.png")
	(screen as Control).launch.emit(flow.suggested_squad())
	await get_tree().create_timer(1.0).timeout
	await _snap(dir, "04_battle.png")
	Engine.time_scale = 8.0
	await _drive_battle()
	Engine.time_scale = 1.0
	await _snap(dir, "05_debrief.png")
	_press("Return")
	await _snap(dir, "06_strategy_after_mission.png")
	_do_end_week()
	await _snap(dir, "07_week_report.png")
	_press("Continue")
	# Move the weeks on with headless battles (a battle the test player cannot finish is skipped).
	var Autoplay = load("res://tests/autoplay.gd")
	var Battle = load("res://sim/battle.gd")
	var AI = load("res://sim/ai.gd")
	for w in range(3):
		if flow.campaign.state != "running":
			break
		if flow.campaign.research_current == "" and not flow.campaign.available_research().is_empty():
			flow.set_research(flow.campaign.available_research()[0])
		for cand in flow.campaign.incidents:
			if flow.launch_blocker() != "":
				break
			var ids: Array = flow.suggested_squad()
			var b = Battle.new(int(cand["seed"]), true, flow.loadout(flow.roster.squad_for(ids)), cand.get("aliens", []))
			b.ai_driver = AI.new()
			Autoplay.play(b, 40)
			if b.winner != -1:
				flow.launch(int(cand["id"]), ids)
				flow.finish(b.mission_result())
				break
		flow.end_week()
	_roster({})
	await _snap(dir, "08_roster_later.png")
	# Push research to the Descent through the real end-of-week path.
	var c = flow.campaign
	for id in ["whisperer_autopsy", "signal_interception"]:
		c.research_done[id] = c.week
		c.unlocks[Data.RESEARCH[id]["unlock"]] = true
	c.items["concord_beacon"] = 1
	c.set_research("locate_source")
	c.research_progress["locate_source"] = int(Data.RESEARCH["locate_source"]["cost"]) - 1
	c.credits += 150
	while flow.roster.available().size() < 4 and flow.recruit().size() > 0:
		pass
	_strategy()
	_do_end_week()
	await _snap(dir, "09_descent_opens.png")
	_press("Continue")
	await _snap(dir, "10_strategy_descent.png")
	var descent: Dictionary = {}
	for i in flow.campaign.incidents:
		if i["type"] == "descent":
			descent = i
	_roster(descent)
	await _snap(dir, "11_descent_squad.png")
	(screen as Control).launch.emit(flow.suggested_squad())
	await _snap(dir, "12_descent_warning.png")
	_close_modal()
	# Fly the Descent headless and show the ending.
	var ids2: Array = flow.suggested_squad()
	var setup: Dictionary = flow.launch(int(descent["id"]), ids2)
	if setup.is_empty():
		get_tree().quit(1)
		return
	var db = Battle.new(int(setup["seed"]), true, setup["squad"], setup.get("aliens", []))
	db.ai_driver = AI.new()
	Autoplay.play(db, 120)
	print("campaign-shots: descent winner ", db.winner)
	if db.winner != -1:
		flow.finish(db.mission_result())
	_save()
	_strategy()
	await _snap(dir, "13_campaign_end.png")
	get_tree().quit()


## Fights the current battle through the tactical view's own command path until it ends.
func _drive_battle() -> void:
	var view = tactical
	view.scripted = true
	var b = view.battle
	while b.winner == -1 and b.turn <= 60:
		for u in b.living(Unit.Side.VIGIL):
			if b.winner != -1:
				break
			var targets: Array = b.living(Unit.Side.ALIEN).filter(func(a): return b.vigil_visible.has(a.pos) and b.can_see(u, a.pos))
			if not targets.is_empty():
				view.selected = u
				await view._do(b.shoot(u, targets[0], "aimed" if u.pips >= 2 else "snap"))
				continue
			var search: Dictionary = b.reachable_for(u, 2)
			var best: Vector2i = u.pos
			var best_d: float = _nearest(b, u.pos)
			for t in search["cost"]:
				var d: float = _nearest(b, t)
				if d < best_d:
					best = t
					best_d = d
			view.selected = u
			await view._do(b.move(u, best))
		if b.winner == -1:
			await view._do(b.end_turn())
	print("campaign-shots: battle loop done, turn %d winner %d, %d commands" % [b.turn, b.winner, b.command_log.size()])
	while modal == null:
		await get_tree().process_frame


func _nearest(b, from: Vector2i) -> float:
	var best: float = INF
	for a in b.living(Unit.Side.ALIEN):
		best = min(best, Vector2(from).distance_to(Vector2(a.pos)))
	return best
