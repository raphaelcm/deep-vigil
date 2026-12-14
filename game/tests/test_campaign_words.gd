extends RefCounted
## Headless tests for the campaign screens' plain words (game/view/campaign_words.gd).
## Creator, 2026-12-13: tier, exact confidence and Bloom changes and salvage are never shown to players;
## the exact numbers stay behind the creator key. A suite listed in run_tests.gd.

const Campaign = preload("res://sim/campaign.gd")
const Data = preload("res://sim/campaign_data.gd")
const Words = preload("res://view/campaign_words.gd")

var t

const RAW := ["tier", "confidence", "salvage", "bloom +", "bloom -", "/ 100"]


func run(runner) -> void:
	t = runner
	test_player_card_has_no_numbers()
	test_creator_card_has_numbers()
	test_report_sharpens_with_research()
	test_events_in_words()
	Words.creator = false


## Every incident type, every danger, every mix of research: words only.
func incidents_of_every_kind(c) -> Array:
	var out: Array = []
	var id := 900
	for type in Data.INCIDENT_TYPES:
		for diff in range(1, 7):
			for aliens in [[], ["whisperer"], ["whisperer", "whisperer", "rattler", "whisperer", "rattler", "whisperer"], ["bulwark", "rattler", "bulwark", "whisperer", "rattler", "rattler", "bulwark", "whisperer"]]:
				out.append({"id": id, "type": type, "region": "europe", "difficulty": diff, "seed": 123456,
					"expires_week": c.week + diff % 3, "opened_week": c.week, "aliens": aliens})
				id += 1
	return out


func _clean(text: String) -> bool:
	if text.is_empty():
		return false
	for ch in text:
		if ch >= "0" and ch <= "9":
			return false
	var low := text.to_lower()
	for w in RAW:
		if w in low:
			return false
	return true


func test_player_card_has_no_numbers() -> void:
	var bad: Array = []
	for intel in [{}, {"signal_intel": true}, {"intel_whisperer": true, "intel_rattler": true, "signal_intel": true}]:
		var c = Campaign.new(3)
		c.unlocks = intel
		for inc in incidents_of_every_kind(c):
			for line in Words.incident_card(c, inc, false):
				if not _clean(line[0]):
					bad.append(line[0])
	t.check(bad.is_empty(), "words: no digits, tier, confidence or salvage on a player's incident card (%s)" % ("" if bad.is_empty() else bad[0]))
	var words_ok := true
	for b in range(0, 101, 5):
		words_ok = words_ok and _clean(Words.bloom_words(float(b))) and _clean(Words.trust_words(b))
	t.check(words_ok, "words: the Bloom and a nation's trust are words")


func test_creator_card_has_numbers() -> void:
	var c = Campaign.new(3)
	var inc: Dictionary = c.incidents[0]
	var text := "\n".join(Words.incident_card(c, inc, true).map(func(l): return l[0]))
	t.check("Tier %d" % int(inc["difficulty"]) in text and "confidence" in text and "Bloom" in text,
		"words: the creator key shows tier, confidence and Bloom numbers")
	var player := "\n".join(Words.incident_card(c, inc, false).map(func(l): return l[0]))
	t.check(text.begins_with(player), "words: the creator sees the players' words first, then the numbers")


func test_report_sharpens_with_research() -> void:
	var c = Campaign.new(3)
	var inc := {"id": 1, "type": "harvest", "region": "africa", "difficulty": 2, "seed": 1, "expires_week": 1, "opened_week": 1,
		"aliens": ["whisperer", "rattler", "bulwark"]}
	var vague := Words.incident_report(Words.known_about(c, inc))
	t.check("Africa" in vague and "Whisperers" not in vague and "large breaking through walls" in vague,
		"words: unstudied breeds are described by witnesses, not named")
	c.unlocks = {"intel_whisperer": true, "intel_rattler": true, "signal_intel": true}
	var sharp := Words.incident_report(Words.known_about(c, inc))
	t.check("Whisperers and Rattlers among them" in sharp and "breaking through walls" in sharp and "Rattlers" in sharp,
		"words: studied breeds are named; an unstudied one is still a witness's description")
	t.check("about three" in sharp and sharp != vague, "words: signal interception sharpens the count")
	var no_kinds := inc.duplicate()
	no_kinds.erase("aliens")
	c.unlocks = {}
	var by_danger_low := Words.incident_report(Words.known_about(c, no_kinds))
	no_kinds["difficulty"] = 4
	t.check(by_danger_low != Words.incident_report(Words.known_about(c, no_kinds)),
		"words: without a list of breeds, the report still tells a small incident from a big one")


func test_events_in_words() -> void:
	var c = Campaign.new(3)
	var inc: Dictionary = c.incidents[0]
	c.launch(int(inc["id"]))
	var ev: Array = c.resolve({"outcome": "victory", "turns": 4, "aliens_killed": {}, "recovered": ["whisperer_corpse"],
		"soldiers": [{"roster_id": 0, "alive": false, "killed_by": "rattler"}]})
	var mission: Dictionary = ev.filter(func(e): return e["type"] == "mission")[0]
	var player := Words.event_text(mission, c, false)
	t.check("VICTORY" in player and "One soldier lost" in player and "trusts Vigil" in player and "whisperer corpse" in player
		and "confidence" not in player and "+" not in player, "words: a mission report in words (%s)" % player)
	t.check(Words.event_text(mission, c, true) == mission["text"] and "confidence" in mission["text"],
		"words: the creator key shows the campaign's own line with numbers")
	# Let the next week's incidents expire unanswered.
	var ignored: Array = []
	for i in range(3):
		ignored.append_array(c.end_week().filter(func(e): return e["type"] == "ignored"))
	t.check(not ignored.is_empty(), "words: some incident went unanswered")
	var all_clean := true
	for e in ignored:
		var s := Words.event_text(e, c, false)
		all_clean = all_clean and _clean(s) and s.begins_with("Unanswered: ")
	t.check(all_clean, "words: an unanswered incident is reported without numbers")
