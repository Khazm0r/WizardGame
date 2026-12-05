extends SceneTree
## Testet die Kampfwelt-Gegner ohne Grafik: je Gegner kluge und zufällige Antworten.
## Aufruf: godot --headless --path . -s scripts/world/expedition_sim.gd
## Anderes Gebiet: ... -s scripts/world/expedition_sim.gd -- --level=1

func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--level="):
			Expedition.set_level(int(arg.trim_prefix("--level=")))
	print("Gebiet %d – %s" % [Expedition.level, Expedition.level_name()])
	var specs: Array = []
	for spec: StringName in SpellLibrary.SPECS:
		if SpellLibrary.is_playable(spec):
			specs.append(spec)
	for i in Expedition.ENEMIES.size():
		var smart := _run(i, specs, true)
		var rnd := _run(i, specs, false)
		print("%-16s klug: Sieg %3d%%, Ø %4.1f Züge, Ø %3d Leben übrig  |  zufällig: Sieg %3d%%" % [
			Expedition.ENEMIES[i]["name"], smart[0], smart[1], smart[2], rnd[0]])
	quit()


func _run(idx: int, specs: Array, smart: bool) -> Array:
	var wins := 0
	var rounds := 0
	var hp_left := 0
	var n := 0
	for spec: StringName in specs:
		for i in 100:
			n += 1
			var b := Battle.new(SpellLibrary.make_player("A", spec, 100, SpellLibrary.SPECS[spec]["default"]), Expedition.enemy_def(idx), i + 1)
			var rng := RandomNumberGenerator.new()
			rng.seed = i + 77
			var steps := 0
			b.start_round()
			while not b.is_over() and steps < 900:
				steps += 1
				var next := b.next_actor()
				if next["kind"] == &"ally":
					b.ally_act(next["ally"])
				elif next["kind"] == &"player":
					b.player_act(b.suggest() if smart else _random(b, rng))
				else:
					b.enemy_act()
					if not b.is_over():
						b.end_round()
					if not b.is_over():
						b.start_round()
			if b.winner() == b.player:
				wins += 1
				hp_left += b.player.hp
			rounds += b.round_no
	return [roundi(100.0 * wins / n), float(rounds) / n, hp_left / maxi(wins, 1)]


func _random(b: Battle, rng: RandomNumberGenerator) -> SpellCard:
	var options: Array[SpellCard] = []
	for c in b.skills_now():
		if b.available(c):
			options.append(c)
	return options[rng.randi() % options.size()] if not options.is_empty() else null
