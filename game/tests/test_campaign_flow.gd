extends RefCounted
## Headless tests for the campaign flow (game/sim/campaign_flow.gd): campaign + roster + real battles.
## Called from run_tests.gd.

const Flow = preload("res://sim/campaign_flow.gd")
const Battle = preload("res://sim/battle.gd")
const AI = preload("res://sim/ai.gd")
const Autoplay = preload("res://tests/autoplay.gd")

var t


func run(runner) -> void:
	t = runner
	test_launch_rules()
	test_recruit_and_scientist()
	test_armor_loadout()
	test_evacuation()
	test_names()
	test_loop_with_real_battles_and_saves()


func fight(setup: Dictionary) -> Dictionary:
	var b = Battle.new(int(setup["seed"]), true, setup["squad"], setup.get("aliens", []))
	b.ai_driver = AI.new()
	Autoplay.play(b, 120)
	return b.mission_result()


func reload(f):
	return Flow.from_data(JSON.parse_string(JSON.stringify(f.to_data())))


func test_launch_rules() -> void:
	var f = Flow.new(5)
	var inc: int = int(f.campaign.incidents[0]["id"])
	t.check(f.launch(inc, [0, 1, 2, 3, 4]).is_empty(), "flow: a squad of 5 is refused (4 spawn points)")
	t.check(f.launch(inc, []).is_empty(), "flow: an empty squad is refused")
	f.roster.get_soldier(2)["wound_days"] = 5
	t.check(f.launch(inc, [2]).is_empty(), "flow: a wounded soldier cannot deploy")
	var setup: Dictionary = f.launch(inc, [0, 1])
	t.check(setup.get("squad", []).size() == 2 and int(setup["seed"]) == int(setup["seed"]), "flow: launch returns a battle setup")
	t.check(f.launch_blocker() == "A mission is under way.", "flow: one battle at a time")
	t.check(f.end_week().is_empty(), "flow: the week cannot end mid-mission")
	var r := {"outcome": "victory", "turns": 5, "aliens_killed": {"whisperer": 1}, "recovered": ["whisperer_corpse"],
		"soldiers": [{"roster_id": 0, "alive": true, "hp_start": 8, "hp_end": 5, "kills": 1, "shots": 2, "hits": 1, "killed_by": ""},
			{"roster_id": 1, "alive": false, "hp_start": 8, "hp_end": 0, "kills": 0, "shots": 1, "hits": 0, "killed_by": "rattler"}]}
	var ev: Array = f.finish(r)
	var types: Array = ev.map(func(e): return e["type"])
	t.check(types.has("death") and types.has("wound") and types.has("mission"), "flow: one result reaches roster and campaign")
	t.check(f.roster.memorial().size() == 1 and f.campaign.fallen == [1], "flow: the dead are on the memorial and in the campaign's fallen")
	t.check(f.launch_blocker() == "The dropship has flown this week.", "flow: one mission per week")
	var wound_before: int = int(f.roster.get_soldier(0)["wound_days"])
	f.end_week()
	t.check(int(f.roster.get_soldier(0)["wound_days"]) == max(0, wound_before - 7), "flow: a week passing heals the roster by 7 days")
	t.check(f.launch_blocker() == "", "flow: a new week frees the dropship")


func test_recruit_and_scientist() -> void:
	var f = Flow.new(2)
	var n: int = f.roster.soldiers.size()
	var credits: int = f.campaign.credits
	var s: Dictionary = f.recruit()
	t.check(not s.is_empty() and f.roster.soldiers.size() == n + 1 and f.campaign.credits == credits - 30, "flow: recruiting costs credits and adds a soldier")
	f.campaign.credits = 10
	t.check(f.recruit().is_empty() and f.roster.soldiers.size() == n + 1, "flow: no recruit without credits")
	t.check(not f.hire_scientist(), "flow: no scientist without credits")


func test_armor_loadout() -> void:
	var f = Flow.new(4)
	var base: int = int(f.roster.get_soldier(0)["max_hp"])
	f.campaign.unlocks["composite_armor"] = true
	var setup: Dictionary = f.launch(int(f.campaign.incidents[0]["id"]), [0])
	t.check(int(setup["squad"][0]["max_hp"]) == base + Flow.ARMOR_HP, "flow: composite armor adds HP in battle")
	t.check(int(f.roster.get_soldier(0)["max_hp"]) == base, "flow: armor does not change the soldier's own record")


func test_evacuation() -> void:
	var f = Flow.new(6)
	f.launch(int(f.campaign.incidents[0]["id"]), [0, 1])
	var r := {"outcome": "evacuated", "turns": 6, "aliens_killed": {"rattler": 2}, "recovered": ["rattler_corpse"],
		"soldiers": [{"roster_id": 0, "alive": true, "hp_start": 8, "hp_end": 8, "kills": 2, "shots": 3, "hits": 2, "killed_by": "", "extracted": true, "left_behind": false},
			{"roster_id": 1, "alive": false, "hp_start": 8, "hp_end": 4, "kills": 0, "shots": 1, "hits": 0, "killed_by": "left_behind", "extracted": false, "left_behind": true}]}
	var ev: Array = f.finish(r)
	var texts: Array = ev.map(func(e): return e["text"])
	t.check(texts.any(func(x): return x.begins_with("Captured:")), "flow: a soldier left behind is reported as captured")
	t.check(Flow.fate("left_behind") == "captured (left behind)" and Flow.fate("rattler") == "killed by a rattler", "flow: memorial fates")
	t.check(texts.any(func(x): return "EVACUATED" in x), "flow: the campaign calls an evacuation an evacuation")
	t.check(f.campaign.missions_lost == 1 and f.roster.memorial().size() == 1, "flow: an evacuation is a lost mission; the left-behind are on the memorial")
	t.check(f.campaign.items.has("rattler_corpse") and not f.campaign.items.has("alloy"), "flow: corpses in the dropship come home; site salvage does not")


func test_names() -> void:
	var f = Flow.new(3)
	var s: Dictionary = f.roster.get_soldier(0)
	t.check(Flow.call_name(s) == s["surname"] and Flow.ranked(s) == "Rct. " + s["surname"], "names: surname until a callsign is earned")
	s["callsign"] = "Moth"
	s["rank"] = 1
	t.check(Flow.call_name(s) == "Moth" and Flow.ranked(s) == "Pvt. Moth", "names: the callsign once earned")
	t.check(f.soldier_text({"type": "wound", "id": 0, "hp_lost": 2, "days": 6}).begins_with("Wounded: Pvt. Moth "), "names: story lines use the callsign")


## Many weeks with real battles. A twin flow is saved to JSON and reloaded at every step,
## and must tell exactly the same story; its battle setups drive the battles.
func test_loop_with_real_battles_and_saves() -> void:
	var a = Flow.new(11)
	var b = reload(Flow.new(11))
	var flown := 0
	var same_setups := true
	for week in range(10):
		if a.campaign.state != "running":
			break
		if a.launch_blocker() == "" and not a.campaign.incidents.is_empty():
			var inc: int = int(a.campaign.incidents[0]["id"])
			var sa: Dictionary = a.launch(inc, a.suggested_squad())
			var sb: Dictionary = b.launch(inc, b.suggested_squad())
			b = reload(b)  # a quit mid-battle: the pending setup must survive
			same_setups = same_setups and JSON.stringify(sa) == JSON.stringify(b.pending)
			var result: Dictionary = fight(b.pending)
			if result.is_empty():
				# The scripted test player can stall (e.g. squad and aliens either side of a wall).
				# Undo nothing; just stop here and check what was flown.
				a.pending = {}
				b.pending = {}
				break
			a.finish(result)
			b.finish(result)
			b = reload(b)
			flown += 1
		a.end_week()
		b.end_week()
		b = reload(b)
	t.check(flown >= 4, "flow: the loop flew %d real missions" % flown)
	t.check(same_setups, "flow: a reloaded campaign launches the same battle (seed and squad)")
	t.check(a.campaign.story == b.campaign.story, "flow: a campaign saved and reloaded every step tells the same story")
	t.check(JSON.stringify(a.roster.to_data()) == JSON.stringify(b.roster.to_data()), "flow: the roster is the same after reloads")
	t.check(a.roster.missions_run == flown and a.campaign.missions_won + a.campaign.missions_lost == flown, "flow: every mission reached both roster and campaign")
	var dead: Array = a.roster.memorial().map(func(s): return int(s["id"]))
	dead.sort()
	var fallen: Array = Array(a.campaign.fallen)
	fallen.sort()
	t.check(dead == fallen, "flow: memorial and the campaign's fallen agree")
