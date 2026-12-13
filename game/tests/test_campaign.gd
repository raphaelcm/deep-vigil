extends RefCounted
## Headless tests for the strategy layer (game/sim/campaign.gd).
## Called from run_tests.gd: CampaignTests.new().run(self). Uses hand-built MissionResult fakes.

const Campaign = preload("res://sim/campaign.gd")
const Data = preload("res://sim/campaign_data.gd")

var t  # the test runner; provides check(cond, label)


func run(runner) -> void:
	t = runner
	test_start_state()
	test_victory_effects()
	test_ignored_incident()
	test_one_mission_per_week()
	test_deaths_recorded()
	test_council_review_income()
	test_defection_loss()
	test_bloom_loss()
	test_confidence_collapse_loss()
	test_research_gates_and_progress()
	test_signal_intel_extends_expiry()
	test_descent_ending()
	test_acts_follow_calendar()
	test_determinism()


func fake_result(won: bool, dead_ids: Array = [], killed: Dictionary = {"whisperer": 2}, recovered: Array = []) -> Dictionary:
	var soldiers: Array = []
	for i in range(4):
		var alive := not dead_ids.has(i)
		soldiers.append({"roster_id": i, "alive": alive, "hp_start": 8, "hp_end": 8 if alive else 0,
			"kills": 1, "shots": 3, "hits": 1})
	# Like a battle's MissionResult: one corpse per dead alien on a won field.
	var rec: Array = recovered.duplicate()
	if won:
		for kind in killed:
			for i in range(int(killed[kind])):
				rec.append("%s_corpse" % kind)
	return {"outcome": "victory" if won else "defeat", "turns": 9, "soldiers": soldiers,
		"aliens_killed": killed if won else {}, "recovered": rec}


## Replace the week's incidents with one of a known type and region.
func force_incident(c, type: String, region: String = "europe") -> int:
	c.incidents.clear()
	var id: int = c.next_incident_id
	c.next_incident_id += 1
	c.incidents.append({"id": id, "type": type, "region": region, "difficulty": 1, "seed": 1,
		"expires_week": c.week, "opened_week": c.week})
	return id


func conf(c, region: String) -> int:
	return int(c.regions[region]["confidence"])


func test_start_state() -> void:
	var c = Campaign.new(3)
	t.check(c.week == 1 and c.act == 1 and c.state == "running", "campaign starts in week 1, act 1")
	t.check(c.incidents.size() == Data.INCIDENTS_PER_WEEK[1], "first week offers act-1 incidents")
	var regs: Dictionary = {}
	for inc in c.incidents:
		regs[inc["region"]] = true
	t.check(regs.size() == c.incidents.size(), "each incident is in a different region")


func test_victory_effects() -> void:
	var c = Campaign.new(1)
	var id := force_incident(c, "scout")
	var spec: Dictionary = c.launch(id)
	t.check(spec.get("type", "") == "scout" and spec.has("seed") and spec.has("difficulty"), "launch returns a mission spec")
	c.bloom = 10.0
	c.resolve(fake_result(true, [], {"whisperer": 2, "rattler": 0}))
	t.check(conf(c, "europe") == 60 + 8, "victory raises the region's confidence")
	t.check(is_equal_approx(c.bloom, 9.0), "victory pushes the Bloom back")
	t.check(c.items.has("alloy") and c.items.has("whisperer_corpse"), "victory yields site salvage and corpses of the kinds killed")
	t.check(not c.items.has("rattler_corpse"), "no corpse for a kind with zero kills")
	var avail: Array = c.available_research()
	t.check(avail.has("alien_alloys") and avail.has("whisperer_autopsy"), "recovered items unlock research")
	t.check(not avail.has("rattler_autopsy"), "research stays gated without its item")


func test_ignored_incident() -> void:
	var c = Campaign.new(1)
	force_incident(c, "harvest", "africa")
	var b0: float = c.bloom
	c.end_week()
	t.check(conf(c, "africa") == 60 - 10, "an ignored harvest costs that region confidence")
	t.check(c.bloom >= b0 + 3.0 + Data.BLOOM_PER_WEEK - 0.01, "an ignored harvest feeds the Bloom")
	var c2 = Campaign.new(1)
	c2.act = 2
	force_incident(c2, "terror", "africa")
	c2.end_week()
	t.check(conf(c2, "africa") == 60 - 18 and conf(c2, "europe") == 60 - 3, "an ignored terror attack shakes every region")


func test_one_mission_per_week() -> void:
	var c = Campaign.new(2)
	c.incidents.clear()
	c.act = 2
	c._spawn_incidents()
	var a: int = c.incidents[0]["id"]
	var b: int = c.incidents[1]["id"]
	t.check(not c.launch(a).is_empty(), "first launch of the week works")
	t.check(c.end_week().is_empty(), "the week cannot end with a mission unresolved")
	c.resolve(fake_result(true))
	t.check(c.launch(b).is_empty(), "only one mission per week")
	var ev: Array = c.end_week()
	t.check(not ev.is_empty() and ev[0]["type"] == "time" and int(ev[0]["days"]) == 7, "end_week reports 7 days for the roster")
	t.check(c.week == 2 and c.can_launch(), "next week allows a new launch")


func test_deaths_recorded() -> void:
	var c = Campaign.new(1)
	var id := force_incident(c, "scout")
	c.launch(id)
	c.resolve(fake_result(true, [1, 3]))
	t.check(c.fallen == [1, 3], "dead roster_ids go on the memorial list")
	t.check(conf(c, "europe") == 60 + 8 - 2 * Data.DEATH_CONF_PENALTY, "deaths cost confidence")


func test_council_review_income() -> void:
	var c = Campaign.new(1)
	var events: Array = []
	for i in range(Data.WEEKS_PER_MONTH):
		c.incidents.clear()
		events = c.end_week()
	var review := false
	for e in events:
		if e["type"] == "review":
			review = true
	t.check(review and c.history.size() == 1, "a Council Review closes week 4")
	# 5 regions at 62 confidence (60 + drift): 45+40+40+30+30 = 185 * 0.62
	t.check(c.credits == Data.START_CREDITS + c.monthly_income(), "the review pays the monthly funding")
	t.check(c.monthly_income() == 27 + 24 + 24 + 18 + 18, "funding is base * confidence / 100 per region")


func test_defection_loss() -> void:
	var c = Campaign.new(1)
	c.regions["africa"]["confidence"] = 0
	c.week = Data.WEEKS_PER_MONTH
	c.incidents.clear()
	c.end_week()
	t.check(c.regions["africa"]["defected"] and c.state == "running", "a region at zero defects at review")
	for inc in c.incidents:
		t.check(inc["region"] != "africa", "no incidents in a defected region")
	c.regions["europe"]["confidence"] = 0
	c.regions["east_asia"]["confidence"] = 0
	c.week = Data.WEEKS_PER_MONTH * 2
	c.incidents.clear()
	c.end_week()
	t.check(c.state == "lost" and c.ending["reason"] == "defections", "three defections lose the campaign")


func test_bloom_loss() -> void:
	var c = Campaign.new(1)
	c.bloom = 99.5
	c.incidents.clear()
	c.end_week()
	t.check(c.state == "lost" and c.ending["reason"] == "bloom", "the Bloom reaching 100 loses the campaign")
	t.check(c.end_week().is_empty(), "nothing advances after the campaign ends")


func test_confidence_collapse_loss() -> void:
	var c = Campaign.new(1)
	for id in c.region_order:
		c.regions[id]["confidence"] = 10
	for i in range(Data.WEEKS_PER_MONTH * 2):
		c.incidents.clear()
		c.end_week()
	t.check(c.state == "lost" and c.ending["reason"] == "confidence_collapse", "two reviews of collapsed confidence lose the campaign")


func test_research_gates_and_progress() -> void:
	var c = Campaign.new(1)
	t.check(not c.set_research("whisperer_autopsy"), "gated research cannot be started")
	c.items["whisperer_corpse"] = 1
	c.items["alloy"] = 1
	t.check(c.set_research("alien_alloys"), "available research can be started")
	c.incidents.clear()
	c.end_week()
	t.check(int(c.research_progress["alien_alloys"]) == Data.BASE_RESEARCH_PER_WEEK, "research progresses weekly")
	c.set_research("whisperer_autopsy")
	c.incidents.clear()
	c.end_week()
	c.incidents.clear()
	c.end_week()
	t.check(c.research_done.has("whisperer_autopsy") and c.unlocks.has("intel_whisperer"), "finished research sets its unlock")
	t.check(int(c.research_progress["alien_alloys"]) == Data.BASE_RESEARCH_PER_WEEK, "switching keeps progress on the other project")
	t.check(c.purchase("scientist") and c.research_per_week() == Data.BASE_RESEARCH_PER_WEEK + Data.RESEARCH_PER_SCIENTIST, "scientists speed research")
	var before: int = c.credits
	t.check(c.purchase("recruit") and c.credits == before - int(Data.PURCHASES["recruit"]["cost"]), "a recruit costs credits")
	c.credits = 0
	t.check(not c.purchase("scientist"), "no purchase without credits")


func test_signal_intel_extends_expiry() -> void:
	var c = Campaign.new(4)
	c.incidents.clear()
	c._spawn_incidents()
	var short: int = c.incidents[0]["expires_week"] - c.incidents[0]["opened_week"]
	c.unlocks["signal_intel"] = true
	c.incidents.clear()
	c._spawn_incidents()
	var t0: Dictionary = c.incidents[0]
	var base: int = int(Data.INCIDENT_TYPES[t0["type"]]["weeks"])
	t.check(int(t0["expires_week"]) - int(t0["opened_week"]) == base, "signal interception keeps incidents open a week longer (was %d)" % short)


func test_descent_ending() -> void:
	var c = Campaign.new(1)
	c.research_done["whisperer_autopsy"] = 1
	c.research_done["signal_interception"] = 1
	c.items["concord_beacon"] = 1
	t.check(c.set_research("locate_source"), "locating the source needs signal interception and a beacon")
	c.research_progress["locate_source"] = 59
	c.incidents.clear()
	c.end_week()
	t.check(c.act == 5, "locating the source opens act 5")
	var descent := -1
	for inc in c.incidents:
		if inc["type"] == "descent":
			descent = inc["id"]
	t.check(descent != -1, "the Descent becomes an incident")
	c.launch(descent)
	var ev: Array = c.resolve(fake_result(true))
	t.check(c.state == "won" and c.ending["reason"] == "source_destroyed", "winning the Descent wins the campaign")
	t.check(c.ending["epithet"] == "united", "a held coalition earns the united ending")
	t.check(ev.size() == 1 and ev[0]["type"] == "end", "the ending is reported as an event")
	var c2 = Campaign.new(1)
	var id := force_incident(c2, "descent")
	c2.launch(id)
	c2.resolve(fake_result(false))
	t.check(c2.state == "lost" and c2.ending["reason"] == "descent_failed", "losing the Descent loses the campaign")


func test_determinism() -> void:
	var a: Array[String] = _scripted(11)
	var b: Array[String] = _scripted(11)
	var d: Array[String] = _scripted(12)
	t.check(a == b, "same seed and decisions give the same campaign")
	t.check(a != d, "a different seed gives a different campaign")


func _scripted(seed: int) -> Array[String]:
	var c = Campaign.new(seed)
	for w in range(12):
		if not c.incidents.is_empty():
			c.launch(c.incidents[0]["id"])
			c.resolve(fake_result(w % 3 != 2))
		var avail: Array = c.available_research()
		if c.research_current == "" and not avail.is_empty():
			c.set_research(avail[0])
		c.end_week()
	return c.story


func test_acts_follow_calendar() -> void:
	var c = Campaign.new(5)
	while c.week < Data.ACT_WEEKS[2]:
		c.incidents.clear()
		c.bloom = 0.0
		c.end_week()
	t.check(c.act == 3, "act 3 begins on the calendar even if the Bloom is held down")
	var nest_possible: bool = int(Data.INCIDENT_TYPES["nest"]["min_act"]) <= c.act
	t.check(nest_possible, "nests (the beacon source) can appear by act 3")
	var c2 = Campaign.new(5)
	c2.bloom = float(Data.ACT_BLOOM[1])
	c2.incidents.clear()
	c2.end_week()
	t.check(c2.act == 2, "a fast Bloom brings act 2 early")
