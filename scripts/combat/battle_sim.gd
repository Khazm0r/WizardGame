extends SceneTree
## Testet die Kampflogik ohne Grafik.
## Aufruf: godot --headless --path . -s scripts/combat/battle_sim.gd
## Nur eine Spezialisierung: ... -s scripts/combat/battle_sim.gd -- --spec=cryomancer
## Mit Ausrüstung: ... -- --gear=1   (0 = gewöhnlich, 1 = selten, 2 = episch; volles Set, mittlere Werte)
## Gegner eines Gebiets statt der Lebenshexe: ... -- --level=1 --foe=3   (foe: 0–2 Wächter, 3 Boss)

var gear := -1
var foe_def: Dictionary = EnemyLibrary.LEBENSHEXE

func _init() -> void:
	var only := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--spec="):
			only = arg.trim_prefix("--spec=")
		elif arg.begins_with("--gear="):
			gear = int(arg.trim_prefix("--gear="))
		elif arg.begins_with("--level="):
			Expedition.set_level(int(arg.trim_prefix("--level=")))
			foe_def = Expedition.enemy_def(Expedition.BOSS)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--foe="):
			foe_def = Expedition.enemy_def(clampi(int(arg.trim_prefix("--foe=")), 0, Expedition.ENEMIES.size() - 1))
	if foe_def != EnemyLibrary.LEBENSHEXE:
		print("Gegner: %s (%d Leben)" % [foe_def["name"], foe_def["hp"]])
	# je Spezialisierung: Standard-Auswahl, mit einem Setup-/Buff-Zauber statt
	# Platz 2, und zufällig gespielt
	var setups: Array = []
	for spec: StringName in SpellLibrary.SPECS:
		if not SpellLibrary.is_playable(spec):
			continue
		var info: Dictionary = SpellLibrary.SPECS[spec]
		setups.append(["%s, kluge Antworten" % info["name"], spec, info["default"], true])
		for id: StringName in info["pool"]:
			if id not in info["default"] and SpellLibrary.CARDS[id][3] in [SpellCard.Kind.BUFF, SpellCard.Kind.SUMMON]:
				var alt: Array = info["default"].duplicate()
				alt[1] = id
				setups.append(["%s mit %s" % [info["name"], id], spec, alt, true])
				break
		setups.append(["%s, zufällige Antworten" % info["name"], spec, info["default"], false])
	for setup: Array in setups:
		if only != "" and String(setup[1]) != only:
			continue
		_run(setup)
	quit()


func _run(setup: Array) -> void:
	var wins := 0
	var rounds := 0
	var hp_left := 0
	var breaks := 0
	var n := 1000
	for i in n:
		var me := SpellLibrary.make_player("A", setup[1], 100, setup[2])
		if gear >= 0:
			Gear.apply(me, _gear_set(gear))
		var b := Battle.new(me, foe_def, i + 1)
		var pick_rng := RandomNumberGenerator.new()
		pick_rng.seed = i + 77
		breaks += _run_timeline(b, setup[3], pick_rng)
		assert(b.is_over())
		if b.winner() == b.player:
			wins += 1
			hp_left += b.player.hp
		rounds += b.round_no
	print("%s: Sieg %d%%, Ø %.1f Züge, Ø %.1f Haltungsbrüche, Ø %d Leben übrig bei Sieg" % [
		setup[0], roundi(100.0 * wins / n), float(rounds) / n, float(breaks) / n,
		hp_left / maxi(wins, 1)])


## Ein Kampf auf der Zeitleiste: wer die kleinste Zeit hat (du, Verbündete, Gegner), handelt. Gibt die Haltungsbrüche zurück.
func _run_timeline(b: Battle, smart: bool, pick_rng: RandomNumberGenerator) -> int:
	var breaks := 0
	b.start_round()
	while not b.is_over() and b.round_no < 200:
		var next := b.next_actor()
		if next["kind"] == &"ally":
			b.ally_act(next["ally"])
		elif next["kind"] == &"player":
			var card: SpellCard
			if smart:
				card = b.suggest()
			else:
				var options: Array[SpellCard] = []
				for c in b.skills_now():
					if b.available(c):
						options.append(c)
				card = options[pick_rng.randi() % options.size()]
			assert(card == null or b.available(card))
			b.player_act(card)
		else:
			b.enemy_act()
			if not b.is_over():
				b.end_round()
				b.start_round()
				if b.finisher_ready():
					breaks += 1
		assert(b.player.mana >= 0 and b.player.mana <= Battle.MAX_MANA)
		assert(b.player.momentum >= 0 and b.player.momentum <= Battle.MAX_MOMENTUM)
		assert(b.enemy.posture >= 0.0 and b.enemy.posture <= Battle.POSTURE_MAX)
		assert(b.player.allies.size() <= Battle.MAX_ALLIES)
		assert(b.enemy.frost >= 0 and b.enemy.frost < Battle.FROST_MAX)
	return breaks


## Volles Set (alle Gegenstands-Plätze, ohne Runen) einer Seltenheit mit mittleren Werten.
## Zweitwerte reihum verteilt, damit kein Wert bevorzugt wird.
func _gear_set(rarity: int) -> Array:
	var r: Dictionary = Gear.RARITIES[rarity]
	@warning_ignore("integer_division")
	var mid := func(range_: Array) -> int: return (int(range_[0]) + int(range_[1])) / 2
	var items: Array = []
	var turn := 0
	for slot: String in Gear.ITEM_SLOTS:
		var main: String = Gear.MAIN_STAT[slot]
		var stats := {main: mid.call(r[main])}
		var others: Array = Gear.STAT_ORDER.filter(func(s: String) -> bool: return s != main)
		for k in mini(r["extras"], 2):
			var s: String = others[(turn + k) % others.size()]
			stats[s] = mid.call(Gear.EXTRA_VALUES[s])
		turn += 1
		items.append({"slot": slot, "rarity": rarity, "name": "Test", "stats": stats})
	return items
