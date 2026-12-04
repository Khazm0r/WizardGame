extends Node3D
## Kampfwelt: Waldlichtung (NatureArena) zum Herumlaufen.
## Am Weg stehen 3 Wächter, in der Arena wartet der Boss.
## E (nah am Gegner): Kampf · I: Ausrüstung · H: zurück zum Hub · Esc: Maus frei

const TALK_RANGE := 3.2
const WORLD_LIMIT := 56.0   ## weiter weg geht es nicht (dort wird der Wald zu dicht)

@onready var arena: NatureArena = $NatureArena
@onready var player: CharacterBody3D = $Spielfigur
@onready var player_cam: Camera3D = $Spielfigur/Pivot/SpringArm3D/Camera3D

var _foes := {}            ## Gegner-Index -> Figur
var _near := -1
var _leaving := false
var _prompt: Label
var _progress: Label
var _shot := ""            ## nur für automatische Tests
var _gear: GearScreen       ## offenes Ausrüstungsfenster (Taste I)


func _ready() -> void:
	if not Expedition.active:
		Expedition.start()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--worldshot="):
			_shot = arg.trim_prefix("--worldshot=")

	_add_collision()
	_build_hud()
	_spawn_foes()
	_place_player()
	player_cam.make_current()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_update_progress()
	if _shot != "":
		_take_test_shots()


func _unhandled_input(event: InputEvent) -> void:
	if _leaving or _gear != null:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_I:
				_open_gear()
			KEY_E:
				if _near >= 0:
					_start_fight(_near)
			KEY_H:
				_leaving = true
				Expedition.reset()
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
				SceneLoader.change_scene(Expedition.HUB_SCENE)
			KEY_ESCAPE:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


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
	var terrain := arena.get_node("Terrain") as MeshInstance3D
	terrain.create_trimesh_collision()
	var trees := StaticBody3D.new()
	trees.name = "Baumstaemme"
	add_child(trees)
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
		foe.start_animation = "Idle_Loop"
		add_child(foe)
		var pos := _foe_spot(i)
		foe.global_position = pos
		# Blick den Weg hinunter, dem Spieler entgegen
		var toward: Vector2 = arena._path_point(info["along"] + 6.0)
		foe.look_at(Vector3(toward.x, pos.y, toward.y), Vector3.UP, true)
		foe.scale = Vector3.ONE * float(info["size"])
		_foes[i] = foe

		var tag := Label3D.new()
		tag.text = ("Boss: " if Expedition.is_boss(i) else "") + str(info["name"])
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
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

func _open_gear() -> void:
	_gear = GearScreen.new()
	add_child(_gear)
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
	_prompt.text = "Der Kampf beginnt …"
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	SceneLoader.change_scene(Expedition.BATTLE_SCENE)


# ---------------------------------------------------------------- Anzeige

func _build_hud() -> void:
	var hud := CanvasLayer.new()
	add_child(hud)
	var hint := _label(18, Color(0.9, 0.92, 0.95))
	hint.text = "WASD laufen · Shift rennen · Maus umsehen · E kämpfen · I Ausrüstung · H zurück zum Hub"
	hint.position = Vector2(20, 16)
	hud.add_child(hint)

	_progress = _label(24, Color(1.0, 0.9, 0.7))
	_progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_progress.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_progress.offset_left = -520
	_progress.offset_right = -20
	_progress.offset_top = 14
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
		_progress.text = "Wächter besiegt: %d / 3\nDanach wartet der Boss in der Arena" % beaten
	else:
		_progress.text = "Alle Wächter besiegt!\nAuf zum Boss in der Arena"


func _update_prompt() -> void:
	_prompt.visible = _near >= 0
	if _near < 0:
		return
	var foe_name: String = Expedition.ENEMIES[_near]["name"]
	if Expedition.is_boss(_near) and Expedition.guards_left() > 0:
		_prompt.text = "%s lacht nur. Besiege erst die Wächter (%d übrig)" % [foe_name, Expedition.guards_left()]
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
