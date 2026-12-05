extends Node
## Automatischer Durchlauf (nur für Tests, gestartet von Aetherhold mit --aethershot=<Präfix>):
## Gebiet betreten -> Klasse wählen -> zum ersten Wächter laufen -> E -> Kampf spielen ->
## Beute einstecken -> zurück im Gebiet: I, B, Tab -> H -> zurück im Hub.
## Hängt an der Wurzel, überlebt also die Szenenwechsel.

var shot := ""
var _step := "welt"
var _busy := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(_delta: float) -> void:
	if _busy:
		return
	var scene := get_tree().current_scene
	if scene == null:
		return
	var path := scene.scene_file_path
	if _step == "welt" and path == Expedition.WORLD_SCENE and scene.has_method("_start_fight"):
		_busy = true
		_world_first(scene)
	elif _step == "kampf" and path == Expedition.BATTLE_SCENE:
		_busy = true
		_battle(scene)
	elif _step == "welt2" and path == Expedition.WORLD_SCENE:
		_busy = true
		_world_back(scene)


func _wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func _snap(tag: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s.png" % [shot, tag])
	print("Flowtest: Bild ", tag)


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await get_tree().process_frame


func _world_first(world: Node) -> void:
	print("Flowtest: im Gebiet ", world.scene_file_path, " (", Expedition.level_name(), ")")
	await _wait(2.0)
	# Klassenwahl zu Beginn der Expedition
	var classes := world.find_children("*", "ClassScreen", true, false)
	if not classes.is_empty():
		await _snap("klassenwahl")
		classes[0].pick(&"pyromancer")
		await _wait(1.2)
		var lo := world.find_children("*", "LoadoutScreen", true, false)
		if not lo.is_empty():
			lo[0].confirm()
		await _wait(1.0)
	await _wait(2.5)
	await _snap("gebiet")
	# zum ersten Wächter
	var foe: Node3D = world._foes[0]
	var player: CharacterBody3D = world.player
	var look: Vector3 = world.arena.foe_look_at(0)
	var dir := look - foe.global_position
	dir.y = 0.0
	player.global_position = foe.global_position + dir.normalized() * 2.4 + Vector3.UP * 0.4
	player.get_node("Pivot").rotation.y = atan2(dir.x, dir.z)
	player.get_node("Body").rotation.y = atan2(-dir.x, -dir.z)
	await _wait(1.2)
	print("Flowtest: Prompt: ", world._prompt.text, " sichtbar=", world._prompt.visible)
	await _snap("vor_kampf")
	_step = "kampf"
	_busy = false
	await _key(KEY_E)


func _battle(main: Node) -> void:
	print("Flowtest: Kampf gegen ", Expedition.ENEMIES[Expedition.current]["name"])
	await _wait(3.0)
	Engine.time_scale = 3.0
	var shots := 0
	var t := 0.0
	while is_instance_valid(main) and (main.battle == null or not main.battle.is_over()) and t < 240.0:
		if main.hud != null and main.hud._input_enabled and not main.battle.is_over():
			if shots == 0 or (shots == 1 and main.battle.round_no >= 3):
				Engine.time_scale = 1.0
				await _wait(0.6)
				await _snap("kampf%d" % shots)
				Engine.time_scale = 3.0
				shots += 1
			main._take_turn(main.battle.suggest())
		await _wait(0.25)
		t += 0.25
	Engine.time_scale = 1.0
	if not is_instance_valid(main) or main.battle == null:
		return
	print("Flowtest: Kampf vorbei, Runde ", main.battle.round_no, " Sieger: ", "du" if main.battle.winner() == main.battle.player else "Gegner")
	# Beute einstecken
	for i in 40:
		await _wait(0.25)
		if not is_instance_valid(main):
			break   # Kampfszene schon verlassen (keine Beute)
		var pops := main.find_children("*", "LootPopup", true, false)
		if not pops.is_empty():
			await _wait(0.8)
			await _snap("beute")
			pops[0].stash()
			break
	_step = "welt2"
	_busy = false


func _world_back(world: Node) -> void:
	await _wait(3.0)
	print("Flowtest: zurück im Gebiet, besiegt=", Expedition.defeated, " Figur bei ", world.player.global_position)
	await _snap("zurueck_im_gebiet")
	await _key(KEY_I)
	await _wait(1.0)
	await _snap("ausruestung")
	await _key(KEY_I)
	await _wait(0.6)
	await _key(KEY_TAB)
	await _wait(1.0)
	await _snap("uebersicht")
	await _key(KEY_TAB)
	await _wait(0.6)
	await _key(KEY_B)
	await _wait(1.0)
	await _snap("rucksack")
	await _key(KEY_B)
	await _wait(0.6)
	Engine.set_meta(&"aethershot_back", true)
	_step = "hub"
	await _key(KEY_H)
	print("Flowtest: H gedrückt -> Hub")
