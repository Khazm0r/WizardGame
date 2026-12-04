class_name Gear
## Ausrüstung: Gegner lassen nach einem Sieg manchmal einen Gegenstand fallen.
## 3 Plätze, jeder mit einem festen Hauptwert:
##   Stab    -> Schaden  (+% auf deine Angriffszauber)
##   Robe    -> Leben    (mehr maximales Leben)
##   Amulett -> Schutz   (−% Schaden, den du nimmst)
## Seltene Gegenstände haben zusätzlich einen zweiten Wert, epische alle drei.
## Alles statisch (überlebt Szenenwechsel) und in user://ausruestung.json gespeichert.

const SAVE_PATH := "user://ausruestung.json"
const BAG_SIZE := 12

const SLOTS := ["stab", "robe", "amulett"]
const SLOT_NAMES := {"stab": "Stab", "robe": "Robe", "amulett": "Amulett"}
const MAIN_STAT := {"stab": "schaden", "robe": "leben", "amulett": "schutz"}
const STAT_ORDER := ["schaden", "leben", "schutz"]
const STAT_COLORS := {"schaden": Color(1.0, 0.5, 0.35), "leben": Color(0.45, 0.9, 0.45), "schutz": Color(0.55, 0.8, 1.0)}

## Hauptwert [min, max] je Seltenheit. Zweitwerte sind so groß wie bei gewöhnlichen Gegenständen.
const RARITIES := [
	{"name": "Gewöhnlich", "color": Color(0.86, 0.84, 0.8),
		"schaden": [3, 5], "leben": [6, 10], "schutz": [2, 4], "extras": 0},
	{"name": "Selten", "color": Color(0.4, 0.7, 1.0),
		"schaden": [6, 9], "leben": [11, 16], "schutz": [4, 6], "extras": 1},
	{"name": "Episch", "color": Color(0.78, 0.5, 1.0),
		"schaden": [10, 13], "leben": [17, 23], "schutz": [7, 9], "extras": 2},
]

## Namen je Platz und Seltenheit (passend zum Wald der Lebenshexe).
const NAMES := {
	"stab": [["Eichenstab", "Haselstab", "Birkenzweig"],
		["Dornenstab", "Rankenstab", "Mondholzstab"],
		["Wurzelzepter", "Blütenstab der Hexe", "Aethyrzweig"]],
	"robe": [["Leinenrobe", "Mooskutte", "Wandererrobe"],
		["Rindenrobe", "Blattmantel", "Rankengewand"],
		["Mantel des Hains", "Blütenrobe", "Aethyrgewand"]],
	"amulett": [["Samenanhänger", "Holzamulett", "Steinring"],
		["Bernsteinamulett", "Dornenring", "Tauperlenkette"],
		["Herz des Waldes", "Lebensstein", "Aethyrsplitter"]],
}

## Je Gegner (Index wie Expedition.ENEMIES): Dropchance und Gewichte Gewöhnlich/Selten/Episch.
const DROPS := [
	{"chance": 0.6, "weights": [75, 22, 3]},
	{"chance": 0.7, "weights": [60, 32, 8]},
	{"chance": 0.85, "weights": [45, 40, 15]},
	{"chance": 1.0, "weights": [0, 70, 30]},     # Boss: immer, mindestens selten
]

static var equipped := {"stab": {}, "robe": {}, "amulett": {}}
static var bag: Array = []
static var _loaded := false


# ---------------------------------------------------------------- Werte

## Summe eines Werts über alle angelegten Gegenstände.
static func total(stat: String) -> int:
	_ensure_loaded()
	var sum := 0
	for slot: String in SLOTS:
		sum += int(equipped[slot].get("stats", {}).get(stat, 0))
	return sum


## Überträgt die Werte der Ausrüstung auf den Spieler (vor dem Kampf).
static func apply(c: Combatant, items: Array = []) -> void:
	_ensure_loaded()
	var list := items.duplicate()
	if list.is_empty():
		for slot: String in SLOTS:
			if not equipped[slot].is_empty():
				list.append(equipped[slot])
	var sums := {"schaden": 0, "leben": 0, "schutz": 0}
	for item: Dictionary in list:
		for stat: String in item["stats"]:
			sums[stat] += int(item["stats"][stat])
	c.max_hp += sums["leben"]
	c.hp = c.max_hp
	c.dmg_bonus = sums["schaden"] / 100.0
	c.armor = minf(sums["schutz"], 40) / 100.0


static func stat_text(stat: String, value: int) -> String:
	match stat:
		"schaden":
			return "+%d %% Schaden" % value
		"leben":
			return "+%d Leben" % value
		_:
			return "%d %% Schutz" % value


## "+10 % Schaden · +6 Leben"
static func stats_line(item: Dictionary) -> String:
	if item.is_empty():
		return "–"
	var parts: Array = []
	for stat: String in STAT_ORDER:
		if item["stats"].has(stat):
			parts.append(stat_text(stat, int(item["stats"][stat])))
	return "  ·  ".join(parts)


static func rarity_color(item: Dictionary) -> Color:
	return RARITIES[int(item.get("rarity", 0))]["color"]


# ---------------------------------------------------------------- Beute

## Würfelt die Beute für Gegner i. Leeres Dictionary = nichts gefallen.
static func roll_drop(enemy_index: int, rng: RandomNumberGenerator = null) -> Dictionary:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var d: Dictionary = DROPS[clampi(enemy_index, 0, DROPS.size() - 1)]
	if rng.randf() >= d["chance"]:
		return {}
	var rarity := rng.rand_weighted(PackedFloat32Array(d["weights"]))
	return make_item(SLOTS[rng.randi() % SLOTS.size()], rarity, rng)


static func make_item(slot: String, rarity: int, rng: RandomNumberGenerator) -> Dictionary:
	var r: Dictionary = RARITIES[rarity]
	var main: String = MAIN_STAT[slot]
	var stats := {main: _roll(r[main], rng)}
	var others: Array = STAT_ORDER.filter(func(s: String) -> bool: return s != main)
	if r["extras"] == 1:
		var s: String = others[rng.randi() % 2]
		stats[s] = _roll(RARITIES[0][s], rng)
	elif r["extras"] == 2:
		for s: String in others:
			stats[s] = _roll(RARITIES[0][s], rng)
	var names: Array = NAMES[slot][rarity]
	return {"slot": slot, "rarity": rarity, "name": names[rng.randi() % names.size()], "stats": stats}


static func _roll(range_: Array, rng: RandomNumberGenerator) -> int:
	return rng.randi_range(int(range_[0]), int(range_[1]))


# ---------------------------------------------------------------- Anlegen, Tasche

## Legt item an. Was vorher dort lag, kommt in die Tasche.
static func equip(item: Dictionary) -> void:
	_ensure_loaded()
	bag.erase(item)
	var old: Dictionary = equipped[item["slot"]]
	equipped[item["slot"]] = item
	if not old.is_empty():
		bag.push_front(old)
	save()


static func bag_full() -> bool:
	_ensure_loaded()
	return bag.size() >= BAG_SIZE


static func add_to_bag(item: Dictionary) -> bool:
	if bag_full():
		return false
	bag.push_front(item)
	save()
	return true


static func discard(item: Dictionary) -> void:
	_ensure_loaded()
	bag.erase(item)
	save()


# ---------------------------------------------------------------- Speichern

static func save() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"equipped": equipped, "bag": bag}, "\t"))


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if typeof(data) != TYPE_DICTIONARY:
		return
	for slot: String in SLOTS:
		equipped[slot] = _clean(data.get("equipped", {}).get(slot, {}))
	bag = []
	for item: Variant in data.get("bag", []):
		var clean := _clean(item)
		if not clean.is_empty():
			bag.append(clean)


## JSON macht aus Zahlen floats – hier wieder ganze Zahlen draus machen.
static func _clean(item: Variant) -> Dictionary:
	if typeof(item) != TYPE_DICTIONARY or not item.has("slot") or not item.has("stats"):
		return {}
	var stats := {}
	for s: String in item["stats"]:
		stats[s] = int(item["stats"][s])
	return {"slot": String(item["slot"]), "rarity": int(item.get("rarity", 0)),
		"name": String(item.get("name", "?")), "stats": stats}
