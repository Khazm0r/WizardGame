extends SceneTree
## Testet die Kampflogik ohne Grafik.
## Aufruf: godot --headless --path . -s scripts/combat/battle_sim.gd
## Nur eine Spezialisierung: ... -s scripts/combat/battle_sim.gd -- --spec=cryomancer
## Kampfsystem Zeitleiste: ... -- --timeline
## Mit Ausrüstung: ... -- --gear=1   (0 = gewöhnlich, 1 = selten, 2 = episch; volles Set, mittlere Werte)

var timeline := false
var gear := -1

func _init() -> void:
	var only := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--spec="):
			only = arg.trim_prefix("--spec=")
		elif arg == "--timeline":
			timeline = true
		elif arg.begins_with("--gear="):
			gear = int(arg.trim_prefix("--gear="))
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
		var b := Battle.new(me, EnemyLibrary.LEBENSHEXE, i + 1)
		var pick_rng := RandomNumberGenerator.new()
		pick_rng.seed = i + 77
		if timeline:
			breaks += _run_timeline(b, setup[3], pick_rng)
		while not timeline and not b.is_over() and b.round_no < 200:
			b.start_round()
			if b.finisher_ready():
				breaks += 1
			var again := true
			while again and not b.is_over():
				var card: SpellCard
				if setup[3]:
					card = b.suggest()
				else:
					var options: Array[SpellCard] = []
					for c in b.skills_now():
						if b.available(c):
							options.append(c)
					card = options[pick_rng.randi() % options.size()]
				assert(card == null or b.available(card))
				again = b.player_act(card)["again"]
			if not b.is_over():
				b.enemy_act()
			if not b.is_over():
				b.end_round()
			assert(b.player.mana >= 0 and b.player.mana <= Battle.MAX_MANA)
			assert(b.player.momentum >= 0 and b.player.momentum <= Battle.MAX_MOMENTUM)
			assert(b.enemy.posture >= 0.0 and b.enemy.posture <= Battle.POSTURE_MAX)
			assert(b.player.allies.size() <= Battle.MAX_ALLIES)
			assert(b.enemy.frost >= 0 and b.enemy.frost < Battle.FROST_MAX)
		assert(b.is_over())
		if b.winner() == b.player:
			wins += 1
			hp_left += b.player.hp
		rounds += b.round_no
	print("%s: Sieg %d%%, Ø %.1f Züge, Ø %.1f Haltungsbrüche, Ø %d Leben übrig bei Sieg" % [
		setup[0], roundi(100.0 * wins / n), float(rounds) / n, float(breaks) / n,
		hp_left / maxi(wins, 1)])


## Ein Kampf mit Zeitleiste: wer die kleinste Zeit hat, handelt. Gibt die Haltungsbrüche zurück.
func _run_timeline(b: Battle, smart: bool, pick_rng: RandomNumberGenerator) -> int:
	var breaks := 0
	b.timeline = true
	b.start_round()
	while not b.is_over() and b.round_no < 200:
		if b.player_turn_next():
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
		assert(b.enemy.posture >= 0.0 and b.enemy.posture <= Battle.POSTURE_MAX)
	return breaks


## Volles Set (Stab, Robe, Amulett) einer Seltenheit mit mittleren Werten.
func _gear_set(rarity: int) -> Array:
	var r: Dictionary = Gear.RARITIES[rarity]
	@warning_ignore("integer_division")
	var mid := func(stat: String) -> int: return (int(r[stat][0]) + int(r[stat][1])) / 2
	var items: Array = []
	for slot: String in Gear.SLOTS:
		var main: String = Gear.MAIN_STAT[slot]
		var stats := {main: mid.call(main)}
		var others: Array = Gear.STAT_ORDER.filter(func(s: String) -> bool: return s != main)
		for k in mini(r["extras"], 2):
			var base: Dictionary = Gear.RARITIES[0]
			stats[others[k]] = (int(base[others[k]][0]) + int(base[others[k]][1])) / 2
		items.append({"slot": slot, "rarity": rarity, "name": "Test", "stats": stats})
	return items
