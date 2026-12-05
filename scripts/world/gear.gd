class_name Gear
## Ausrüstung: Gegner lassen nach einem Sieg manchmal einen Gegenstand fallen.
## 8 Plätze. Sieben davon tragen Gegenstände mit einem festen Hauptwert:
##   Hut     -> Schutz            Stab    -> Schaden
##   Robe    -> Leben             Ring    -> Geschwindigkeit
##   Hose    -> Leben             Amulett -> Schutz
##   Schuhe  -> Geschwindigkeit
## Der achte Platz (Runen) nimmt direkt eine Rune auf.
## Seltene Gegenstände haben zusätzlich einen Zweitwert, epische zwei (Zweitwerte
## sind kleiner als Hauptwerte, siehe EXTRA_VALUES).
## Stab und Robe haben außerdem Sockel für Runen (gewöhnlich/selten 1, episch 2).
## Runen gibt es nur von Bossen; sie geben einen festen Wert und lassen sich tauschen.
##
## WERTE SIND FLACH (ganze Zahlen). Wie viel Prozent sie bringen, rechnet pct() aus –
## mit abnehmendem Ertrag, damit kein Wert ausartet:
##
##     Prozent = Obergrenze × Wert / (Wert + Halbwert)
##
##   Schaden          Obergrenze 60 %, Halbwert 120  ->  am Anfang 2 Punkte ≈ 1 %
##   Schutz           Obergrenze 40 %, Halbwert 120  ->  am Anfang 3 Punkte ≈ 1 %
##   Geschwindigkeit  Obergrenze 30 %, Halbwert  90  ->  am Anfang 3 Punkte ≈ 1 %
##   Leben            1 Punkt = 1 Lebenspunkt (in % vom Grundleben 100)
##
## Beim Halbwert hat man genau die halbe Obergrenze (120 Schaden = +30 %).
## Weil Leben, Schutz und Geschwindigkeit je zwei Plätze haben, sind ihre Hauptwerte
## etwas kleiner als der Schaden des Stabs. Ein volles episches Set mit gemischten
## Runen landet bei etwa +20 % Schaden, +15 % Schutz, +11 % Geschwindigkeit und
## +70 Leben – stark, aber nie "unverwundbar" oder "doppelt so schnell".
## Alles statisch (überlebt Szenenwechsel) und in user://ausruestung.json gespeichert.

const SAVE_PATH := "user://ausruestung.json"
const SAVE_VERSION := 2      ## 1 = alte %-Werte, 2 = flache Werte
const BAG_SIZE := 24
const STACK_MAX := 99          ## gleiche Gegenstände stapeln sich bis zu 99× auf einem Platz
const BASE_HP := 100

## Alle Plätze in Anzeige-Reihenfolge. "rune" ist der Runenplatz (dort liegt eine Rune).
const SLOTS := ["hut", "robe", "hose", "schuhe", "stab", "ring", "amulett", "rune"]
## Plätze für normale Gegenstände (ohne Runenplatz) – darüber wird die Beute gewürfelt.
const ITEM_SLOTS := ["hut", "robe", "hose", "schuhe", "stab", "ring", "amulett"]
const SLOT_NAMES := {"hut": "Hut", "robe": "Robe", "hose": "Hose", "schuhe": "Schuhe",
	"stab": "Stab", "ring": "Ring", "amulett": "Amulett", "rune": "Rune"}
## Überschriften der Platz-Karten (der Runenplatz heißt dort "Runen")
const SLOT_TITLES := {"hut": "Hut", "robe": "Robe", "hose": "Hose", "schuhe": "Schuhe",
	"stab": "Stab", "ring": "Ring", "amulett": "Amulett", "rune": "Runen"}
const MAIN_STAT := {"hut": "schutz", "robe": "leben", "hose": "leben", "schuhe": "geschwindigkeit",
	"stab": "schaden", "ring": "geschwindigkeit", "amulett": "schutz"}
const STAT_ORDER := ["schaden", "leben", "schutz", "geschwindigkeit"]
const STAT_NAMES := {"schaden": "Schaden", "leben": "Leben", "schutz": "Schutz", "geschwindigkeit": "Geschwindigkeit"}
const STAT_COLORS := {"schaden": Color(1.0, 0.5, 0.35), "leben": Color(0.45, 0.9, 0.45),
	"schutz": Color(0.55, 0.8, 1.0), "geschwindigkeit": Color(1.0, 0.86, 0.35)}
const STAT_HINTS := {"schaden": "mehr Schaden deiner Angriffszauber",
	"leben": "mehr maximales Leben",
	"schutz": "weniger Schaden, den du nimmst",
	"geschwindigkeit": "mehr Tempo: du bist im Kampf öfter dran"}

## Kurve je Wert: [Obergrenze, Halbwert]  (siehe oben)
const CURVE := {"schaden": [0.60, 120.0], "schutz": [0.40, 120.0], "geschwindigkeit": [0.30, 90.0]}

## Plätze mit Runensockeln (Waffe und Rüstung)
const SOCKET_SLOTS := ["stab", "robe"]
const SOCKETS := [1, 1, 2]   ## je Seltenheit

## Hauptwert [min, max] je Seltenheit. Schaden hat nur den Stab als Hauptquelle, Leben,
## Schutz und Geschwindigkeit je zwei Plätze – deshalb sind deren Hauptwerte etwas kleiner.
const RARITIES := [
	{"name": "Gewöhnlich", "color": Color(0.86, 0.84, 0.8),
		"schaden": [6, 10], "leben": [5, 8], "schutz": [5, 9], "geschwindigkeit": [4, 7], "extras": 0},
	{"name": "Selten", "color": Color(0.4, 0.7, 1.0),
		"schaden": [12, 18], "leben": [9, 13], "schutz": [10, 14], "geschwindigkeit": [8, 12], "extras": 1},
	{"name": "Episch", "color": Color(0.78, 0.5, 1.0),
		"schaden": [20, 26], "leben": [14, 18], "schutz": [16, 21], "geschwindigkeit": [13, 17], "extras": 2},
]

## Zweitwerte [min, max] (gleich für alle Seltenheiten) – kleiner als Hauptwerte,
## weil sieben Gegenstände zusammen viele davon haben.
const EXTRA_VALUES := {"schaden": [3, 6], "leben": [3, 6], "schutz": [3, 7], "geschwindigkeit": [3, 5]}

## Runenwerte je Seltenheit (Bosse geben seltene oder epische Runen)
const RUNE_VALUES := [
	{"schaden": [5, 8], "leben": [6, 9], "schutz": [6, 9], "geschwindigkeit": [5, 7]},
	{"schaden": [8, 12], "leben": [10, 14], "schutz": [9, 13], "geschwindigkeit": [8, 11]},
	{"schaden": [13, 18], "leben": [15, 20], "schutz": [14, 20], "geschwindigkeit": [12, 16]},
]
const RUNE_NAMES := {"schaden": "Glutrune", "leben": "Lebensrune", "schutz": "Rindenrune", "geschwindigkeit": "Windrune"}

## Namen je Platz und Seltenheit (passend zum Wald der Lebenshexe).
const NAMES := {
	"stab": [["Eichenstab", "Haselstab", "Birkenzweig"],
		["Dornenstab", "Rankenstab", "Mondholzstab"],
		["Wurzelzepter", "Blütenstab der Hexe", "Aethyrzweig"]],
	"robe": [["Leinenrobe", "Mooskutte", "Wandererrobe"],
		["Rindenrobe", "Blattmantel", "Rankengewand"],
		["Mantel des Hains", "Blütenrobe", "Aethyrgewand"]],
	"amulett": [["Samenanhänger", "Holzamulett", "Kieselkette"],
		["Bernsteinamulett", "Dornenanhänger", "Tauperlenkette"],
		["Herz des Waldes", "Lebensstein", "Aethyrsplitter"]],
	"ring": [["Kupferring", "Weidenring", "Knochenring"],
		["Silberring", "Federring", "Windring"],
		["Ring des Sturms", "Aethyrring", "Siegel des Hains"]],
	"hut": [["Filzhut", "Strohhut", "Wollkappe"],
		["Moosspitzhut", "Rindenhut", "Krähenfederhut"],
		["Hut der Waldhexe", "Kronenhut des Hains", "Aethyrspitzhut"]],
	"hose": [["Leinenhose", "Wollhose", "Flickenhose"],
		["Rankenhose", "Rindenbeinlinge", "Moosgamaschen"],
		["Wurzelhose", "Beinkleid des Hains", "Aethyrbeinkleid"]],
	"schuhe": [["Bastschuhe", "Lederschuhe", "Wanderstiefel"],
		["Moosstiefel", "Federschuhe", "Rehlederstiefel"],
		["Stiefel des Windes", "Wurzelschreiter", "Aethyrsohlen"]],
}

## Je Gegner (Index wie Expedition.ENEMIES): Dropchance, Gewichte Gewöhnlich/Selten/Episch,
## und ob eine Rune fällt (nur der Boss).
const DROPS := [
	{"chance": 0.6, "weights": [75, 22, 3], "rune": 0.0},
	{"chance": 0.7, "weights": [60, 32, 8], "rune": 0.0},
	{"chance": 0.85, "weights": [45, 40, 15], "rune": 0.0},
	{"chance": 1.0, "weights": [0, 70, 30], "rune": 1.0},     # Boss: immer, mindestens selten + Rune
]

static var equipped := {"hut": {}, "robe": {}, "hose": {}, "schuhe": {},
	"stab": {}, "ring": {}, "amulett": {}, "rune": {}}
static var bag: Array = []
static var _loaded := false


# ---------------------------------------------------------------- Formel

## Flacher Wert -> Anteil (0.1 = 10 %). Leben: Anteil am Grundleben.
static func pct(stat: String, flat: float) -> float:
	if flat <= 0.0:
		return 0.0
	if not CURVE.has(stat):
		return flat / BASE_HP
	var cap: float = CURVE[stat][0]
	var half: float = CURVE[stat][1]
	return cap * flat / (flat + half)


## "+9,1 %" – für Tooltips
static func pct_label(stat: String, flat: float) -> String:
	var p := pct(stat, flat) * 100.0
	return ("+%.1f %%" % p).replace(".", ",") if p < 10.0 else "+%d %%" % roundi(p)


## Tooltip-Text für einen Wert, z. B. "20 Schaden ≈ +7,1 % mehr Schaden deiner Angriffszauber"
static func pct_tooltip(stat: String, flat: float) -> String:
	var t := "%d %s  =  %s\n%s" % [roundi(flat), STAT_NAMES[stat], pct_label(stat, flat), STAT_HINTS[stat]]
	if CURVE.has(stat):
		var cap: float = CURVE[stat][0]
		t += "\n(abnehmender Ertrag, höchstens %d %%)" % roundi(cap * 100.0)
	else:
		t += "\n(vom Grundleben %d)" % BASE_HP
	return t


# ---------------------------------------------------------------- Werte

static func is_rune(item: Dictionary) -> bool:
	return item.get("slot", "") == "rune"


static func sockets(item: Dictionary) -> int:
	return (item.get("runes", []) as Array).size()


## Werte eines Gegenstands inklusive eingesetzter Runen.
static func item_stats(item: Dictionary) -> Dictionary:
	var out := {}
	if item.is_empty():
		return out
	for s: String in item.get("stats", {}):
		out[s] = int(out.get(s, 0)) + int(item["stats"][s])
	for rune: Dictionary in item.get("runes", []):
		for s: String in rune.get("stats", {}):
			out[s] = int(out.get(s, 0)) + int(rune["stats"][s])
	return out


## Summe eines Werts über alle angelegten Gegenstände (mit Runen).
static func total(stat: String) -> int:
	_ensure_loaded()
	var sum := 0
	for slot: String in SLOTS:
		sum += int(item_stats(equipped[slot]).get(stat, 0))
	return sum


## Überträgt die Werte der Ausrüstung auf den Spieler (vor dem Kampf).
static func apply(c: Combatant, items: Array = []) -> void:
	_ensure_loaded()
	var list := items.duplicate()
	if list.is_empty():
		for slot: String in SLOTS:
			if not equipped[slot].is_empty():
				list.append(equipped[slot])
	var sums := {}
	for s: String in STAT_ORDER:
		sums[s] = 0
	for item: Dictionary in list:
		var st := item_stats(item)
		for s: String in st:
			sums[s] = int(sums.get(s, 0)) + int(st[s])
	c.max_hp += sums["leben"]
	c.hp = c.max_hp
	c.dmg_bonus = pct("schaden", sums["schaden"])
	c.armor = pct("schutz", sums["schutz"])
	c.speed = pct("geschwindigkeit", sums["geschwindigkeit"])


## Tempo im Kampf: Grundwert der Klasse × (1 + Geschwindigkeit der Ausrüstung).
static func tempo(spec: StringName) -> int:
	return roundi(SpellLibrary.spec_speed(spec) * (1.0 + pct("geschwindigkeit", total("geschwindigkeit"))))


## "+20 Schaden"
static func stat_text(stat: String, value: int) -> String:
	return "+%d %s" % [value, STAT_NAMES[stat]]


## "+20 Schaden  ·  +6 Leben" (mit Runen)
static func stats_line(item: Dictionary) -> String:
	if item.is_empty():
		return "–"
	var st := item_stats(item)
	var parts: Array = []
	for stat: String in STAT_ORDER:
		if st.has(stat):
			parts.append(stat_text(stat, int(st[stat])))
	return "  ·  ".join(parts)


## Überschrift einer Platz-Karte ("Runen" für den Runenplatz)
static func slot_title(slot: String) -> String:
	return SLOT_TITLES.get(slot, SLOT_NAMES.get(slot, slot))


static func rarity_color(item: Dictionary) -> Color:
	return RARITIES[int(item.get("rarity", 0))]["color"]


## Bei Runen: Farbe ihres Werts (zum Einfärben des Runensteins)
static func rune_stat(rune: Dictionary) -> String:
	var st: Dictionary = rune.get("stats", {})
	return st.keys()[0] if not st.is_empty() else "schaden"


# ---------------------------------------------------------------- Beute

## Alles, was Gegner i fallen lässt (Gegenstand und beim Boss eine Rune).
static func roll_drops(enemy_index: int, rng: RandomNumberGenerator = null) -> Array:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var out: Array = []
	var item := roll_drop(enemy_index, rng)
	if not item.is_empty():
		out.append(item)
	var d: Dictionary = DROPS[clampi(enemy_index, 0, DROPS.size() - 1)]
	if rng.randf() < float(d["rune"]):
		out.append(make_rune(STAT_ORDER[rng.randi() % STAT_ORDER.size()], 2 if rng.randf() < 0.3 else 1, rng))
	return out


## Würfelt den Gegenstand für Gegner i. Leeres Dictionary = nichts gefallen.
static func roll_drop(enemy_index: int, rng: RandomNumberGenerator = null) -> Dictionary:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var d: Dictionary = DROPS[clampi(enemy_index, 0, DROPS.size() - 1)]
	if rng.randf() >= d["chance"]:
		return {}
	var rarity := rng.rand_weighted(PackedFloat32Array(d["weights"]))
	return make_item(ITEM_SLOTS[rng.randi() % ITEM_SLOTS.size()], rarity, rng)


static func make_item(slot: String, rarity: int, rng: RandomNumberGenerator) -> Dictionary:
	var r: Dictionary = RARITIES[rarity]
	var main: String = MAIN_STAT[slot]
	var stats := {main: _roll(r[main], rng)}
	var others: Array = STAT_ORDER.filter(func(s: String) -> bool: return s != main)
	for k in int(r["extras"]):
		var s: String = others.pop_at(rng.randi() % others.size())
		stats[s] = _roll(EXTRA_VALUES[s], rng)
	var names: Array = NAMES[slot][rarity]
	var item := {"slot": slot, "rarity": rarity, "name": names[rng.randi() % names.size()], "stats": stats}
	if slot in SOCKET_SLOTS:
		item["runes"] = _empty_sockets(SOCKETS[rarity])
	return item


static func make_rune(stat: String, rarity: int, rng: RandomNumberGenerator) -> Dictionary:
	var name: String = RUNE_NAMES[stat]
	if rarity >= 2:
		name = "Große " + name
	return {"slot": "rune", "rarity": rarity, "name": name,
		"stats": {stat: _roll(RUNE_VALUES[rarity][stat], rng)}}


static func _empty_sockets(n: int) -> Array:
	var a: Array = []
	for i in n:
		a.append({})
	return a


static func _roll(range_: Array, rng: RandomNumberGenerator) -> int:
	return rng.randi_range(int(range_[0]), int(range_[1]))


# ---------------------------------------------------------------- Anlegen, Tasche, Runen

## Legt item an (aus der Tasche: eins vom Stapel). Was vorher dort lag, kommt in die Tasche.
## Runen kommen dabei auf den Runenplatz (equipped["rune"]) – Sockel: socket_rune().
## false, wenn dafür kein Platz in der Tasche ist.
static func equip(item: Dictionary) -> bool:
	_ensure_loaded()
	if item.is_empty() or not equipped.has(item.get("slot", "")):
		return false
	var old: Dictionary = equipped[item["slot"]]
	if not room_to_swap(item, old):
		return false
	var one := _take_one(item)
	equipped[one["slot"]] = one
	if not old.is_empty():
		_put_back(old)
	save()
	return true


## Setzt rune (aus der Tasche: eine vom Stapel) in Sockel idx von item.
## Eine alte Rune dort kommt in die Tasche. false, wenn dafür kein Platz ist.
static func socket_rune(item: Dictionary, idx: int, rune: Dictionary) -> bool:
	_ensure_loaded()
	var runes: Array = item.get("runes", [])
	if idx < 0 or idx >= runes.size():
		return false
	var old: Dictionary = runes[idx]
	if not room_to_swap(rune, old):
		return false
	runes[idx] = _take_one(rune)
	if not old.is_empty():
		_put_back(old)
	save()
	return true


## Nimmt die Rune aus Sockel idx zurück in die Tasche (nur wenn Platz ist).
static func unsocket_rune(item: Dictionary, idx: int) -> bool:
	_ensure_loaded()
	var runes: Array = item.get("runes", [])
	if idx < 0 or idx >= runes.size() or runes[idx].is_empty() or not can_add(runes[idx]):
		return false
	_put_back(runes[idx])
	runes[idx] = {}
	save()
	return true


## Erster freier Sockel (oder -1)
static func free_socket(item: Dictionary) -> int:
	var runes: Array = item.get("runes", [])
	for i in runes.size():
		if runes[i].is_empty():
			return i
	return -1


## Wie viele Stück auf diesem Platz liegen (Stapel).
static func count(item: Dictionary) -> int:
	return maxi(1, int(item.get("count", 1)))


## Können a und b auf einem Stapel liegen? Gleicher Platz, Seltenheit, Name, Werte
## und keine eingesetzten Runen (leere Sockel zählen nur, wenn es gleich viele sind).
static func stackable(a: Dictionary, b: Dictionary) -> bool:
	if a.is_empty() or b.is_empty():
		return false
	if a.get("slot") != b.get("slot") or int(a.get("rarity", 0)) != int(b.get("rarity", 0)) 			or a.get("name") != b.get("name") or a.get("stats", {}) != b.get("stats", {}):
		return false
	var ra: Array = a.get("runes", [])
	var rb: Array = b.get("runes", [])
	if ra.size() != rb.size():
		return false
	for r: Dictionary in ra + rb:
		if not r.is_empty():
			return false
	return true


## Alle Plätze belegt (ein passender, nicht voller Stapel kann trotzdem noch etwas aufnehmen – siehe can_add).
static func bag_full() -> bool:
	_ensure_loaded()
	return bag.size() >= BAG_SIZE


## Passt item (mit seiner Anzahl) noch in die Tasche – auf freie Plätze oder passende Stapel?
static func can_add(item: Dictionary) -> bool:
	_ensure_loaded()
	if item.is_empty():
		return false
	var need := count(item)
	for it: Dictionary in bag:
		if stackable(it, item):
			need -= STACK_MAX - count(it)
	need -= (BAG_SIZE - bag.size()) * STACK_MAX
	return need <= 0


## Legt item in die Tasche: erst auf passende Stapel, der Rest auf freie Plätze.
## false (und nichts verändert), wenn es nicht ganz passt.
static func add_to_bag(item: Dictionary) -> bool:
	if not can_add(item):
		return false
	_put_back(item)
	save()
	return true


## Wirft einen Gegenstand vom Stapel weg (all = den ganzen Stapel).
static func discard(item: Dictionary, all := false) -> void:
	_ensure_loaded()
	var i := _bag_index(item)
	if i < 0:
		return
	if all or count(bag[i]) <= 1:
		bag.remove_at(i)
	else:
		_set_count(bag[i], count(bag[i]) - 1)
	save()


## Liegt genau dieses Dictionary (oder ein gleiches) in der Tasche?
static func in_bag(item: Dictionary) -> bool:
	_ensure_loaded()
	return not item.is_empty() and _bag_index(item) >= 0


## Position in der Tasche – zuerst genau dieses Dictionary, sonst ein gleiches.
static func _bag_index(item: Dictionary) -> int:
	for i in bag.size():
		if is_same(bag[i], item):
			return i
	return bag.find(item)


static func _set_count(item: Dictionary, n: int) -> void:
	if n > 1:
		item["count"] = n
	else:
		item.erase("count")


## Nimmt eins von item (in der Tasche) weg und gibt dieses eine Stück zurück.
## Liegt item nicht in der Tasche (z. B. frische Beute), ist es selbst das Stück.
static func _take_one(item: Dictionary) -> Dictionary:
	var i := _bag_index(item)
	if i < 0:
		item.erase("count")
		return item
	var stack: Dictionary = bag[i]
	if count(stack) <= 1:
		bag.remove_at(i)
		stack.erase("count")
		return stack
	_set_count(stack, count(stack) - 1)
	var one := stack.duplicate(true)
	one.erase("count")
	return one


## Ist nach dem Herausnehmen von item noch Platz für old (das zurück in die Tasche muss)?
static func room_to_swap(item: Dictionary, old: Dictionary) -> bool:
	if old.is_empty():
		return true
	var i := _bag_index(item)
	if i < 0:
		return true     # frische Beute: wie bisher, old kommt notfalls trotzdem in die Tasche
	if count(bag[i]) <= 1:
		return true     # der Platz wird frei
	return can_add(old)


## In die Tasche legen (auf Stapel, sonst vorn auf einen neuen Platz) – ohne Platzprüfung.
static func _put_back(item: Dictionary) -> void:
	var left := count(item)
	for it: Dictionary in bag:
		if left <= 0:
			break
		if stackable(it, item) and count(it) < STACK_MAX:
			var n := mini(left, STACK_MAX - count(it))
			_set_count(it, count(it) + n)
			left -= n
	var free_first := true
	while left > 0:
		var piece := item if free_first else item.duplicate(true)
		free_first = false
		var n := mini(left, STACK_MAX)
		_set_count(piece, n)
		bag.push_front(piece)
		left -= n


# ---------------------------------------------------------------- Speichern

static func save() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"version": SAVE_VERSION, "equipped": equipped, "bag": bag}, "\t"))


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if typeof(data) != TYPE_DICTIONARY:
		return
	var old := int(data.get("version", 1)) < SAVE_VERSION
	var saved: Variant = data.get("equipped", {})
	if typeof(saved) != TYPE_DICTIONARY:
		saved = {}
	for slot: String in SLOTS:
		# alte Stände ohne Hut/Hose/Schuhe/Runenplatz: Platz bleibt leer
		var it := _clean(saved.get(slot, {}), old)
		if it.get("slot", "") != slot:
			it = {}
		it.erase("count")
		equipped[slot] = it
	bag = []
	for item: Variant in data.get("bag", []):
		var clean := _clean(item, old)
		if not clean.is_empty():
			bag.append(clean)
	if old:
		save()


## JSON macht aus Zahlen floats – hier wieder ganze Zahlen draus machen.
## migrate: alte %-Werte (Version 1) in flache Werte umrechnen.
static func _clean(item: Variant, migrate := false) -> Dictionary:
	if typeof(item) != TYPE_DICTIONARY or not item.has("slot") or not item.has("stats"):
		return {}
	var slot := String(item["slot"])
	if slot != "rune" and not MAIN_STAT.has(slot):
		return {}
	var stats := {}
	for s: String in item["stats"]:
		if not STAT_NAMES.has(s):
			continue
		var v := int(item["stats"][s])
		if migrate:
			# alt: x % -> neu: so viele Punkte, dass es am Anfang der Kurve gleich viel bringt
			v = v * 2 if s == "schaden" else (v * 3 if s == "schutz" else v)
		stats[s] = v
	var rarity := clampi(int(item.get("rarity", 0)), 0, RARITIES.size() - 1)
	var out := {"slot": slot, "rarity": rarity, "name": String(item.get("name", "?")), "stats": stats}
	var n := clampi(int(item.get("count", 1)), 1, STACK_MAX)   # fehlt bei alten Ständen -> 1
	if n > 1:
		out["count"] = n
	if slot in SOCKET_SLOTS:
		var runes: Array = []
		for r: Variant in item.get("runes", []):
			runes.append(_clean(r) if typeof(r) == TYPE_DICTIONARY and not (r as Dictionary).is_empty() else {})
		while runes.size() < SOCKETS[rarity]:
			runes.append({})
		out["runes"] = runes
	return out
