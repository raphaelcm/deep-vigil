extends RefCounted
## The thin M3 strategy layer (ROADMAP §5, W-Strategy; SPEC §8).
##
## Reads:  player decisions through the verbs below (set_research, purchase, launch,
##         end_week) and MissionResult dictionaries (ROADMAP §5) through resolve().
## Writes: campaign state only (week, credits, Bloom, region Confidence, incidents,
##         research, recovered items, the fallen list, the story log, the ending).
##         Verbs return event dictionaries {"type", "text", ...} for the caller to show.
## Does NOT touch: the roster, battles, or the view. It never reads soldier records;
##         it only copies roster_ids of the dead out of a MissionResult. Time passing
##         ("time" events), recruit purchases and mission specs are handed back to the
##         caller, which applies them to the roster and the battle.
##
## Deterministic: all randomness comes from one RNG seeded at construction.

const Data = preload("res://sim/campaign_data.gd")

var seed_value: int
var rng := RandomNumberGenerator.new()

var week: int = 1                    # 1-based; a Council Review closes every WEEKS_PER_MONTH weeks
var credits: int = Data.START_CREDITS
var bloom: float = 0.0
var scientists: int = Data.START_SCIENTISTS
var act: int = 1

var regions: Dictionary = {}         # id -> {"name", "funding", "confidence", "defected"}
var region_order: Array[String] = []
var incidents: Array = []            # open incidents: {"id", "type", "region", "difficulty", "seed", "expires_week", "opened_week", "aliens"}
var active: Dictionary = {}          # the launched, unresolved incident ({} when none)
var missions_this_week: int = 0
var next_incident_id: int = 1

var research_current: String = ""
var research_progress: Dictionary = {} # id -> points; switching projects keeps progress (RESEARCH.md §1.5)
var research_done: Dictionary = {}   # id -> week completed
var unlocks: Dictionary = {}         # flag -> true; read by battle/roster/view owners
var items: Dictionary = {}           # recovered item id -> count

var collapse_streak: int = 0
var fallen: Array[int] = []          # roster_ids killed, in order
var missions_won: int = 0
var missions_lost: int = 0
var nests_destroyed: int = 0

var state: String = "running"        # "running" | "won" | "lost"
var ending: Dictionary = {}
var story: Array[String] = []        # every event text, prefixed with the week
var history: Array = []              # one snapshot per Council Review


func _init(seed: int = 1) -> void:
	seed_value = seed
	rng.seed = seed
	for r in Data.REGIONS:
		var id: String = r["id"]
		region_order.append(id)
		regions[id] = {"name": r["name"], "funding": r["funding"],
			"confidence": Data.START_CONFIDENCE, "defected": false}
	_spawn_incidents()


# ---------------------------------------------------------------- queries

func month() -> int:
	return (week - 1) / Data.WEEKS_PER_MONTH + 1


func act_name() -> String:
	return Data.ACT_NAMES[act]


func mean_confidence() -> float:
	var total := 0.0
	var n := 0
	for id in region_order:
		if not regions[id]["defected"]:
			total += float(regions[id]["confidence"])
			n += 1
	return total / n if n > 0 else 0.0


func defected_count() -> int:
	var n := 0
	for id in region_order:
		if regions[id]["defected"]:
			n += 1
	return n


func monthly_income() -> int:
	var total := 0
	for id in region_order:
		var r: Dictionary = regions[id]
		if not r["defected"]:
			total += int(r["funding"]) * int(r["confidence"]) / 100
	return total


func research_per_week() -> int:
	return Data.BASE_RESEARCH_PER_WEEK + scientists * Data.RESEARCH_PER_SCIENTIST


## Research projects whose prerequisites and item gates are met and that are not done.
func available_research() -> Array[String]:
	var out: Array[String] = []
	for id in Data.RESEARCH:
		if research_done.has(id):
			continue
		var r: Dictionary = Data.RESEARCH[id]
		var ok := true
		for req in r["requires"]:
			if not research_done.has(req):
				ok = false
		for it in r["needs_items"]:
			if not items.has(it):
				ok = false
		if ok:
			out.append(id)
	return out


func can_launch() -> bool:
	return state == "running" and active.is_empty() and missions_this_week < Data.MISSIONS_PER_WEEK


func find_incident(incident_id: int) -> Dictionary:
	for inc in incidents:
		if int(inc["id"]) == incident_id:
			return inc
	return {}


# ---------------------------------------------------------------- decisions

## Choose the research project. Progress on a project set aside is kept.
func set_research(id: String) -> bool:
	if not available_research().has(id):
		return false
	research_current = id
	return true


## Spend credits. "scientist" takes effect here; "recruit" only takes the credits and the
## caller adds a soldier to the roster.
func purchase(id: String) -> bool:
	if state != "running" or not Data.PURCHASES.has(id):
		return false
	var cost: int = Data.PURCHASES[id]["cost"]
	if credits < cost:
		return false
	credits -= cost
	if id == "scientist":
		scientists += 1
	_say("Bought: %s (-%d credits)." % [Data.PURCHASES[id]["name"], cost])
	return true


## Commit the dropship to an open incident. Returns the mission spec the battle owner
## builds a battle from, or {} if the launch is not allowed.
func launch(incident_id: int) -> Dictionary:
	if not can_launch():
		return {}
	var inc := find_incident(incident_id)
	if inc.is_empty():
		return {}
	incidents.erase(inc)
	active = inc
	missions_this_week += 1
	var t: Dictionary = Data.INCIDENT_TYPES[inc["type"]]
	_say("Launched: %s in %s (tier %d)." % [t["name"], _region_name(inc["region"]), inc["difficulty"]])
	return {"incident_id": inc["id"], "type": inc["type"], "name": t["name"], "region": inc["region"],
		"difficulty": inc["difficulty"], "seed": inc["seed"], "aliens": (inc.get("aliens", Data.alien_mix(int(inc["difficulty"]))) as Array).duplicate()}


## Apply a MissionResult (ROADMAP §5) to the launched incident.
func resolve(result: Dictionary) -> Array:
	var events: Array = []
	if active.is_empty() or state != "running":
		return events
	var inc: Dictionary = active
	active = {}
	var t: Dictionary = Data.INCIDENT_TYPES[inc["type"]]
	var region: String = inc["region"]
	var won: bool = result.get("outcome", "defeat") == "victory"
	var dead := 0
	for s in result.get("soldiers", []):
		if not bool(s.get("alive", true)):
			dead += 1
			fallen.append(int(s.get("roster_id", -1)))

	if inc["type"] == "descent":
		if won:
			_end("won", "source_destroyed", events)
		else:
			_end("lost", "descent_failed", events)
		return events

	var conf_delta: int = (int(t["won_conf"]) if won else int(t["lost_conf"])) - dead * Data.DEATH_CONF_PENALTY
	var bloom_delta: float = float(t["won_bloom"]) if won else float(t["lost_bloom"])
	_change_conf(region, conf_delta)
	bloom = clampf(bloom + bloom_delta, 0.0, Data.BLOOM_MAX)
	var gained: Array[String] = []
	if won:
		missions_won += 1
		for it in t["salvage"]:
			gained.append(it)
		if inc["type"] == "nest":
			nests_destroyed += 1
			if act < 4:
				act = 4
				_event(events, "act", "Act 4: %s. Vigil takes the fight to the nests." % act_name())
	else:
		missions_lost += 1
	# What came off the field is the battle's `recovered` list (ROADMAP §5): every corpse on a won
	# field, only those inside the dropship on an evacuation. aliens_killed is statistics only.
	for it in result.get("recovered", []):
		gained.append(String(it))
	for it in gained:
		items[it] = int(items.get(it, 0)) + 1
	var text := "%s in %s: %s. %s confidence %+d, Bloom %+d.%s%s" % [t["name"], _region_name(region),
		{"victory": "VICTORY", "evacuated": "EVACUATED"}.get(result.get("outcome", ""), "DEFEAT"), _region_name(region), conf_delta, int(bloom_delta),
		(" %d dead." % dead) if dead > 0 else "",
		(" Recovered: %s." % _count_list(gained)) if not gained.is_empty() else ""]
	# The numbers ride along as data so the view can put them in words (view/campaign_words.gd).
	_event(events, "mission", text, {"won": won, "dead": dead, "region": region, "incident_type": inc["type"],
		"outcome": String(result.get("outcome", "defeat")), "conf_delta": conf_delta, "bloom_delta": int(bloom_delta),
		"gained": gained.duplicate()})
	_check_loss(events)
	return events


## Close the week: research, expiries, Bloom growth, Council Review at month end,
## loss checks, then the next week's incidents. Returns events, starting with
## {"type": "time", "days": 7} so the caller can heal and rest the roster.
func end_week() -> Array:
	var events: Array = []
	if state != "running":
		return events
	if not active.is_empty():
		# A launched mission must be resolved first.
		return events
	events.append({"type": "time", "days": Data.DAYS_PER_WEEK, "text": ""})
	_advance_research(events)
	_expire_incidents(events)
	_grow_bloom()
	_check_loss(events)
	if state != "running":
		return events
	if week % Data.WEEKS_PER_MONTH == 0:
		_council_review(events)
		if state != "running":
			return events
	week += 1
	missions_this_week = 0
	_update_act(events)
	_spawn_incidents()
	return events


# ---------------------------------------------------------------- internals

func _advance_research(events: Array) -> void:
	if research_current == "":
		return
	var id := research_current
	research_progress[id] = int(research_progress.get(id, 0)) + research_per_week()
	var r: Dictionary = Data.RESEARCH[id]
	if int(research_progress[id]) < int(r["cost"]):
		return
	research_done[id] = week
	research_progress.erase(id)
	unlocks[r["unlock"]] = true
	research_current = ""
	_event(events, "research", "Research complete: %s. %s" % [r["name"], r["text"]], {"id": id})
	if id == "locate_source":
		act = 5
		var inc := {"id": next_incident_id, "type": "descent", "region": "antarctica",
			"difficulty": int(Data.INCIDENT_TYPES["descent"]["difficulty"]),
			"seed": rng.randi(), "expires_week": 9999, "opened_week": week,
			"aliens": Data.alien_mix(int(Data.INCIDENT_TYPES["descent"]["difficulty"]))}
		next_incident_id += 1
		incidents.append(inc)
		_event(events, "act", "Act 5: %s. The Descent is open. There is no coming back from it." % act_name())


func _expire_incidents(events: Array) -> void:
	var keep: Array = []
	for inc in incidents:
		if int(inc["expires_week"]) > week:
			keep.append(inc)
			continue
		var t: Dictionary = Data.INCIDENT_TYPES[inc["type"]]
		var region: String = inc["region"]
		_change_conf(region, int(t["ignored_conf"]))
		var all_delta: int = int(t["ignored_conf_all"])
		if all_delta != 0:
			for id in region_order:
				if id != region:
					_change_conf(id, all_delta)
		bloom = clampf(bloom + float(t["ignored_bloom"]), 0.0, Data.BLOOM_MAX)
		_event(events, "ignored", "Unanswered: %s in %s. %s confidence %d%s." % [t["name"], _region_name(region),
			_region_name(region), int(t["ignored_conf"]),
			(", everyone else %d" % all_delta) if all_delta != 0 else ""], {"region": region, "incident_type": inc["type"],
			"conf_delta": int(t["ignored_conf"]), "all_delta": all_delta, "bloom_delta": int(t["ignored_bloom"])})
	incidents = keep


func _grow_bloom() -> void:
	var growth := float(Data.BLOOM_PER_WEEK) + defected_count() * Data.BLOOM_PER_DEFECTED_REGION_PER_WEEK
	for inc in incidents:
		if inc["type"] == "nest":
			growth += Data.BLOOM_PER_OPEN_NEST_PER_WEEK
	if unlocks.has("bloom_suppressant"):
		growth *= Data.BLOOM_SUPPRESSANT_FACTOR
	bloom = clampf(bloom + growth, 0.0, Data.BLOOM_MAX)


func _council_review(events: Array) -> void:
	var defections: Array[String] = []
	for id in region_order:
		var r: Dictionary = regions[id]
		if r["defected"]:
			continue
		if int(r["confidence"]) <= Data.DEFECT_AT:
			r["defected"] = true
			defections.append(r["name"])
			# Incidents in a defected region close without effect.
			var keep: Array = []
			for inc in incidents:
				if inc["region"] != id:
					keep.append(inc)
			incidents = keep
		else:
			_change_conf(id, Data.CONFIDENCE_DRIFT)
	var income := monthly_income()
	credits += income
	var mean := mean_confidence()
	if mean < Data.COLLAPSE_BELOW:
		collapse_streak += 1
	else:
		collapse_streak = 0
	var text := "The Council met. The nations paid %d credits." % income
	if not defections.is_empty():
		text += " %s lost all trust in Vigil and went over to the aliens." % " and ".join(defections)
	if collapse_streak > 0:
		text += " The Council is close to shutting Vigil down."
	_event(events, "review", text, {"income": income, "defections": defections})
	history.append(snapshot())
	_check_loss(events)


func snapshot() -> Dictionary:
	var conf: Dictionary = {}
	for id in region_order:
		conf[id] = -1 if regions[id]["defected"] else int(regions[id]["confidence"])
	return {"week": week, "month": month(), "act": act, "credits": credits, "income": monthly_income(),
		"bloom": int(bloom), "mean_conf": int(mean_confidence()), "confidence": conf,
		"research": research_done.keys(), "won": missions_won, "lost": missions_lost, "fallen": fallen.size()}


func _check_loss(events: Array) -> void:
	if state != "running":
		return
	if bloom >= Data.BLOOM_MAX:
		_end("lost", "bloom", events)
	elif defected_count() >= Data.DEFECTIONS_TO_LOSE:
		_end("lost", "defections", events)
	elif collapse_streak >= Data.COLLAPSE_REVIEWS_TO_LOSE:
		_end("lost", "confidence_collapse", events)


func _end(result: String, reason: String, events: Array) -> void:
	state = result
	var held := region_order.size() - defected_count()
	var epithet := ""
	if result == "won":
		if defected_count() == 0 and mean_confidence() >= float(Data.UNITED_MEAN_CONFIDENCE):
			epithet = "united"      # a coalition that held together
		elif defected_count() == 0:
			epithet = "fractured"   # everyone stayed, nobody trusts you
		else:
			epithet = "pyrrhic"     # Earth survives without some of it
	ending = {"result": result, "reason": reason, "epithet": epithet, "week": week, "month": month(),
		"regions_held": held, "bloom": int(bloom), "fallen": fallen.duplicate(),
		"missions_won": missions_won, "missions_lost": missions_lost}
	var texts := {
		"source_destroyed": "The seed-vessel burns under the ice. Earth endures: %s." % epithet,
		"descent_failed": "The Descent failed. Nobody came back up the shafts.",
		"bloom": "The Bloom reached conversion. Earth is no longer ours.",
		"defections": "Too many nations signed with the Concord. Vigil is disbanded.",
		"confidence_collapse": "The Council lost faith in Vigil and shut it down.",
	}
	_event(events, "end", "CAMPAIGN %s: %s" % ["WON" if result == "won" else "LOST", texts[reason]], ending)


func _update_act(events: Array) -> void:
	if act >= 4:
		return
	var target := act
	for i in range(Data.ACT_WEEKS.size()):
		if week >= int(Data.ACT_WEEKS[i]) or bloom >= float(Data.ACT_BLOOM[i]):
			target = maxi(target, i + 1)
	if target > act:
		act = target
		_event(events, "act", "Act %d: %s." % [act, act_name()])


func _spawn_incidents() -> void:
	var free: Array[String] = []
	for id in region_order:
		if regions[id]["defected"]:
			continue
		var busy := false
		for inc in incidents:
			if inc["region"] == id:
				busy = true
		if not busy:
			free.append(id)
	var want: int = Data.INCIDENTS_PER_WEEK[act]
	var spawned := 0
	while spawned < want and not free.is_empty():
		var region: String = free[rng.randi_range(0, free.size() - 1)]
		free.erase(region)
		var type := _pick_type()
		var t: Dictionary = Data.INCIDENT_TYPES[type]
		var weeks: int = int(t["weeks"]) + (1 if unlocks.has("signal_intel") else 0)
		var tier: int = int(t["difficulty"]) + _bloom_tier()
		incidents.append({"id": next_incident_id, "type": type, "region": region,
			"difficulty": tier, "seed": rng.randi(),
			"expires_week": week + weeks - 1, "opened_week": week, "aliens": Data.alien_mix(tier)})
		next_incident_id += 1
		spawned += 1


func _pick_type() -> String:
	var total := 0
	for type in Data.INCIDENT_TYPES:
		var t: Dictionary = Data.INCIDENT_TYPES[type]
		if int(t["min_act"]) <= act:
			total += int(t["weight"])
	var roll := rng.randi_range(1, total)
	for type in Data.INCIDENT_TYPES:
		var t: Dictionary = Data.INCIDENT_TYPES[type]
		if int(t["min_act"]) <= act:
			roll -= int(t["weight"])
			if roll <= 0:
				return type
	return "scout"


func _bloom_tier() -> int:
	return int(bloom) / Data.DIFFICULTY_PER_BLOOM


func _change_conf(region: String, delta: int) -> void:
	if not regions.has(region) or regions[region]["defected"]:
		return
	regions[region]["confidence"] = clampi(int(regions[region]["confidence"]) + delta, 0, 100)


## ["alloy", "whisperer_corpse", "whisperer_corpse"] -> "alloy, whisperer corpse ×2"
func _count_list(ids: Array[String]) -> String:
	var counts := {}
	for it in ids:
		counts[it] = int(counts.get(it, 0)) + 1
	var parts: Array[String] = []
	for it in counts:
		parts.append(String(it).replace("_", " ") + (" ×%d" % counts[it] if counts[it] > 1 else ""))
	return ", ".join(parts)


func _region_name(id: String) -> String:
	return regions[id]["name"] if regions.has(id) else id.capitalize()


func _event(events: Array, type: String, text: String, extra: Dictionary = {}) -> void:
	var e := {"type": type, "text": text}
	e.merge(extra)
	events.append(e)
	_say(text)


func _say(text: String) -> void:
	story.append("W%02d  %s" % [week, text])


# ---------------------------------------------------------------- persistence
# Added by W-Campaign UI so a campaign can be saved between weeks and missions.
# Plain data out and back; no behaviour changes. JSON turns ints into floats, so from_data
# casts every number back to the type the rest of this file expects.

func to_data() -> Dictionary:
	return {"seed_value": seed_value, "rng_seed": str(rng.seed), "rng_state": str(rng.state),
		"week": week, "credits": credits, "bloom": bloom, "scientists": scientists, "act": act,
		"regions": regions.duplicate(true), "region_order": region_order.duplicate(),
		"incidents": incidents.duplicate(true), "active": active.duplicate(true),
		"missions_this_week": missions_this_week, "next_incident_id": next_incident_id,
		"research_current": research_current, "research_progress": research_progress.duplicate(),
		"research_done": research_done.duplicate(), "unlocks": unlocks.duplicate(), "items": items.duplicate(),
		"collapse_streak": collapse_streak, "fallen": fallen.duplicate(),
		"missions_won": missions_won, "missions_lost": missions_lost, "nests_destroyed": nests_destroyed,
		"state": state, "ending": ending.duplicate(true), "story": story.duplicate(), "history": history.duplicate(true)}


static func from_data(d: Dictionary) -> RefCounted:
	var c = load("res://sim/campaign.gd").new(int(d["seed_value"]))
	c.rng.seed = str(d["rng_seed"]).to_int()
	c.rng.state = str(d["rng_state"]).to_int()
	c.week = int(d["week"])
	c.credits = int(d["credits"])
	c.bloom = float(d["bloom"])
	c.scientists = int(d["scientists"])
	c.act = int(d["act"])
	c.regions = {}
	for id in d["regions"]:
		var r: Dictionary = d["regions"][id]
		c.regions[id] = {"name": String(r["name"]), "funding": int(r["funding"]),
			"confidence": int(r["confidence"]), "defected": bool(r["defected"])}
	c.region_order.assign(d["region_order"])
	c.incidents = (d["incidents"] as Array).map(func(inc): return _incident_from_data(inc))
	c.active = _incident_from_data(d["active"]) if not (d["active"] as Dictionary).is_empty() else {}
	c.missions_this_week = int(d["missions_this_week"])
	c.next_incident_id = int(d["next_incident_id"])
	c.research_current = String(d["research_current"])
	c.research_progress = _int_values(d["research_progress"])
	c.research_done = _int_values(d["research_done"])
	c.unlocks = (d["unlocks"] as Dictionary).duplicate()
	c.items = _int_values(d["items"])
	c.collapse_streak = int(d["collapse_streak"])
	c.fallen.assign((d["fallen"] as Array).map(func(x): return int(x)))
	c.missions_won = int(d["missions_won"])
	c.missions_lost = int(d["missions_lost"])
	c.nests_destroyed = int(d["nests_destroyed"])
	c.state = String(d["state"])
	c.ending = (d["ending"] as Dictionary).duplicate(true)
	c.story.assign(d["story"])
	c.history = (d["history"] as Array).duplicate(true)
	return c


static func _incident_from_data(inc: Dictionary) -> Dictionary:
	return {"id": int(inc["id"]), "type": String(inc["type"]), "region": String(inc["region"]),
		"difficulty": int(inc["difficulty"]), "seed": int(inc["seed"]),
		"expires_week": int(inc["expires_week"]), "opened_week": int(inc["opened_week"]),
		"aliens": (inc["aliens"] as Array).map(func(k): return String(k)) if inc.has("aliens") else Data.alien_mix(int(inc["difficulty"]))}


static func _int_values(d: Dictionary) -> Dictionary:
	var out := {}
	for k in d:
		out[String(k)] = int(d[k])
	return out
