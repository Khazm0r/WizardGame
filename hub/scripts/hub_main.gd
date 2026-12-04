extends Node3D
## Steuert den Hub: Spielfigur, Kamera wechseln, Shard-Tore zum Kampf, Screenshot.
## Tab: Spielfigur / Kamerafahrt · E (am Shard-Tor): zum Kampf · I: Ausrüstung · Esc: Maus frei · F12: Screenshot

## Szene, in die die Shard-Tore teleportieren (Kampfwelt mit 3 Wächtern und Boss)
const BATTLE_SCENE := "res://scenes/expedition.tscn"
## Merkt sich, durch welches Tor man gegangen ist (für die Rückkehr aus dem Kampf)
const RETURN_META := &"hub_return_portal"

@onready var concept_cam: Camera3D = $KonzeptKamera
@onready var player: CharacterBody3D = $Spielfigur
@onready var player_cam: Camera3D = $Spielfigur/Pivot/SpringArm3D/Camera3D
@onready var hint: Label = $HUD/Hinweis

var _portals: Array[Node3D] = []
var _near_portal := -1
var _prompt: Label
var _leaving := false
var _gear: GearScreen       ## offenes Ausrüstungsfenster (Taste I)


func _ready() -> void:
	_build_prompt()
	_setup_portals()
	_place_player_on_return()
	# Man landet direkt in der Spielfigur
	player_cam.make_current()
	_update_hint()


func _unhandled_input(event: InputEvent) -> void:
	if _leaving or _gear != null:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_I:
				if player_cam.current:
					_open_gear()
			KEY_TAB:
				if concept_cam.current:
					player_cam.make_current()
					Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
				else:
					concept_cam.make_current()
					Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
				_update_hint()
				_update_prompt()
			KEY_E:
				if _near_portal >= 0 and player_cam.current:
					_enter_portal(_near_portal)
			KEY_ESCAPE:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			KEY_F12:
				var img := get_viewport().get_texture().get_image()
				var path := "user://hub_%d.png" % Time.get_unix_time_from_system()
				img.save_png(path)
				print("Screenshot gespeichert: ", ProjectSettings.globalize_path(path))
			KEY_H:
				hint.visible = not hint.visible


func _update_hint() -> void:
	if concept_cam.current:
		hint.text = "Kamerafahrt wie im Konzeptbild\nTab: Spielfigur steuern · H: Hinweis aus · F12: Screenshot"
	else:
		hint.text = "WASD laufen · Shift rennen · Leertaste springen · Maus umsehen · Mausrad Zoom\nZu den Shard-Toren links und rechts der Plaza: E = in den Kampf\nI: Ausrüstung · Tab: Kamerafahrt · Esc: Maus frei · Klick: Maus fangen · H: Hinweis aus"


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


# ---------------------------------------------------------------- Shard-Tore -> Kampf

## Jeder Portalring unter „ShardTore“ bekommt eine Zone. Wer drinsteht, kann mit E teleportieren.
func _setup_portals() -> void:
	var gates := get_node_or_null("ShardTore")
	if gates == null:
		return
	for child in gates.get_children():
		if child is Node3D and child.has_node("Portalflaeche"):
			var idx := _portals.size()
			_portals.append(child)
			var zone := Area3D.new()
			zone.name = "TeleportZone"
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(9.0, 8.0, 9.0)   # lokal: Breite, Höhe, Tiefe (vor und hinter dem Ring)
			shape.shape = box
			shape.position = Vector3(0, 3.0, 0)
			zone.add_child(shape)
			child.add_child(zone)
			zone.body_entered.connect(_on_zone_entered.bind(idx))
			zone.body_exited.connect(_on_zone_exited.bind(idx))


func _on_zone_entered(body: Node3D, idx: int) -> void:
	if body == player:
		_near_portal = idx
		_update_prompt()


func _on_zone_exited(body: Node3D, idx: int) -> void:
	if body == player and _near_portal == idx:
		_near_portal = -1
		_update_prompt()


func _enter_portal(idx: int) -> void:
	_leaving = true
	Engine.set_meta(RETURN_META, idx)
	Expedition.start()   # neue Runde in der Kampfwelt: 3 Wächter + Boss
	_prompt.text = "Das Shard-Tor erwacht …"
	# Kurzer Lichtblitz am Tor, dann Ladebildschirm -> Kampf
	var portal := _portals[idx]
	var flash := OmniLight3D.new()
	flash.light_color = Color(0.6, 0.75, 1.0)
	flash.omni_range = 18.0
	flash.light_energy = 0.0
	portal.add_child(flash)
	flash.position = Vector3(0, 4.9, 0)
	var tw := create_tween()
	tw.tween_property(flash, "light_energy", 16.0, 0.35)
	await tw.finished
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	SceneLoader.change_scene(BATTLE_SCENE)


## Kommt man aus dem Kampf zurück, steht man vor dem Tor, durch das man gegangen ist.
func _place_player_on_return() -> void:
	if not Engine.has_meta(RETURN_META):
		return
	var idx: int = Engine.get_meta(RETURN_META)
	Engine.remove_meta(RETURN_META)
	if idx < 0 or idx >= _portals.size():
		return
	var portal := _portals[idx]
	var origin := portal.global_position
	var to_center := Vector3(-origin.x, 0, -origin.z).normalized()
	player.global_position = origin + to_center * 6.5 + Vector3.UP * 3.0
	# Blick zur Plaza
	player.get_node("Pivot").rotation.y = atan2(-to_center.x, -to_center.z)
	player.get_node("Body").rotation.y = atan2(to_center.x, to_center.z)


func _build_prompt() -> void:
	_prompt = Label.new()
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt.offset_top = -140
	_prompt.offset_bottom = -90
	_prompt.offset_left = -400
	_prompt.offset_right = 400
	_prompt.add_theme_font_size_override("font_size", 26)
	_prompt.add_theme_color_override("font_color", Color(0.85, 0.92, 1.0))
	_prompt.add_theme_color_override("font_outline_color", Color(0.1, 0.08, 0.2, 0.9))
	_prompt.add_theme_constant_override("outline_size", 8)
	_prompt.visible = false
	$HUD.add_child(_prompt)


func _update_prompt() -> void:
	_prompt.visible = _near_portal >= 0 and player_cam.current
	_prompt.text = "E  –  Durch das Shard-Tor in die Kampfwelt"
