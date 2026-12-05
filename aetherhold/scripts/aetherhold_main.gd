extends "res://aetherhold/scripts/hub.gd"
## Aetherhold als Main-Hub des Spiels (Experiment).
## Baut auf dem Asset-Skript hub.gd auf und hängt das Spiel daran:
##  - Shard-Anker -> echte Gebiete (Expedition.LEVELS) über den Ladebildschirm
##  - Rückkehr aus dem Gebiet: man steht vor dem Anker, durch den man gereist ist
##  - I: Ausrüstung · B: Rucksack · Tab: Übersicht · K: Klasse · E: benutzen · H: Hilfe · F12: Screenshot
##  - Klassenwahl gleich nach dem Spielstart (gilt für alle Gebiete)
## Die Demo-Tasten des Assets (U: Shard freischalten, K: Angriff) sind hier aus.

## Welcher Anker führt in welches Gebiet (Index in Expedition.LEVELS).
## blau (Frost) = Hrimfjord (verschneites Wikingerdorf), grün (Hain) = Urwald,
## violett (Totenmark) = Wald der Lebenshexe, gold (Sturm) = Shenlan.
const SHARD_LEVELS := {"frost": 2, "hain": 1, "toten": 0, "sturm": 3}
## Merkt sich, durch welchen Anker man gereist ist (für die Rückkehr)
const RETURN_META := &"aetherhold_return_anchor"

var _gear: CanvasLayer      ## offenes Fenster: Ausrüstung (I), Übersicht (Tab) oder Rucksack (B)
var _shot := ""             ## Testmodus: --aethershot=<Pfad-Präfix> macht Testbilder und beendet
var _choosing := false      ## Klassenwahl ist offen


func _ready() -> void:
	# Vor hub.gd: Anker umbenennen und freischalten, damit Schild und Farben gleich stimmen
	unlocked.clear()
	for a in $Anchors.get_children():
		if SHARD_LEVELS.has(a.shard_id):
			var lvl: int = SHARD_LEVELS[a.shard_id]
			a.display_name = str(Expedition.LEVELS[lvl]["name"])
			if ResourceLoader.exists(str(Expedition.LEVELS[lvl]["world"])):
				unlocked.append(a.shard_id)
	$UI/Help.text = "AETHERHOLD\nWASD laufen   Shift rennen   Leertaste springen   Maus umsehen   Mausrad Zoom\n" \
		+ "E benutzen (Shard-Anker, Hallen …)   I Ausrüstung   B Rucksack   Tab Übersicht   K Klasse   Esc Menü   H Hilfe aus/an"
	# Titel oben statt in der Bildmitte, damit er nicht über den Ankerschildern liegt
	for l in [$UI/Title, $UI/Subtitle]:
		l.anchor_top = 0.0
		l.anchor_bottom = 0.0
	$UI/Title.offset_top = 120.0
	$UI/Title.offset_bottom = 210.0
	$UI/Subtitle.offset_top = 205.0
	$UI/Subtitle.offset_bottom = 300.0
	_place_player_on_return()
	player.get_node("Pivot/SpringArm3D/Camera3D").make_current()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--aethershot="):
			_shot = arg.trim_prefix("--aethershot=")
		elif arg.begins_with("--hubviews="):
			_take_views(arg.trim_prefix("--hubviews="))
	if _shot != "":
		_take_test_shots()
	# Mondnacht-Stimmung (Himmel, Licht, Nebel, Oberflächen). Zeile raus = alte helle Goldene Stunde.
	preload("res://aetherhold/scripts/aetherhold_mood.gd").apply(self)
	# Klasse gleich nach dem Spielstart wählen (gilt dann für alle Gebiete; K wählt neu).
	# Testläufe nehmen ohne Nachfrage den Pyromancer.
	if not Expedition.has_loadout():
		if _shot != "" or Array(OS.get_cmdline_user_args()).any(func(a: String) -> bool: return a.begins_with("--hubviews=")):
			Expedition.spec = &"pyromancer"
			Expedition.loadout = SpellLibrary.SPECS[&"pyromancer"]["default"].duplicate()
		else:
			_choose_class.call_deferred()
	super._ready()


# ---------------------------------------------------------------- Klasse wählen

## Klasse -> Spezialisierung -> Zauber. Beim Spielstart automatisch, sonst mit K.
func _choose_class() -> void:
	if _choosing:
		return
	_choosing = true
	busy = true
	player.frozen = true
	ui.set_prompt("")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var classes := ClassScreen.new()
	add_child(classes)
	classes.setup()
	var spec: StringName = await classes.chosen
	var info: Dictionary = SpellLibrary.SPECS[spec]
	var pre: Array = Expedition.loadout if spec == Expedition.spec else info["default"]
	var loadout := LoadoutScreen.new()
	add_child(loadout)
	loadout.setup(info["name"], info["pool"], pre, "Bestätigen", info.get("later", []))
	var ids: Array = await loadout.confirmed
	Expedition.spec = spec
	Expedition.loadout = ids
	_choosing = false
	busy = false
	player.frozen = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	ui.toast("%s gewählt  ·  Tempo %d" % [info["name"], Gear.tempo(spec)])
	if focus:
		ui.set_prompt(focus.get_prompt())


func _unhandled_input(event: InputEvent) -> void:
	if busy or _choosing or (_gear != null and not _gear is Backpack):
		return
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	# Rucksack offen: eine dieser Tasten schließt ihn zuerst (nur ein Fenster auf einmal)
	if _gear is Backpack:
		if event.keycode not in [KEY_I, KEY_TAB, KEY_E]:
			return
		(_gear as Backpack).close()
	match event.keycode:
		KEY_E:
			if focus:
				focus.interact(self)
		KEY_I:
			_open_gear()
		KEY_B:
			_open_gear(Backpack.new())
		KEY_TAB:
			_open_gear(StatsScreen.new())
		KEY_K:
			if _gear == null:
				_choose_class()
		KEY_F12:
			var path := "user://aetherhold_%d.png" % Time.get_unix_time_from_system()
			get_viewport().get_texture().get_image().save_png(path)
			print("Screenshot gespeichert: ", ProjectSettings.globalize_path(path))


# ---------------------------------------------------------------- Ausrüstung

func _open_gear(screen: CanvasLayer = null) -> void:
	_gear = screen if screen != null else GearScreen.new()
	add_child(_gear)
	if not _gear is Backpack:            # beim Rucksack darf man weiterlaufen
		ui.set_prompt("")
		player.set_physics_process(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_gear.closed.connect(func() -> void:
		_gear = null
		player.set_physics_process(true)
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		if focus:
			ui.set_prompt(focus.get_prompt()))


# ---------------------------------------------------------------- Shard-Anker -> Gebiete

func travel(anchor: Node3D) -> void:
	if not SHARD_LEVELS.has(anchor.shard_id):
		super.travel(anchor)   # Anker ohne Gebiet: Platzhalter-Reise des Assets
		return
	var lvl: int = SHARD_LEVELS[anchor.shard_id]
	busy = true
	player.frozen = true
	ui.set_prompt("")
	Engine.set_meta(RETURN_META, anchor.shard_id)
	Expedition.start(lvl)   # neue Runde im Gebiet hinter diesem Anker: 3 Wächter + Boss
	# Die Figur bleibt am Boden: der Anker leuchtet auf, das Bild blendet in sein Licht, dann Ladebildschirm
	ui.title.modulate.a = 0.0
	ui.subtitle.modulate.a = 0.0
	ui.fade.color = Color(anchor.shard_color.lerp(Color.WHITE, 0.6), 0.0)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(anchor.light, "light_energy", 14.0, 0.6)
	tw.tween_property(ui.fade, "color:a", 1.0, 0.9).set_delay(0.2)
	await tw.finished
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	SceneLoader.change_scene(Expedition.WORLD_SCENE)


## Kommt man aus einem Gebiet zurück, steht man vor dem Anker, durch den man gereist ist.
func _place_player_on_return() -> void:
	if not Engine.has_meta(RETURN_META):
		return
	var id: String = Engine.get_meta(RETURN_META)
	Engine.remove_meta(RETURN_META)
	for a in $Anchors.get_children():
		if a.shard_id == id:
			_stand_before(a, 5.0)
			return


## Stellt die Figur vor einen Anker, Blick zum Anker.
func _stand_before(anchor: Node3D, dist: float) -> void:
	var p: Vector3 = anchor.to_global(Vector3(0, 0.6, dist))
	player.global_position = p
	player.velocity = Vector3.ZERO
	var look := anchor.global_position - p
	var yaw := atan2(-look.x, -look.z)
	player.get_node("Pivot").rotation.y = yaw
	player.get_node("Body").rotation.y = yaw + PI


# ---------------------------------------------------------------- Testbilder

## --aethershot=<Präfix>: Startblick, je ein Bild vor den Gebiets-Ankern, Ausrüstung, dann Ende.
func _take_test_shots() -> void:
	if Engine.has_meta(&"aethershot_back"):   # zweiter Besuch: Rückkehr aus dem Gebiet prüfen
		await get_tree().create_timer(3.0).timeout
		print("Aethershot: zurück in Aetherhold bei ", player.global_position, " | Prompt: ", ui.prompt.text)
		await _snap("rueckkehr")
		get_tree().quit()
		return
	await get_tree().create_timer(7.0).timeout
	await _snap("start")
	for id in SHARD_LEVELS:
		for a in $Anchors.get_children():
			if a.shard_id == id:
				_stand_before(a, 7.0)
		await get_tree().create_timer(1.5).timeout
		await _snap("anker_" + id)
	# Überblick vom Hauptplatz zum Pfeiler
	player.global_position = Vector3(0, 0.6, 24)
	player.get_node("Pivot").rotation.y = 0.0
	await get_tree().create_timer(1.5).timeout
	await _snap("platz")
	_open_gear()
	await get_tree().create_timer(1.0).timeout
	await _snap("ausruestung")
	_gear.close()
	await get_tree().create_timer(0.5).timeout
	if "--hubonly" in OS.get_cmdline_user_args():   # nur Hub-Bilder, keine Reise
		get_tree().quit()
		return
	# Echte Reise: an den Frost-Anker treten (oder --anchor=<id>), E, Ladebildschirm -> Gebiet -> Kampf -> zurück
	var via := "frost"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--anchor="):
			via = arg.trim_prefix("--anchor=")
	for a in $Anchors.get_children():
		if a.shard_id == via:
			_stand_before(a, 2.5)
	await get_tree().create_timer(1.0).timeout
	print("Aethershot: am Anker | Prompt: ", ui.prompt.text)
	var helper := Node.new()
	helper.set_script(load("res://tools/flow_test.gd"))
	helper.set("shot", _shot)
	get_tree().root.add_child(helper)
	if focus:
		focus.interact(self)   # wie Taste E
		await get_tree().create_timer(0.5).timeout
		print("Aethershot: Figur bei Reise: ", player.global_position)
		await _snap("reise")


## --hubviews=<Präfix>: Übersichtsbilder aus festen Blickwinkeln (Position, Blickrichtung, Neigung, Abstand).
func _take_views(prefix: String) -> void:
	var views := [
		["ankunft", Vector3(0, 0, 50), 0.0, -0.15, 7.0],
		["platz_hoch", Vector3(0, 0, 34), 0.0, -0.45, 18.0],
		["pfeiler", Vector3(0, 0, 16), 0.0, 0.25, 6.0],
		["anker_links", Vector3(-10, 0, 12), 0.9, -0.2, 7.0],
		["anker_rechts", Vector3(10, 0, 12), -0.9, -0.2, 7.0],
		["hinten", Vector3(0, 0, -20), PI, -0.25, 10.0],
		["vogel", Vector3(0, 0, 40), 0.0, -0.8, 18.0],
	]
	await get_tree().create_timer(6.0).timeout
	_shot = prefix
	ui.title.modulate.a = 0.0
	ui.subtitle.modulate.a = 0.0
	$UI/Help.visible = false
	var arm := player.get_node("Pivot/SpringArm3D") as SpringArm3D
	for v in views:
		player.set_physics_process(false)
		player.global_position = v[1]
		player.get_node("Pivot").rotation.y = v[2]
		arm.rotation.x = v[3]
		arm.spring_length = v[4]
		await get_tree().create_timer(1.2).timeout
		await _snap(v[0])
	get_tree().quit()


func _snap(tag: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s.png" % [_shot, tag])
