class_name DefenseLoot
extends RefCounted

const RARITIES: Array[String] = ["common", "uncommon", "rare", "epic", "legendary"]
const RARITY_COLORS: Array[String] = ["b7c7d9", "91e8a6", "77caff", "c7a0ff", "ffca69"]
const MULTIPLIERS: Array[float] = [1.0, 1.35, 1.8, 2.4, 3.2]
const FRAGMENT_COSTS: Array[int] = [5, 7, 10, 14, 20]
const ATTACHMENTS: Array[String] = ["rapid", "electric", "frost", "blast", "venom", "range", "power", "gravity", "nova"]
const NAMES: Dictionary = {"rapid":"Tempo Petal", "electric":"Livewire Crown", "frost":"Rime Bud", "blast":"Cinder Pod", "venom":"Spore Injector", "range":"Horizon Tendril", "power":"Heartwood Reactor", "gravity":"Anchor Root", "nova":"Sunburst Corolla", "overclock":"Rushbloom Capsule", "overcharge":"Solar Sap Ampoule", "freeze":"Winterwake Flask", "repair":"Coremend Nectar"}
const KIND_COLORS: Dictionary = {"rapid":"6de8ff", "electric":"c6a0ff", "frost":"a4c7ff", "blast":"ffae68", "venom":"9be878", "range":"ffe188", "power":"fb86c3", "gravity":"bb9bff", "nova":"ff7289", "overclock":"6de8ff", "overcharge":"ffe188", "freeze":"a4c7ff", "repair":"91e8a6"}
# The same effect fits the same grid slot throughout the run. Keep flavor
# names on individual items for old saves, but use short names in the UI.
const EFFECT_NAMES := {
	"rapid":"Speed", "frost":"Frost", "blast":"Blast", "range":"Range",
	"electric":"Chain", "power":"Power", "venom":"Venom", "gravity":"Pull", "nova":"Nova",
	"overclock":"Overclock", "overcharge":"Overcharge", "freeze":"Slow field", "repair":"Repair"
}
const BOOSTS := ["overclock", "overcharge", "freeze", "repair"]
const SLOT_COST := 10
const SLOT_LIMIT := 3
const SLOT_SYMBOLS := ["credit","bloom","chest"]
# Draw the prize once, then choose a matching line. The display and payout
# use the same result, including the actual module roll and gross credits.
const SLOT_TABLE: Array[Dictionary] = [
	{"id":"mixed",   "percent":40,"credits":0, "fragments":2,"symbol":""},
	{"id":"pair",    "percent":30,"credits":0, "fragments":0,"symbol":""},
	{"id":"coins",   "percent":16,"credits":25,"fragments":0,"symbol":"credit"},
	{"id":"bloom",   "percent":11,"credits":0, "fragments":0,"symbol":"bloom"},
	{"id":"jackpot", "percent":3, "credits":25,"fragments":0,"symbol":"chest"},
]

static func rarity_index(rarity: String) -> int:
	return maxi(0, RARITIES.find(rarity))

static func rarity_color(rarity: String) -> Color:
	return Color(RARITY_COLORS[rarity_index(rarity)])

static func roll_rarity(rng: RandomNumberGenerator, luck: float = 0.0) -> String:
	var base: Array[float] = [0.58, 0.27, 0.10, 0.04, 0.01]
	var boosted: Array[float] = [0.30, 0.32, 0.22, 0.12, 0.04]
	var draw: float = rng.randf()
	var threshold: float = 0.0
	for i in range(5):
		threshold += lerpf(base[i], boosted[i], clampf(luck, 0.0, 1.0))
		if draw < threshold:
			return RARITIES[i]
	return "legendary"

static func make_item(rng: RandomNumberGenerator, rarity: String, round_no: int, item_id: int, force_kind: String = "", attachment_only: bool = false) -> Dictionary:
	var tier: int = rarity_index(rarity)
	var kind: String = force_kind
	if kind.is_empty():
		var chance: float = 0.20 if tier == 0 else (0.15 if tier == 1 else 0.0)
		if not attachment_only and rng.randf() < chance:
			kind = BOOSTS[rng.randi_range(0, BOOSTS.size() - 1)]
		else:
			kind = ATTACHMENTS[rng.randi_range(0, ATTACHMENTS.size() - 1)]
	var is_attachment: bool = ATTACHMENTS.has(kind)
	var power: float = snappedf(MULTIPLIERS[tier] * rng.randf_range(0.90, 1.10) * (1.0 + 0.006 * (clampi(round_no, 1, 50) - 1)), 0.01) if is_attachment else 1.0
	return fixed_item(item_id,kind,rarity,power)

# Both chest drops and the reels use the same equipment rules.
static func fixed_item(item_id: int, kind: String, rarity: String, power: float) -> Dictionary:
	var tier := rarity_index(rarity)
	var is_attachment := ATTACHMENTS.has(kind)
	var prefixes: Array[String] = ["Workshop", "Verdant", "Moonforged", "Astral", "Last Sunrise"]
	var name_text: String = str(NAMES.get(kind, kind))
	if is_attachment:
		name_text = prefixes[tier] + " " + name_text
	var result: Dictionary = {"id":item_id, "type":"attachment" if is_attachment else "consumable", "kind":kind, "name":name_text, "rarity":RARITIES[tier], "color":KIND_COLORS.get(kind, "b7c7d9"), "power":power}
	result.description = description(result)
	return result

static func description(item: Dictionary) -> String:
	var power: float = float(item.get("power", 1.0))
	match str(item.get("kind", "")):
		"rapid": return "+%d%% fire rate. Matching module bonuses add together." % roundi(20.0 * power)
		"electric": return "Lightning jumps to %d extra enemies." % mini(7, 1 + floori(power))
		"frost": return "Slows hit enemies by %d%% for 2 seconds." % roundi(minf(70.0, 18.0 * power))
		"blast": return "Deals %d%% of bolt damage to enemies near the target." % roundi(minf(300.0, 35.0 * power))
		"venom": return "Deals %d%% of bolt damage per second as poison for 3 seconds." % roundi(30.0 * power)
		"range": return "+%.2f cells of targeting range." % (0.28 * power)
		"power": return "+%d%% bolt damage." % roundi(25.0 * power)
		"gravity": return "Pulls enemies near the target back %.2f cells per shot. Weaker against bosses." % minf(0.8, 0.14 * power)
		"nova": return "Each shot also deals %d%% of bolt damage to enemies near the tower." % roundi(minf(250.0, 20.0 * power))
		"overclock": return "Every tower fires 2× as fast for 20 seconds. Battle only."
		"overcharge": return "Every tower deals 60% more damage for 20 seconds. Battle only."
		"freeze": return "All enemies move 60% slower for 12 seconds. Battle only."
		"repair": return "Restores up to 10 core health. Use at any point during a run."
	return "Unknown equipment."

static func _slot_line(rng: RandomNumberGenerator, row: Dictionary) -> Array:
	if row.symbol != "": return [row.symbol,row.symbol,row.symbol]
	# Both orientations of the other symbols are equally likely. For a pair,
	# choose an independent position for the odd symbol, including the middle.
	var first := rng.randi_range(0,2)
	var second := (first + rng.randi_range(1,2)) % 3
	if row.id == "pair":
		var reels := [SLOT_SYMBOLS[first],SLOT_SYMBOLS[first],SLOT_SYMBOLS[first]]
		reels[rng.randi_range(0,2)] = SLOT_SYMBOLS[second]
		return reels
	return [SLOT_SYMBOLS[first],SLOT_SYMBOLS[second],SLOT_SYMBOLS[3-first-second]]

static func roll_slots(rng: RandomNumberGenerator, round_no: int, item_id: int) -> Dictionary:
	var ticket := rng.randi_range(1,100)
	for row in SLOT_TABLE:
		ticket -= int(row.percent)
		if ticket > 0: continue
		var reels := _slot_line(rng,row)
		var item := {}
		match row.id:
			"pair":
				var boost: String = BOOSTS[rng.randi_range(0,BOOSTS.size()-1)]
				item = fixed_item(item_id,boost,"common",1.0)
			"bloom","jackpot":
				item = make_item(rng,"rare" if row.id == "bloom" else "legendary",round_no,item_id,"",true)
		return {"id":row.id,"reels":reels,"cost":SLOT_COST,"credits":row.credits,"fragments":row.fragments,"item":item}
	return {}
