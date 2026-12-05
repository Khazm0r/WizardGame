extends Node3D
## Kampfwelt zum Herumlaufen – dieselbe Logik für beide Gebiete:
##  * Gebiet 0: Waldlichtung (NatureArena) – 3 Wächter am Weg, der Boss in der Arena
##  * Gebiet 1: Urwald der vier Lichtungen (JungleArena) – je ein Wächter pro Lichtung,
##    der Boss auf der großen Wiese in der Mitte
## E (nah am Gegner): Kampf · I: Ausrüstung · H: zurück zum Hub · Esc: Maus frei

const TALK_RANGE := 3.2
const WORLD_LIMIT := 56.0   ## weiter weg geht es nicht (dort wird der Wald zu dicht)

## Gebiet, das diese Szene zeigt (nur wichtig, wenn die Szene direkt gestartet wird).
@export var level := 0

var arena: Node3D             ## NatureArena (Gebiet 0) oder JungleArena (Gebiet 1)
var _jungle: Node3D           ## eigene Welt mit Schnittstelle (JungleArena, VikingArena) – sonst null
@onready var player: CharacterBody3D = $Spielfigur
@onready var player_cam: Camera3D = $Spielfigur/Pivot/SpringArm3D/Camera3D

var _foes := {}            ## Gegner-Index -> Figur
var _near := -1
var _leaving := false
var _prompt: Label
var _progress: Label
var _shot := ""            ## nur für automatische Tests
var _gear: CanvasLayer      ## offenes Fenster: Ausrüstung (I) oder Übersicht (Tab)
var _hud: CanvasLayer
var _choosing := false      ## Klassenwahl zu Beginn der Expedition ist offen


func _ready() -> void:
	arena = get_node_or_null("NatureArena")
	if arena == null:
		_jungle = get_node_or_null("JungleArena")
		if _jungle == null:
			_jungle = get_node_or_null("VikingArena")
		if _jungle == null:
			_jungle = $ShenlanArena
		arena = _jungle
	if not Expedition.active:
		Expedition.start(level)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--worldshot="):
			_shot = arg.trim_prefix("--worldshot=")

	_add_collision()
	_build_hud()
	_spawn_foes()
	_place_player()
	player_cam.make_current()
	# Karte oben rechts, unter der Fortschrittsanzeige
	var minimap := Minimap.new()
	_hud.add_child(minimap)
	minimap.setup(self, player, _foes, arena)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_update_progress()
	# Kampfarena schon im Hintergrund laden -> Kampfbeginn ohne Ladebildschirm
	SceneLoader.preload_scene(Expedition.BATTLE_SCENE)
	if _shot != "":
		if not Expedition.has_loadout():
			Expedition.spec = &"pyromancer"
			Expedition.loadout = SpellLibrary.SPECS[&"pyromancer"]["default"].duplicate()
		if _jungle != null and _jungle.has_method("test_views"):
			_take_custom_shots()
		elif _jungle != null:
			_take_jungle_shots()
		else:
			_take_test_shots()
	elif not Expedition.has_loadout():
		_choose_class()   # Beginn der Expedition: Klasse und Zauber für die ganze Reise


# ---------------------------------------------------------------- Klasse wählen

## Gleich nach dem Portal: Klasse -> Spezialisierung -> Zauber. Gilt bis zum Boss.
func _choose_class() -> void:
	_choosing = true
	_hud.visible = false
	player.set_physics_process(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var classes := ClassScreen.new()
	add_child(classes)
	classes.setup()
	var spec: StringName = await classes.chosen
	var info: Dictionary = SpellLibrary.SPECS[spec]
	var loadout := LoadoutScreen.new()
	add_child(loadout)
	loadout.setup(info["name"], info["pool"], info["default"], "Bestätigen", info.get("later", []))
	var ids: Array = await loadout.confirmed
	Expedition.spec = spec
	Expedition.loadout = ids
	_choosing = false
	_hud.visible = true
	player.set_physics_process(true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if _leaving or _choosing or (_gear != null and not _gear is Backpack):
		return
	if event is InputEventKey and event.pressed and not event.echo:
		# Rucksack offen: eine dieser Tasten schließt ihn zuerst (nur ein Fenster auf einmal)
		if _gear is Backpack:
			if event.keycode not in [KEY_I, KEY_TAB, KEY_E, KEY_H]:
				return
			(_gear as Backpack).close()
		match event.keycode:
			KEY_B:
				_open_gear(Backpack.new())
			KEY_I:
				_open_gear()
			KEY_TAB:
				_open_gear(StatsScreen.new())
			KEY_E:
				if _near >= 0:
					_start_fight(_near)
			KEY_H:
				_leaving = true
				Expedition.reset()
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
				SceneLoader.change_scene(Expedition.HUB_SCENE)


func _physics_process(_delta: float) -> void:
	# unsichtbarer Rand: nicht aus der Welt laufen
	var flat := Vector2(player.global_position.x, player.global_position.z)
	if flat.length() > WORLD_LIMIT:
		flat = flat.limit_length(WORLD_LIMIT)
		player.global_position.x = flat.x
		player.global_position.z = flat.y
	# welcher Gegner ist nah genug zum Ansprechen?
	var near := -1
	var best := TALK_RANGE
	for i: int in _foes:
		var d := (_foes[i] as Node3D).global_position.distance_to(player.global_position)
		if d < best + (1.5 if Expedition.is_boss(i) else 0.0):
			best = d
			near = i
	if near != _near:
		_near = near
		_update_prompt()


# ---------------------------------------------------------------- Aufbau

## Boden und Baumstämme bekommen Kollision, damit man darauf laufen kann.
func _add_collision() -> void:
	if _jungle != null:
		_jungle.add_terrain_collision()
	else:
		var terrain := arena.get_node("Terrain") as MeshInstance3D
		terrain.create_trimesh_collision()
	var trees := StaticBody3D.new()
	trees.name = "Baumstaemme"
	add_child(trees)
	if _jungle != null:
		# Urwald: Stämme, Felsen, Steine – runde Hindernisse mit eigenem Radius
		for o: Vector3 in _jungle.obstacles:
			if Vector2(o.x, o.y).length() > WORLD_LIMIT + 4.0:
				continue
			var shape := CollisionShape3D.new()
			var cyl := CylinderShape3D.new()
			cyl.radius = o.z
			cyl.height = 6.0
			shape.shape = cyl
			shape.position = Vector3(o.x, arena.height_at(o.x, o.y) + 2.5, o.y)
			trees.add_child(shape)
		return
	for t: Vector2 in arena._trunks:
		if t.length() > WORLD_LIMIT + 4.0:
			continue
		var shape := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.45
		cyl.height = 6.0
		shape.shape = cyl
		shape.position = Vector3(t.x, arena.height_at(t.x, t.y) + 2.5, t.y)
		trees.add_child(shape)


func _foe_spot(i: int) -> Vector3:
	if _jungle != null:
		return _jungle.foe_spot(i)
	var info: Dictionary = Expedition.ENEMIES[i]
	if Expedition.is_boss(i):
		return Vector3(0, 0, 0)
	var p: Vector2 = arena._path_point(info["along"])
	return Vector3(p.x, arena.height_at(p.x, p.y), p.y)


func _spawn_foes() -> void:
	for i in Expedition.ENEMIES.size():
		if Expedition.defeated[i]:
			continue
		var info: Dictionary = Expedition.ENEMIES[i]
		var look: Dictionary = info["look"]
		var foe := ModularCharacter.new()
		foe.name = "Gegner%d" % i
		foe.body = look["body"]
		foe.outfit = look["outfit"]
		foe.hair = look["hair"]
		foe.model_path = look.get("model", "")
		foe.skin = look.get("skin", 0)
		foe.tint = look.get("tint", Color(1, 1, 1, 0))
		foe.start_animation = "Idle_Loop"
		add_child(foe)
		var pos := _foe_spot(i)
		foe.global_position = pos
		# Blick den Weg hinunter, dem Spieler entgegen
		if _jungle != null:
			var target: Vector3 = _jungle.foe_look_at(i)
			foe.look_at(Vector3(target.x, pos.y, target.z), Vector3.UP, true)
		else:
			var toward: Vector2 = arena._path_point(info["along"] + 6.0)
			foe.look_at(Vector3(toward.x, pos.y, toward.y), Vector3.UP, true)
		foe.scale = Vector3.ONE * float(info["size"])
		_foes[i] = foe

		var tag := Label3D.new()
		tag.text = ("Boss: " if Expedition.is_boss(i) else "") + str(info["name"])
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.layers = 2   # nicht auf der Minimap-Fotografie
		tag.no_depth_test = true
		tag.font_size = 56
		tag.outline_size = 14
		tag.pixel_size = 0.008
		tag.modulate = Color(1.0, 0.55, 0.45) if Expedition.is_boss(i) else Color(1.0, 0.9, 0.7)
		tag.position = pos + Vector3.UP * (2.3 * float(info["size"]) + 0.3)
		add_child(tag)
		foe.tree_exited.connect(tag.queue_free)


func _place_player() -> void:
	var pos: Vector3
	var yaw := 0.0
	if Expedition.return_pos != Vector3.INF:
		pos = Expedition.return_pos
		yaw = Expedition.return_yaw
	elif _jungle != null:
		# Start am Eingangsweg im Süden, Blick zur Wiese
		var start: Dictionary = _jungle.player_start()
		pos = start["pos"]
		yaw = start["yaw"]
	else:
		# Start am Waldende des Wegs, Blick Richtung Arena
		var p: Vector2 = arena._path_point(52.0)
		var ahead: Vector2 = arena._path_point(46.0)
		pos = Vector3(p.x, arena.height_at(p.x, p.y), p.y)
		var d := ahead - p
		yaw = atan2(d.x, d.y)
	player.global_position = pos + Vector3.UP * 0.6
	player.spawn = player.global_position
	player.get_node("Body").rotation.y = yaw
	player.get_node("Pivot").rotation.y = yaw + PI


# ---------------------------------------------------------------- Ausrüstung

func _open_gear(screen: CanvasLayer = null) -> void:
	_gear = screen if screen != null else GearScreen.new()
	add_child(_gear)
	if not _gear is Backpack:            # beim Rucksack darf man weiterlaufen
		_prompt.visible = false
		player.set_physics_process(false)   # nicht weiterlaufen, solange das Fenster offen ist
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_gear.closed.connect(func() -> void:
		_gear = null
		player.set_physics_process(true)
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		_update_prompt())


# ---------------------------------------------------------------- Kampf starten

func _start_fight(i: int) -> void:
	if Expedition.is_boss(i) and Expedition.guards_left() > 0:
		return
	_leaving = true
	Expedition.current = i
	# nach dem Kampf ein paar Schritte vor dem Gegner wieder auftauchen
	var foe: Node3D = _foes[i]
	var back := (player.global_position - foe.global_position)
	back.y = 0.0
	back = back.normalized() if back.length() > 0.1 else Vector3.BACK
	Expedition.return_pos = foe.global_position + back * 3.5 + Vector3.UP * 0.6
	Expedition.return_yaw = atan2(-back.x, -back.z)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# Spielfigur anhalten, Anzeige weg, Kamera ruckt auf den Gegner zu – dann der Wirbel
	player.set_physics_process(false)
	_hud.visible = false
	if foe is ModularCharacter:
		(foe as ModularCharacter).play("Spell_Simple_Enter", 0.1)
	var tw := create_tween()
	tw.tween_property(player_cam, "fov", player_cam.fov * 0.62, 0.32) \
		.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	await tw.finished
	var screen := player_cam.unproject_position(foe.global_position + Vector3.UP * 1.2)
	var center := screen / get_viewport().get_visible_rect().size
	SceneLoader.enter_battle(Expedition.BATTLE_SCENE, center.clamp(Vector2(0.15, 0.15), Vector2(0.85, 0.85)))


# ---------------------------------------------------------------- Anzeige

func _build_hud() -> void:
	var hud := CanvasLayer.new()
	_hud = hud
	add_child(hud)
	var hint := _label(18, Color(0.9, 0.92, 0.95))
	hint.text = "WASD laufen · Shift rennen · Maus umsehen · E kämpfen · I Ausrüstung · B Rucksack · Tab Übersicht · H zurück zum Hub · Esc Menü"
	hint.position = Vector2(20, 16)
	hud.add_child(hint)

	_progress = _label(24, Color(1.0, 0.9, 0.7))
	_progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_progress.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_progress.offset_left = -520
	_progress.offset_right = -20
	_progress.offset_top = 14
	_progress.visible = false   # Fortschritt steht jetzt in der Übersicht (Tab)
	hud.add_child(_progress)

	_prompt = _label(28, Color(0.85, 0.92, 1.0))
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt.offset_top = -140
	_prompt.offset_bottom = -90
	_prompt.offset_left = -500
	_prompt.offset_right = 500
	_prompt.visible = false
	hud.add_child(_prompt)


func _label(size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.12, 0.9))
	l.add_theme_constant_override("outline_size", 7)
	return l


func _update_progress() -> void:
	var beaten := Expedition.BOSS - Expedition.guards_left()
	if Expedition.guards_left() > 0:
		_progress.text = "Wächter besiegt: %d / 3\nDanach wartet der Boss auf dich" % beaten
	else:
		_progress.text = "Alle Wächter besiegt!\nAuf zum Boss!"


func _update_prompt() -> void:
	_prompt.visible = _near >= 0
	if _near < 0:
		return
	var foe_name: String = Expedition.ENEMIES[_near]["name"]
	if Expedition.is_boss(_near) and Expedition.guards_left() > 0:
		_prompt.text = "%s ist noch unangreifbar. Besiege erst die Wächter (%d übrig)" % [foe_name, Expedition.guards_left()]
	elif Expedition.is_boss(_near):
		_prompt.text = "E  –  Bosskampf gegen %s" % foe_name
	else:
		_prompt.text = "E  –  Kampf gegen %s" % foe_name


# ---------------------------------------------------------------- Testhilfe

func _take_test_shots() -> void:
	await get_tree().create_timer(1.5).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shot + "_start.png")
	# zum ersten Wächter springen
	var foe: Node3D = _foes.values()[0]
	var dir := (player.global_position - foe.global_position)
	dir.y = 0
	player.global_position = foe.global_position + dir.normalized() * 2.5 + Vector3.UP * 0.5
	player.get_node("Pivot").rotation.y = atan2(dir.x, dir.z)
	await get_tree().create_timer(1.0).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shot + "_foe.png")
	# Arena mit Boss
	player.global_position = Vector3(-9, 1.0, 0)
	player.get_node("Pivot").rotation.y = -PI * 0.5
	await get_tree().create_timer(1.0).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shot + "_boss.png")
	get_tree().quit()


## Urwald: Bilder vom Start, von jeder Lichtung, Brücke, Ruinentor und von oben.
## Zum Schluss läuft die Figur über die Brücke (prüft, dass sie begehbar ist).
func _take_jungle_shots() -> void:
	await get_tree().create_timer(1.5).timeout
	await _shot_now("_start")
	# die Wächter der drei Lichtungen (der erste heißt wie im Wald "_foe")
	var names := ["_foe", "_mush", "_tree"]
	for i in 3:
		if not _foes.has(i):
			continue
		var foe: Node3D = _foes[i]
		var look: Vector3 = _jungle.foe_look_at(i)
		var dir := look - foe.global_position
		dir.y = 0
		var back := 4.5 if i == 0 else 7.0
		player.global_position = foe.global_position + dir.normalized() * back + Vector3.UP * 0.5
		player.get_node("Pivot").rotation.y = atan2(dir.x, dir.z)
		await get_tree().create_timer(1.0).timeout
		await _shot_now(names[i])
	# Wiese mit Boss
	player.global_position = Vector3(1.5, 1.0, 11.0)
	player.get_node("Pivot").rotation.y = 0.12
	await get_tree().create_timer(1.0).timeout
	await _shot_now("_boss")
	# freie Kamera: Brücke, Ruinentor, Wegstein, Bach, Überblick
	var free := Camera3D.new()
	free.fov = 60.0
	free.far = 400.0
	add_child(free)
	free.make_current()
	var views := {
		"_bridge": [Vector3(-9.5, 2.6, 9.0), Vector3(-17.0, 0.6, 1.5)],
		"_ruin": [Vector3(1.5, 3.2, -19.0), Vector3(0.0, 4.2, -36.0)],
		"_waystone": [Vector3(1.0, 2.0, 31.5), Vector3(5.8, 1.2, 25.5)],
		"_fall": [Vector3(-10.0, 2.4, 24.0), Vector3(-17.5, -0.6, 18.0)],
		"_cave": [Vector3(20.0, 2.6, -1.0), Vector3(31.0, 1.6, -5.5)],
		"_root": [Vector3(-18.5, 2.2, -12.5), Vector3(-26.5, 2.4, -21.0)],
		"_over": [Vector3(0.0, 46.0, 62.0), Vector3(0.0, 0.0, -4.0)],
		"_top": [Vector3(0.0, 95.0, 0.5), Vector3(0.0, 0.0, 0.0)],
	}
	for key: String in views:
		free.look_at_from_position(views[key][0], views[key][1])
		await get_tree().create_timer(0.4).timeout
		await _shot_now(key)
	free.queue_free()
	player_cam.make_current()
	# Brücke begehen: von der Wiesenseite nach Westen laufen
	player.global_position = Vector3(-11.5, 1.0, 2.0)
	player.get_node("Pivot").rotation.y = PI * 0.5
	await get_tree().create_timer(0.6).timeout
	var key_w := InputEventKey.new()
	key_w.keycode = KEY_W
	key_w.physical_keycode = KEY_W
	key_w.pressed = true
	Input.parse_input_event(key_w)
	var top := -10.0
	for i in 150:
		await get_tree().physics_frame
		top = maxf(top, player.global_position.y)
		if i == 55:
			await _shot_now("_walk")
	var up := key_w.duplicate() as InputEventKey
	up.pressed = false
	Input.parse_input_event(up)
	print("Brückentest: x=%.2f (Ziel < -21), höchster Punkt y=%.2f" % [player.global_position.x, top])
	get_tree().quit()


## Eigene Welt mit test_views() (z. B. Hrimfjord): Start, die Wächter, Boss, feste Blicke,
## zum Schluss ein Stück Weg zu Fuß (prüft Kollision und Gelände).
func _take_custom_shots() -> void:
	await get_tree().create_timer(2.5).timeout   # Rauschbilder der Shader sind dann fertig
	await _shot_now("_start")
	for i in 4:
		if not _foes.has(i):
			continue
		var foe: Node3D = _foes[i]
		var look: Vector3 = _jungle.foe_look_at(i)
		var dir := look - foe.global_position
		dir.y = 0
		player.global_position = foe.global_position + dir.normalized() * (6.0 if i == 3 else 4.5) + Vector3.UP * 0.5
		player.get_node("Pivot").rotation.y = atan2(dir.x, dir.z)
		await get_tree().create_timer(1.0).timeout
		await _shot_now("_foe%d" % i)
	var free := Camera3D.new()
	free.fov = 60.0
	free.far = 500.0
	add_child(free)
	free.make_current()
	var views: Dictionary = _jungle.test_views()
	for key: String in views:
		free.look_at_from_position(views[key][0], views[key][1])
		await get_tree().create_timer(0.5).timeout
		await _shot_now(key)
	free.queue_free()
	player_cam.make_current()
	# vom Start Richtung Tor laufen
	var start: Dictionary = _jungle.player_start()
	player.global_position = start["pos"] + Vector3.UP * 0.6
	player.get_node("Pivot").rotation.y = start["yaw"] + PI
	await get_tree().create_timer(0.5).timeout
	var key_w := InputEventKey.new()
	key_w.keycode = KEY_W
	key_w.physical_keycode = KEY_W
	key_w.pressed = true
	Input.parse_input_event(key_w)
	for i in 240:
		await get_tree().physics_frame
		if i == 120:
			await _shot_now("_walk")
	var up := key_w.duplicate() as InputEventKey
	up.pressed = false
	Input.parse_input_event(up)
	print("Lauftest: von ", start["pos"], " nach ", player.global_position)
	# weitere Laufstrecken der Welt (z. B. über Brücken, durch Tore): [Name, von, Blickrichtung, Bilder]
	if _jungle.has_method("walk_tests"):
		for w: Array in _jungle.walk_tests():
			await get_tree().physics_frame
			player.global_position = w[1] + Vector3.UP * 0.6
			player.velocity = Vector3.ZERO
			player.get_node("Pivot").rotation.y = w[2] + PI
			await get_tree().create_timer(0.4).timeout
			Input.parse_input_event(key_w)
			var top := -100.0
			for i in 200:
				await get_tree().physics_frame
				top = maxf(top, player.global_position.y)
				if i == 70:
					await _shot_now("_walk_" + str(w[0]))
			Input.parse_input_event(up)
			print("Lauftest %s: von %s nach %s, höchster Punkt y=%.2f" % [w[0], w[1], player.global_position, top])
	get_tree().quit()


func _shot_now(suffix: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shot + suffix + ".png")
