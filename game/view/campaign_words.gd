extends RefCounted
## What the campaign screens say, in plain words (creator, 2026-12-13, ROADMAP §7): players get a short
## story report, vague when Vigil knows little and sharper as research grows. The exact numbers (tier,
## confidence and Bloom changes, salvage) are for the creator's playtests only, behind the creator key
## (F9, view/game.gd), which sets `creator`.
## Reads: what it is given (incident dictionaries, campaign events, campaign_data.gd constants).
## Writes: strings. Nothing else.
## Does NOT touch: campaign, roster or battle state; it never decides anything, it only words it.

const Data = preload("res://sim/campaign_data.gd")

## The creator key's state. Off by default; never saved.
static var creator := false

## How soldiers describe a breed before Vigil has studied it ("Witnesses describe ...").
## A breed is named once its autopsy is done (unlock "intel_<kind>"). New breeds add a line here.
const WITNESS := {
	"whisperer": "small, pale figures that seem to know where everyone is",
	"rattler": "something that clicks and rattles in the dark",
	"bulwark": "something large breaking through walls",
}
## Soldier slang for a studied breed, plural.
const BREED_NAME := {"whisperer": "Whisperers", "rattler": "Rattlers", "bulwark": "Bulwarks"}

## What each kind of incident looks like from outside. {r} is the region.
const SCENE := {
	"scout": "A small craft came down in {r}.",
	"harvest": "People are going missing from farms and towns in {r}.",
	"terror": "Aliens are loose in a city in {r}. People are dying.",
	"nest": "Something is growing out of the ground in {r}. Nobody who goes near it comes back.",
	"descent": "The source, under the Antarctic ice.",
}

## What a recovered item is called in a sentence.
const ITEM := {"alloy": "alien metal", "power_cell": "an alien power cell", "concord_beacon": "the beacon at its heart"}

const NUMBER_WORDS := ["no", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve"]


static func number(n: int) -> String:
	return NUMBER_WORDS[n] if n >= 0 and n < NUMBER_WORDS.size() else str(n)


## What Vigil knows about an incident: everything the report may use, and nothing else.
## aliens: the breeds expected there, when the campaign states them ([] = not known yet).
static func known_about(campaign, inc: Dictionary) -> Dictionary:
	var region: String = String(inc.get("region", ""))
	var name_: String = campaign.regions[region]["name"] if campaign.regions.has(region) else region.capitalize()
	return {"type": String(inc.get("type", "")), "region_name": name_, "difficulty": int(inc.get("difficulty", 1)),
		"aliens": (inc.get("aliens", []) as Array).duplicate(), "intel": (campaign.unlocks as Dictionary).duplicate()}


## The story report for one incident: two or three short sentences. No numbers, no internal names.
static func incident_report(known: Dictionary) -> String:
	var type: String = known.get("type", "")
	var parts: Array[String] = [String(SCENE.get(type, "Something has happened in {r}.")).replace("{r}", known.get("region_name", ""))]
	if type == "descent":
		parts.append("One shot: if the squad fails, the campaign is lost. Go when you are ready; it will wait.")
		return " ".join(parts)
	var intel: Dictionary = known.get("intel", {})
	var signals: bool = intel.has("signal_intel")
	var aliens: Array = known.get("aliens", [])
	if aliens.is_empty():
		parts.append(_danger(int(known.get("difficulty", 1)), signals))
	else:
		parts.append(_count(aliens.size(), signals))
		var seen: Array[String] = []
		var named: Array[String] = []
		for k in aliens:
			var kind := String(k)
			if seen.has(kind):
				continue
			seen.append(kind)
			if intel.has("intel_" + kind):
				named.append(String(BREED_NAME.get(kind, kind.capitalize() + "s")))
		var unknown: Array = seen.filter(func(kind): return not intel.has("intel_" + kind))
		if not named.is_empty():
			parts.append("%s among them." % _and(named))
		if not unknown.is_empty():
			var what: Array[String] = []
			for kind in unknown:
				what.append(String(WITNESS.get(kind, "things nobody can describe")))
			parts.append("Witnesses describe %s." % _and(what))
	return " ".join(parts)


## How many there are, when the campaign does not say which breeds: from the incident's danger.
static func _danger(difficulty: int, signals: bool) -> String:
	if signals:
		return ["Their signals show a handful at most.", "Their signals show more than a handful.",
			"Their signals show a strong force.", "Their signals show a large force, ready for us."][clampi(difficulty - 1, 0, 3)]
	return ["Witnesses saw only a few of them.", "Witnesses report several hostiles.",
		"Witnesses report many hostiles.", "Witnesses report more of them than anyone could count."][clampi(difficulty - 1, 0, 3)]


static func _count(n: int, signals: bool) -> String:
	if signals:
		return "Their signals put it at %s." % ("one" if n == 1 else "about " + number(n))
	if n <= 2:
		return "Witnesses saw one or two of them."
	if n <= 4:
		return "Witnesses saw a few of them."
	if n <= 6:
		return "Witnesses report several hostiles."
	return "Witnesses report many hostiles."


## What is at stake, in words: [[text, tone], ...] with tone "good", "bad" or "dim".
static func stakes(type: String, region_name: String) -> Array:
	var t: Dictionary = Data.INCIDENT_TYPES[type]
	var out: Array = []
	var win := "Win, and %s will trust Vigil %s" % [region_name, "much more" if int(t["won_conf"]) >= 15 else "more"]
	if int(t["won_bloom"]) <= -5:
		win += ", and the Bloom is pushed far back"
	elif int(t["won_bloom"]) < 0:
		win += ", and the Bloom is pushed back"
	win += "."
	var salvage: Array = t["salvage"]
	if not salvage.is_empty():
		win += " The scientists could get %s to study." % _and(salvage.map(func(s): return String(ITEM.get(s, String(s).replace("_", " ")))))
	out.append([win, "good"])
	var lose := "Lose, and %s loses faith in Vigil%s. Every soldier lost there costs more trust." % [region_name,
		", and the Bloom spreads" if int(t["lost_bloom"]) > 0 else ""]
	out.append([lose, "bad"])
	var ign: String
	if type == "nest":
		ign = "While it stands, the Bloom spreads faster. Leave it, and %s loses faith." % region_name
	else:
		ign = "Leave it, and %s loses %s" % [region_name, "a lot of faith in Vigil" if int(t["ignored_conf"]) <= -15 else "faith in Vigil"]
		if int(t["ignored_conf_all"]) != 0:
			ign += ", and every nation hears of it"
		ign += "."
	out.append([ign, "dim"])
	return out


## The exact numbers, for the creator only: [[text, tone], ...].
static func creator_numbers(inc: Dictionary, region_name: String) -> Array:
	var t: Dictionary = Data.INCIDENT_TYPES[inc["type"]]
	var out: Array = [["[creator] Tier %d · seed %d" % [int(inc["difficulty"]), int(inc["seed"])], "warn"]]
	if inc["type"] == "descent":
		return out
	var salvage: Array = t["salvage"]
	out.append(["Win:  %s confidence %+d, Bloom %+d%s" % [region_name, int(t["won_conf"]), int(t["won_bloom"]),
		("  ·  salvage: " + ", ".join(salvage.map(func(s): return String(s).replace("_", " ")))) if not salvage.is_empty() else ""], "good"])
	out.append(["Lose: %s confidence %+d, Bloom %+d  ·  each soldier lost costs %+d more" % [region_name, int(t["lost_conf"]), int(t["lost_bloom"]), -Data.DEATH_CONF_PENALTY], "bad"])
	var ign := "Ignore: %s confidence %+d, Bloom %+d" % [region_name, int(t["ignored_conf"]), int(t["ignored_bloom"])]
	if int(t["ignored_conf_all"]) != 0:
		ign += ", every other region %+d" % int(t["ignored_conf_all"])
	if inc["type"] == "nest":
		ign = "While open: Bloom +%d every week. Ignored: %s confidence %+d" % [Data.BLOOM_PER_OPEN_NEST_PER_WEEK, region_name, int(t["ignored_conf"])]
	out.append([ign, "dim"])
	return out


## Everything an incident card says below its title: [[text, tone], ...]. Tones: "text", "good", "bad",
## "dim", "warn". With `with_numbers` (the creator key) the exact figures follow the words.
static func incident_card(campaign, inc: Dictionary, with_numbers: bool) -> Array:
	var known := known_about(campaign, inc)
	var out: Array = [[incident_report(known), "bad" if known["type"] == "descent" else "text"]]
	if known["type"] != "descent":
		var left: int = int(inc["expires_week"]) - int(campaign.week)
		out.append(["Closes at the end of this week." if left <= 0 else "Open %s more week%s." % [number(left), "s" if left > 1 else ""], "dim"])
		out.append_array(stakes(known["type"], known["region_name"]))
	if with_numbers:
		out.append_array(creator_numbers(inc, known["region_name"]))
	return out


## How far the Bloom has spread, in words.
static func bloom_words(bloom: float) -> String:
	if bloom < 10.0:
		return "barely started"
	if bloom < 30.0:
		return "spreading"
	if bloom < 60.0:
		return "taking hold"
	if bloom < 90.0:
		return "out of control"
	return "nearly total"


## How much a nation trusts Vigil, in words.
static func trust_words(confidence: int) -> String:
	if confidence >= 70:
		return "trusts us"
	if confidence >= 50:
		return "steady"
	if confidence >= 25:
		return "wavering"
	if confidence > 0:
		return "losing faith"
	return "about to leave"


## A campaign event's line for the player. Mission and unanswered-incident events carry their numbers
## as data (sim/campaign.gd); the player gets words, the creator the sim's own line with the numbers.
static func event_text(e: Dictionary, campaign, with_numbers: bool) -> String:
	if with_numbers or not e.has("incident_type"):
		return e["text"]
	var t: Dictionary = Data.INCIDENT_TYPES[e["incident_type"]]
	var region: String = String(e.get("region", ""))
	var rname: String = campaign.regions[region]["name"] if campaign.regions.has(region) else region.capitalize()
	match e["type"]:
		"mission":
			var outcome: String = {"victory": "VICTORY", "evacuated": "EVACUATED"}.get(e.get("outcome", ""), "DEFEAT")
			var s := "%s in %s: %s." % [t["name"], rname, outcome]
			var dead: int = int(e.get("dead", 0))
			if dead > 0:
				s += " %s lost." % ("One soldier" if dead == 1 else number(dead).capitalize() + " soldiers")
			var conf: int = int(e.get("conf_delta", 0))
			s += " %s %s." % [rname, "trusts Vigil more" if conf > 0 else ("loses faith in Vigil" if conf < 0 else "is unmoved")]
			var bloom: int = int(e.get("bloom_delta", 0))
			if bloom < 0:
				s += " The Bloom is pushed back."
			elif bloom > 0:
				s += " The Bloom spreads."
			var gained: Array = e.get("gained", [])
			if not gained.is_empty():
				s += " Brought home: %s." % count_list(gained)
			return s
		"ignored":
			var s := "Unanswered: %s in %s. %s loses faith in Vigil." % [t["name"], rname, rname]
			if int(e.get("all_delta", 0)) != 0:
				s += " Every nation heard of it."
			if int(e.get("bloom_delta", 0)) > 0:
				s += " The Bloom spreads."
			return s
	return e["text"]


## ["alloy", "whisperer_corpse", "whisperer_corpse"] -> "alloy, whisperer corpse ×2"
static func count_list(ids: Array) -> String:
	var counts := {}
	for it in ids:
		counts[String(it)] = int(counts.get(String(it), 0)) + 1
	var parts: Array[String] = []
	for it in counts:
		parts.append(String(it).replace("_", " ") + (" ×%d" % counts[it] if counts[it] > 1 else ""))
	return ", ".join(parts)


static func _and(items: Array) -> String:
	if items.size() <= 1:
		return "".join(items.map(func(x): return String(x)))
	var head: Array = items.slice(0, items.size() - 1).map(func(x): return String(x))
	return "%s and %s" % [", ".join(head), String(items[-1])]
