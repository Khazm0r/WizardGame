class_name Expedition
## Ausflug in die Kampfwelt: 3 Wächter, danach der Boss.
## Merkt sich zwischen den Szenenwechseln (Welt <-> Kampf), was schon besiegt ist,
## welche Klasse/Zauber gewählt wurden und wo die Spielfigur stand.
## Alles statisch, damit es einen Szenenwechsel überlebt.

const WORLD_SCENE := "res://scenes/expedition.tscn"
const BATTLE_SCENE := "res://scenes/main.tscn"
const HUB_SCENE := "res://hub/scenes/hub.tscn"
const BOSS := 3   ## Index des Bosses in ENEMIES

## Wie weit die Gegner am Weg von der Arena entfernt stehen (Boss steht in der Arena).
## Man kommt vom Waldende (along 52) und trifft sie in dieser Reihenfolge, leicht -> schwer.
## look = Aussehen der Figur (ModularCharacter), size = Größe.
## hp und dmg (Faktor auf den Schaden der Lebenshexe-Züge) steigen von Gegner zu Gegner:
## der erste Wächter ist ein Aufwärmkampf, der Boss der schwerste.
const ENEMIES := [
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

static var active := false
static var defeated: Array[bool] = [false, false, false, false]
static var current := -1                  ## gegen wen gerade gekämpft wird
static var spec: StringName = &""         ## gewählte Spezialisierung (ab dem 2. Kampf fest)
static var loadout: Array = []            ## gewählte Zauber
static var return_pos := Vector3.INF      ## hier steht man nach dem Kampf wieder
static var return_yaw := 0.0


static func start() -> void:
	active = true
	defeated = [false, false, false, false]
	current = -1
	spec = &""
	loadout = []
	return_pos = Vector3.INF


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
	var def: Dictionary = EnemyLibrary.LEBENSHEXE.duplicate()
	def["name"] = info["name"]
	def["hp"] = info["hp"]
	var wanted: Array = info["moves"]
	var moves: Array = []
	for m: Dictionary in EnemyLibrary.LEBENSHEXE["moves"]:
		if wanted.is_empty() or m["id"] in wanted:
			moves.append(_scaled(m, info["dmg"]))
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
