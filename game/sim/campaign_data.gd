extends RefCounted
## Campaign data for the thin M3 campaign (ROADMAP §5, W-Strategy).
## Pure constants: no state, no logic. campaign.gd reads these; tuning happens here.
##
## The thin campaign keeps four player decisions, because each one trades soldiers,
## time or a region against the others:
##   1. Which incident to answer this week (or none, to let the squad heal).
##   2. What to research next.
##   3. What to spend credits on (recruits vs. scientists).
##   4. When to commit to the final operation.
## Everything else in SPEC §8 (globe, interception, base building, engineering,
## salvage sales, countermoves, defection win-back) is cut for M3.

const DAYS_PER_WEEK := 7
const WEEKS_PER_MONTH := 4
const MISSIONS_PER_WEEK := 1          # one dropship

const START_CREDITS := 120
const START_CONFIDENCE := 60
const START_SCIENTISTS := 0
const BASE_RESEARCH_PER_WEEK := 10    # research points from the starting lab staff
const RESEARCH_PER_SCIENTIST := 3

# --- Regions. Funding is paid monthly: funding * confidence / 100.
const REGIONS := [
	{"id": "north_america", "name": "North America", "funding": 45},
	{"id": "europe", "name": "Europe", "funding": 40},
	{"id": "east_asia", "name": "East Asia", "funding": 40},
	{"id": "south_america", "name": "South America", "funding": 30},
	{"id": "africa", "name": "Africa", "funding": 30},
]

# --- Council Review (end of each month).
const DEFECT_AT := 0                  # a region at or below this at review defects
const DEFECTIONS_TO_LOSE := 3         # majority of the five regions
const COLLAPSE_BELOW := 30            # mean confidence of non-defected regions
const COLLAPSE_REVIEWS_TO_LOSE := 2   # consecutive reviews below COLLAPSE_BELOW
const UNITED_MEAN_CONFIDENCE := 50   # a won campaign with no defections and this mean is "united"
const CONFIDENCE_DRIFT := 2           # every non-defected region recovers this much at review
                                      # (lets a neglected region come back if you start answering it)

# --- The Bloom: the one escalation clock (SPEC §8.6). 100 = conversion = loss.
const BLOOM_MAX := 100
const BLOOM_PER_WEEK := 1
const BLOOM_PER_DEFECTED_REGION_PER_WEEK := 1
const BLOOM_PER_OPEN_NEST_PER_WEEK := 2
const BLOOM_SUPPRESSANT_FACTOR := 0.5 # weekly growth multiplier once researched

# --- Acts (SPEC §3.3). Acts 1-3 follow the aliens' plan: they begin on the calendar, or earlier
# if the Bloom gets there first. Driving them by Bloom alone stalled campaigns for players who
# kept the Bloom down (no nests, so no beacon, so no endgame). Act 4 starts with the first nest
# destroyed; act 5 when the source is located.
const ACT_WEEKS := [1, 4, 8]          # week at which acts 1, 2, 3 begin at the latest
const ACT_BLOOM := [0, 20, 40]        # Bloom at which acts 1, 2, 3 begin at the earliest
const ACT_NAMES := ["", "First Contact", "Open War", "The Bloom", "Counteroffensive", "The Source"]

# --- Incidents per week, by act (index = act). Each week's incidents are in distinct regions.
const INCIDENTS_PER_WEEK := [0, 2, 3, 3, 3, 3]

# --- Incident types.
# difficulty: base tier; effective tier = difficulty + floor(bloom / DIFFICULTY_PER_BLOOM).
# weeks: how long it stays open. ignored_*: applied when it expires unanswered (per week for nests).
# won_* / lost_*: applied on mission result. salvage: items the site yields on victory.
const DIFFICULTY_PER_BLOOM := 30
const INCIDENT_TYPES := {
	"scout": {"name": "Scout landing", "min_act": 1, "weight": 4, "difficulty": 1, "weeks": 1,
		"won_conf": 8, "won_bloom": -1, "lost_conf": -6, "lost_bloom": 2,
		"ignored_conf": -5, "ignored_bloom": 1, "ignored_conf_all": 0,
		"salvage": ["alloy"]},
	"harvest": {"name": "Harvest raid", "min_act": 1, "weight": 3, "difficulty": 2, "weeks": 1,
		"won_conf": 12, "won_bloom": -2, "lost_conf": -10, "lost_bloom": 3,
		"ignored_conf": -10, "ignored_bloom": 3, "ignored_conf_all": 0,
		"salvage": ["power_cell"]},
	"terror": {"name": "Terror attack", "min_act": 2, "weight": 2, "difficulty": 3, "weeks": 1,
		"won_conf": 18, "won_bloom": -3, "lost_conf": -15, "lost_bloom": 4,
		"ignored_conf": -18, "ignored_bloom": 4, "ignored_conf_all": -3,
		"salvage": []},
	"nest": {"name": "Nest", "min_act": 3, "weight": 2, "difficulty": 3, "weeks": 3,
		"won_conf": 10, "won_bloom": -8, "lost_conf": -8, "lost_bloom": 3,
		"ignored_conf": -6, "ignored_bloom": 0, "ignored_conf_all": 0,
		"salvage": ["concord_beacon"]},
	"descent": {"name": "The Descent", "min_act": 5, "weight": 0, "difficulty": 4, "weeks": 99,  # fixed tier: no Bloom scaling
		"won_conf": 0, "won_bloom": 0, "lost_conf": 0, "lost_bloom": 0,
		"ignored_conf": 0, "ignored_bloom": 0, "ignored_conf_all": 0,
		"salvage": []},
}
# The aliens a mission of each tier holds (creator, 2026-12-13: the number of aliens is one lever,
# tougher breeds another). Same count at tiers 1-3; Bulwarks (docs/ALIENS.md §3.3) take Whisperer
# places as the tier rises; tier 4 adds a seventh. Playtest numbers.
const ALIEN_MIX := {
	1: ["whisperer", "whisperer", "rattler", "whisperer", "rattler", "whisperer"],
	2: ["whisperer", "bulwark", "rattler", "whisperer", "rattler", "whisperer"],
	3: ["bulwark", "whisperer", "rattler", "bulwark", "rattler", "whisperer"],
	4: ["bulwark", "whisperer", "rattler", "bulwark", "rattler", "whisperer", "rattler"],
}


static func alien_mix(tier: int) -> Array:
	return (ALIEN_MIX[clampi(tier, 1, 4)] as Array).duplicate()


const DEATH_CONF_PENALTY := 2         # region confidence lost per soldier killed there

# --- Purchases. "recruit" is fulfilled by the roster owner; campaign only takes the credits.
const PURCHASES := {
	"recruit": {"name": "Recruit a soldier", "cost": 30},
	"scientist": {"name": "Hire a scientist", "cost": 50},
}

# --- Research. requires: research ids; needs_items: recovered item ids (presence, not count).
# unlock: a flag other systems read (battle loadouts, intel UI). Strategic effects are applied by campaign.gd.
const RESEARCH := {
	"whisperer_autopsy": {"name": "Whisperer autopsy", "cost": 20, "requires": [], "needs_items": ["whisperer_corpse"],
		"unlock": "intel_whisperer", "text": "Whisperers share what they see. Kill the one that spots you."},
	"rattler_autopsy": {"name": "Rattler autopsy", "cost": 20, "requires": [], "needs_items": ["rattler_corpse"],
		"unlock": "intel_rattler", "text": "Rattlers hunt by heat and sound, not sight."},
	"alien_alloys": {"name": "Alien alloys", "cost": 30, "requires": [], "needs_items": ["alloy"],
		"unlock": "composite_armor", "text": "Composite plate: +2 HP for every soldier."},
	"coherent_weapons": {"name": "Coherent weapons", "cost": 60, "requires": ["alien_alloys"], "needs_items": ["power_cell"],
		"unlock": "coherent_rifle", "text": "Coherent rifles: more damage, no ammunition."},
	"signal_interception": {"name": "Signal interception", "cost": 40, "requires": ["whisperer_autopsy"], "needs_items": [],
		"unlock": "signal_intel", "text": "Incidents stay open a week longer."},
	"bloom_suppressant": {"name": "Bloom suppressant", "cost": 40, "requires": ["rattler_autopsy"], "needs_items": [],
		"unlock": "bloom_suppressant", "text": "The Bloom spreads half as fast."},
	"locate_source": {"name": "Locate the source", "cost": 60, "requires": ["signal_interception"], "needs_items": ["concord_beacon"],
		"unlock": "source_located", "text": "The signal leads under the Antarctic ice. The Descent is ready."},
}
