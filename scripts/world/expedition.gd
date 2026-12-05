class_name Expedition
## Ausflug in eine Kampfwelt: 3 Wächter, danach der Boss.
## Es gibt mehrere Gebiete (LEVELS); das Shard-Tor im Hub bestimmt, in welches man reist.
## Merkt sich zwischen den Szenenwechseln (Welt <-> Kampf), was schon besiegt ist,
## welche Klasse/Zauber gewählt wurden und wo die Spielfigur stand.
## Alles statisch, damit es einen Szenenwechsel überlebt.

const BATTLE_SCENE := "res://scenes/main.tscn"
const HUB_SCENE := "res://aetherhold/scenes/aetherhold.tscn"
const BOSS := 3   ## Index des Bosses in ENEMIES (jedes Gebiet: 3 Wächter + Boss)

## Gebiet 0 – Wald der Lebenshexe.
## Wie weit die Gegner am Weg von der Arena entfernt stehen (Boss steht in der Arena).
## Man kommt vom Waldende (along 52) und trifft sie in dieser Reihenfolge, leicht -> schwer.
## look = Aussehen der Figur (ModularCharacter; "model" = fertiges Modell statt der Teile), size = Größe.
## hp und dmg (Faktor auf den Schaden der Züge) steigen von Gegner zu Gegner:
## der erste Wächter ist ein Aufwärmkampf, der Boss der schwerste.
const ENEMIES_WALD := [
	{"name": "Dornenwicht", "hp": 45, "dmg": 0.5, "along": 40.0,
		"moves": [&"dornenstich", &"rankenhieb", &"rindenschild"],
		"look": {"body": "Male", "outfit": "Peasant", "hair": "Hair_Buzzed"}, "size": 0.95},
	{"name": "Rankenwächterin", "hp": 65, "dmg": 0.65, "along": 27.0,
		"moves": [&"dornenstich", &"rankenhieb", &"wurzelzorn", &"rindenschild", &"finte"],
		"look": {"body": "Female", "outfit": "Ranger", "hair": "Hair_Long"}, "size": 1.0},
	{"name": "Wurzelhüter", "hp": 85, "dmg": 0.8, "along": 14.0,
		"moves": [&"rankenhieb", &"wurzelzorn", &"wildwuchs", &"rindenschild", &"dornenhagel"],
		"look": {"body": "Male", "outfit": "Ranger", "hair": "Hair_Beard"}, "size": 1.1},
	{"name": "Lebenshexe", "hp": 120, "dmg": 0.9, "along": 0.0, "boss": true,
		"moves": [],   # leer = alle Züge der Lebenshexe
		"look": {"body": "Female", "outfit": "Peasant", "hair": "Hair_Buns"}, "size": 1.3},
]

## Gebiet 1 – Urwald der vier Lichtungen: Monster aus dem Bestiary-Paket (Puglin, Imp).
## Wo sie stehen, bestimmt die Welt selbst (JungleArena.foe_spot). "portrait" = Bild im Kampf.
## "model" = Monster-Modell, "skin" = Farbvariante der Textur (1–3).
const MONSTER_DIR := "res://Game/Bestiary - Dungeon Monsters Kit[Standard]/Bestiary - Dungeon Monsters Kit[Standard]/Exports/GLB (Godot-Unreal)/"
## "base" = Grunddaten in EnemyLibrary (Züge, Schule); "moves" = welche Züge davon (leer = alle).
## Puglins sind von Natur aus klein (0,93 m), darum die größeren "size"-Werte.
const ENEMIES_URWALD := [
	# flink und einfach: Hauer, Knüppel, Giftpfeil und eine Fallgrube
	{"name": "Puglin-Späher", "id": &"puglin_spaeher", "hp": 60, "dmg": 0.7, "base": &"puglin",
		"moves": [&"hauerstoss", &"knueppelhieb", &"giftpfeil", &"fallgrube", &"borstenfell"],
		"portrait": &"puglin_spaeher",
		"look": {"body": "Male", "outfit": "Peasant", "hair": "None", "model": MONSTER_DIR + "Puglin.glb", "skin": 1}, "size": 1.3},
	# Brandstifter: Funkenregen und die Schwefelbombe (Lunte legen -> Explosion)
	{"name": "Imp-Zündler", "id": &"imp_zuendler", "hp": 75, "dmg": 0.7, "base": &"imp",
		"moves": [&"krallenhieb", &"stachelkeule", &"funkenregen", &"schwefelbombe", &"rauchschleier"],
		"portrait": &"imp_zuendler",
		"look": {"body": "Male", "outfit": "Peasant", "hair": "None", "model": MONSTER_DIR + "Imp.glb", "skin": 1}, "size": 1.0},
	# Schamane: heilt sich, ruft die Ahnen, vergiftet
	{"name": "Puglin-Schamane", "id": &"puglin_schamane", "hp": 95, "dmg": 0.85, "base": &"puglin",
		"moves": [&"knueppelhieb", &"giftpfeil", &"schaedelspalter", &"kraeutersud", &"geisterruf", &"borstenfell", &"stampfen"],
		"portrait": &"puglin_schamane",
		"look": {"body": "Male", "outfit": "Peasant", "hair": "None", "model": MONSTER_DIR + "Puglin.glb", "skin": 2}, "size": 1.6},
	# Boss: alle Züge der Imps, in Phase 2 dazu die Höllenpforte
	{"name": "Imp-Fürst", "id": &"imp_fuerst", "hp": 135, "dmg": 0.88, "base": &"imp", "moves": [], "boss": true,
		"portrait": &"imp_fuerst",
		"look": {"body": "Male", "outfit": "Peasant", "hair": "None", "model": MONSTER_DIR + "Imp.glb", "skin": 3}, "size": 1.5},
]

## Gebiet 2 – Hrimfjord: verschneites Wikingerdorf am Fjord, Nordleute des Frostjarls.
## Wo sie stehen, bestimmt die Welt (VikingArena.foe_spot): Tor, Dorfplatz, Strand, Jarlshalle.
## "male" = Anrede in den Meldungen (sonst gilt die der Grunddaten).
## Raureif-Schleier über den Nordleuten (ModularCharacter.tint)
const FROST := Color(0.6, 0.82, 1.0, 0.38)
const ENEMIES_FJORD := [
	# Späher am Tor: schnell, aber leicht – Aufwärmkampf
	{"name": "Fjordspäher", "id": &"fjordspaeher", "hp": 62, "dmg": 0.7, "base": &"nordmann",
		"moves": [&"wurfaxt", &"schwerthieb", &"schildwall", &"schildbrecher"],
		"portrait": &"fjordspaeher",
		"look": {"body": "Male", "outfit": "Peasant", "hair": "Hair_Buzzed", "tint": FROST}, "size": 1.0},
	# Schildmaid auf dem Dorfplatz: Schildwall und Berserkerwut
	{"name": "Schildmaid Sigrun", "id": &"schildmaid", "hp": 80, "dmg": 0.75, "base": &"nordmann", "male": false,
		"moves": [&"wurfaxt", &"schwerthieb", &"schildbrecher", &"schildwall", &"berserkerwut", &"taeuschung"],
		"portrait": &"schildmaid",
		"look": {"body": "Female", "outfit": "Ranger", "hair": "Hair_Long", "tint": FROST}, "size": 1.05},
	# Runenskalde am Strand: ritzt Eisrunen, trinkt Met
	{"name": "Runenskalde Ulfr", "id": &"runenskalde", "hp": 96, "dmg": 0.85, "base": &"nordmann",
		"moves": [&"schwerthieb", &"schildbrecher", &"eisrune", &"methorn", &"frostbiss", &"schildwall"],
		"portrait": &"runenskalde",
		"look": {"body": "Male", "outfit": "Peasant", "hair": "Hair_Beard", "tint": FROST}, "size": 1.1},
	# Boss: alle Züge, in Phase 2 dazu der Ruf nach Walhall
	{"name": "Frostjarl Hrimgar", "id": &"frostjarl", "hp": 140, "dmg": 0.9, "base": &"nordmann", "moves": [], "boss": true,
		"portrait": &"frostjarl",
		"look": {"body": "Male", "outfit": "Ranger", "hair": "Hair_Beard", "tint": Color(0.5, 0.78, 1.0, 0.6)}, "size": 1.35},
]

## Gebiet 3 – Shenlan: Bergtempel im Abendlicht, Mönche des Donnerabts.
## Wo sie stehen, bestimmt die Welt (ShenlanArena.foe_spot): Bambushain, Vorhof, Pagode, Haupthalle.
## Gewitterschimmer über den Tempelkriegern (Schule Sturm)
const DONNER := Color(1.0, 0.84, 0.5, 0.32)
const ENEMIES_SHENLAN := [
	# Wächter im Bambushain: Stabstöße und Eiserne Haut – Aufwärmkampf
	{"name": "Bambuswächter", "id": &"bambuswaechter", "hp": 64, "dmg": 0.7, "base": &"moench",
		"moves": [&"stabstoss", &"bambusstab", &"eiserne_haut", &"bergsturz"],
		"portrait": &"bambuswaechter",
		"look": {"body": "Male", "outfit": "Peasant", "hair": "Hair_Buzzed", "tint": DONNER}, "size": 1.0},
	# Laternenmönch im Vorhof: hundert Schläge, Lotusmeditation, Schattenschritt
	{"name": "Laternenmönch Kian", "id": &"laternenmoench", "hp": 82, "dmg": 0.75, "base": &"moench",
		"moves": [&"stabstoss", &"kranichtritt", &"eiserne_haut", &"hundert_schlaege", &"lotus", &"schattenschritt", &"bergsturz"],
		"portrait": &"laternenmoench",
		"look": {"body": "Male", "outfit": "Peasant", "hair": "None", "tint": DONNER}, "size": 1.05},
	# Klingentänzerin vor der Pagode: sammelt Chi für die Donnerfaust, Donnerkuss raubt Leben
	{"name": "Klingentänzerin Mei", "id": &"klingentaenzerin", "hp": 98, "dmg": 0.85, "base": &"moench", "male": false,
		"moves": [&"kranichtritt", &"bergsturz", &"chi_sammeln", &"donnerkuss", &"schattenschritt", &"hundert_schlaege", &"stabstoss"],
		"portrait": &"klingentaenzerin",
		"look": {"body": "Female", "outfit": "Ranger", "hair": "Hair_Buns", "tint": DONNER}, "size": 1.05},
	# Boss: alle Züge, in Phase 2 dazu der Ruf der Unsterblichen
	{"name": "Donnerabt Lei Shen", "id": &"donnerabt", "hp": 142, "dmg": 0.9, "base": &"moench", "moves": [], "boss": true,
		"portrait": &"donnerabt",
		"look": {"body": "Male", "outfit": "Ranger", "hair": "Hair_Beard", "tint": Color(1.0, 0.8, 0.4, 0.42)}, "size": 1.35},
]

## Die Gebiete. "world" = Szene zum Herumlaufen, "enemies" = Gegnerliste,
## "arena" = eigene Kampfkulisse (sonst die Waldlichtung bzw. der Urwald).
const LEVELS := [
	{"name": "Wald der Lebenshexe", "world": "res://scenes/expedition.tscn", "enemies": ENEMIES_WALD},
	{"name": "Urwald der vier Lichtungen", "world": "res://scenes/expedition_jungle.tscn", "enemies": ENEMIES_URWALD},
	{"name": "Hrimfjord", "world": "res://scenes/expedition_viking.tscn", "enemies": ENEMIES_FJORD, "arena": "viking"},
	{"name": "Shenlan", "world": "res://scenes/expedition_ostasien.tscn", "enemies": ENEMIES_SHENLAN, "arena": "ostasien"},
]

static var level := 0                     ## aktuelles Gebiet (Index in LEVELS)
## Gegner und Welt-Szene des aktuellen Gebiets (bei start() gesetzt; Name wie früher die Konstanten)
static var ENEMIES: Array = ENEMIES_WALD
static var WORLD_SCENE: String = LEVELS[0]["world"]

static var active := false
static var defeated: Array[bool] = [false, false, false, false]
static var current := -1                  ## gegen wen gerade gekämpft wird
static var spec: StringName = &""         ## gewählte Spezialisierung (gleich nach dem Spielstart in Aetherhold)
static var loadout: Array = []            ## gewählte Zauber
static var return_pos := Vector3.INF      ## hier steht man nach dem Kampf wieder
static var return_yaw := 0.0


## Neue Runde im Gebiet lvl (-1 = im aktuellen Gebiet bleiben).
static func start(lvl := -1) -> void:
	if lvl >= 0:
		set_level(lvl)
	active = true
	defeated = [false, false, false, false]
	current = -1
	# Klasse und Zauber bleiben: gewählt wird gleich nach dem Spielstart in Aetherhold
	return_pos = Vector3.INF


static func set_level(lvl: int) -> void:
	level = clampi(lvl, 0, LEVELS.size() - 1)
	ENEMIES = LEVELS[level]["enemies"]
	WORLD_SCENE = LEVELS[level]["world"]


static func level_name() -> String:
	return LEVELS[level]["name"]

static func reset() -> void:
	active = false
	current = -1


static func in_battle() -> bool:
	return active and current >= 0


static func has_loadout() -> bool:
	return spec != &"" and not loadout.is_empty()


static func guards_left() -> int:
	var n := 0
	for i in BOSS:
		if not defeated[i]:
			n += 1
	return n


static func is_boss(i: int) -> bool:
	return i == BOSS


## Kampfdaten (wie EnemyLibrary.LEBENSHEXE) für Gegner i:
## nur die gewählten Züge, Schaden und Heilung mit "dmg" verkleinert.
static func enemy_def(i: int) -> Dictionary:
	var info: Dictionary = ENEMIES[i]
	# Grunddaten je Gegner: ohne "base" (Wald) die Lebenshexe, im Urwald Puglin oder Imp
	var base: Dictionary = EnemyLibrary.base(info.get("base", &"lebenshexe"))
	var def: Dictionary = base.duplicate()
	def["name"] = info["name"]
	def["hp"] = info["hp"]
	for key: String in ["portrait", "school", "male"]:
		if info.has(key):
			def[key] = info[key]
	var wanted: Array = info["moves"]
	var moves: Array = []
	for m: Dictionary in base["moves"]:
		if wanted.is_empty() or m["id"] in wanted:
			moves.append(_scaled(m, info["dmg"]))
	# Finten nur, wenn beide Züge, die dahinterstecken können, auch dabei sind
	var ids: Array = moves.map(func(m: Dictionary) -> StringName: return m["id"])
	moves = moves.filter(func(m: Dictionary) -> bool:
		return not m.has("options") or (m["options"] as Array).all(func(o: StringName) -> bool: return o in ids))
	def["moves"] = moves
	return def


static func _scaled(move: Dictionary, f: float) -> Dictionary:
	var m := move.duplicate()
	for key in ["dmg", "heal"]:
		if m.has(key):
			m[key] = maxi(1, roundi(m[key] * f))
	if m.has("then"):
		m["then"] = _scaled(m["then"], f)
	return m


## Nach einem Sieg: Gegner abhaken. true = das war der Boss.
static func mark_won() -> bool:
	if current >= 0:
		defeated[current] = true
	var boss := current == BOSS
	current = -1
	return boss
