extends SceneTree
## Testet die Kampflogik ohne Grafik.
## Aufruf: godot --headless --path . -s scripts/combat/battle_sim.gd

func _init() -> void:
	var pyro: Dictionary = SpellLibrary.SPECS[&"pyromancer"]
	var duel: Dictionary = SpellLibrary.SPECS[&"duelist"]
	var alt: Array = [&"glutfunke", &"feuerwoge", &"glutfalle", &"flammensturm", &"glutklinge", &"aschenschild"]
	var alt2: Array = [&"klingenhieb", &"ausfall", &"klingenwirbel", &"meisterhieb", &"klingenparade", &"abwehrhaltung"]
	for setup: Array in [["Pyromancer, kluge Antworten", &"pyromancer", pyro["default"], true],
			["Pyromancer mit Falle und Sturm", &"pyromancer", alt, true],
			["Pyromancer, zufällige Antworten", &"pyromancer", pyro["default"], false],
			["Duelist, kluge Antworten", &"duelist", duel["default"], true],
			["Duelist mit Wirbel und Abwehr", &"duelist", alt2, true],
			["Duelist, zufällige Antworten", &"duelist", duel["default"], false]]:
		var wins := 0
		var rounds := 0
		var hp_left := 0
		var breaks := 0
		var n := 1000
		for i in n:
			var b := Battle.new(SpellLibrary.make_player("A", setup[1], 100, setup[2]), EnemyLibrary.LEBENSHEXE, i + 1)
			var pick_rng := RandomNumberGenerator.new()
			pick_rng.seed = i + 77
			while not b.is_over() and b.round_no < 200:
				b.start_round()
				if b.finisher_ready():
					breaks += 1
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
				b.player_act(card)
				if not b.is_over():
					b.enemy_act()
				if not b.is_over():
					b.end_round()
				assert(b.player.mana >= 0 and b.player.mana <= Battle.MAX_MANA)
				assert(b.player.momentum >= 0 and b.player.momentum <= Battle.MAX_MOMENTUM)
				assert(b.enemy.posture >= 0.0 and b.enemy.posture <= Battle.POSTURE_MAX)
			assert(b.is_over())
			if b.winner() == b.player:
				wins += 1
				hp_left += b.player.hp
			rounds += b.round_no
		print("%s: Sieg %d%%, Ø %.1f Züge, Ø %.1f Haltungsbrüche, Ø %d Leben übrig bei Sieg" % [
			setup[0], roundi(100.0 * wins / n), float(rounds) / n, float(breaks) / n,
			hp_left / maxi(wins, 1)])
	quit()
