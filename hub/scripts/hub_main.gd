extends Node3D
## Steuert den Hub: Spielfigur, Kamera wechseln, Shard-Tore in die Gebiete, Screenshot.
## K: Spielfigur / Kamerafahrt · Tab: Übersicht · E (am Shard-Tor): zum Kampf · I: Ausrüstung · B: Rucksack · Esc: Maus frei · F12: Screenshot

## Jedes Shard-Tor führt in ein Gebiet (Expedition.LEVELS): Tor 0 (links, vom Startpunkt aus gesehen)
## in den Wald der Lebenshexe, Tor 1 (rechts) in den Urwald der vier Lichtungen.
## Farbe je Tor: Portalfläche, Licht, Funken und Namensschild.
const PORTAL_TINTS: Array[Color] = [Color(0.55, 0.7, 1.0), Color(0.25, 1.0, 0.62)]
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
var _gear: CanvasLayer      ## offenes Fenster: Ausrüstung (I) oder Übersicht (Tab)
var _sealed_until := 0.0    ## so lange zeigt die Einblendung „Tor versiegelt“ (Sekunden seit Start)
var _shot := ""             ## Testmodus: --hubshot=<Pfad-Präfix> fotografiert beide Tore und beendet


func _ready() -> void:
	_build_prompt()
	_setup_portals()
	_place_player_on_return()
	# Man landet direkt in der Spielfigur
	player_cam.make_current()
	_update_hint()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--hubshot="):
			_shot = arg.trim_prefix("--hubshot=")
			_take_test_shots()


func _unhandled_input(event: InputEvent) -> void:
	if _leaving or (_gear != null and not _gear is Backpack):
		return
	if event is InputEventKey and event.pressed and not event.echo:
		# Rucksack offen: eine dieser Tasten schließt ihn zuerst (nur ein Fenster auf einmal)
		if _gear is Backpack:
			if event.keycode not in [KEY_I, KEY_TAB, KEY_K, KEY_E]:
				return
			(_gear as Backpack).close()
		match event.keycode:
			KEY_B:
				if player_cam.current:
					_open_gear(Backpack.new())
			KEY_I:
				if player_cam.current:
					_open_gear()
			KEY_TAB:
				if player_cam.current:
					_open_gear(StatsScreen.new())
			KEY_K:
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
			KEY_F12:
				var img := get_viewport().get_texture().get_image()
				var path := "user://hub_%d.png" % Time.get_unix_time_from_system()
				img.save_png(path)
				print("Screenshot gespeichert: ", ProjectSettings.globalize_path(path))
			KEY_H:
				hint.visible = not hint.visible


func _update_hint() -> void:
	if concept_cam.current:
		hint.text = "Kamerafahrt wie im Konzeptbild\nK: Spielfigur steuern · H: Hinweis aus · F12: Screenshot"
	else:
		hint.text = "WASD laufen · Shift rennen · Leertaste springen · Maus umsehen · Mausrad Zoom\nShard-Tore an der Plaza (E): links %s · rechts %s\nI: Ausrüstung · B: Rucksack · Tab: Übersicht · K: Kamerafahrt · Esc: Menü · Klick: Maus fangen · H: Hinweis aus" \
			% [_level_name(0), _level_name(1)]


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


# ---------------------------------------------------------------- Shard-Tore -> Gebiete

## Gebiet hinter Tor idx (gibt es mehr Tore als Gebiete, führt der Rest ins letzte Gebiet).
func _level_of(idx: int) -> int:
	return clampi(idx, 0, Expedition.LEVELS.size() - 1)


func _level_name(idx: int) -> String:
	return str(Expedition.LEVELS[_level_of(idx)]["name"])


func _tint(idx: int) -> Color:
	return PORTAL_TINTS[clampi(idx, 0, PORTAL_TINTS.size() - 1)]


## Jeder Portalring unter „ShardTore“ bekommt eine Zone. Wer drinsteht, kann mit E teleportieren.
## Dazu ein Namensschild über dem Ring und eine eigene Farbe, damit man die Tore unterscheidet.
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
			_dress_portal(child, idx)


## Färbt Portalfläche und Licht des Tors und hängt das Namensschild darüber.
func _dress_portal(portal: Node3D, idx: int) -> void:
	var tint := _tint(idx)
	var surface := portal.get_node("Portalflaeche") as MeshInstance3D
	if surface != null and surface.material_override is ShaderMaterial:
		# eigenes Material je Tor (in der Szene teilen sich beide Ringe eines)
		var mat := (surface.material_override as ShaderMaterial).duplicate() as ShaderMaterial
		mat.set_shader_parameter("color", tint)
		surface.material_override = mat
	for l in portal.get_children():
		if l is OmniLight3D:
			(l as OmniLight3D).light_color = tint
	# Schild: klein „Shard-Tor“, darunter groß der Name des Gebiets
	var sign_root := Node3D.new()
	sign_root.name = "Torschild"
	sign_root.position = Vector3(0, 10.4, 0)
	portal.add_child(sign_root)
	var title := _sign_label(_level_name(idx), 72, tint.lerp(Color(1.0, 0.97, 0.88), 0.8))
	sign_root.add_child(title)
	var sub := _sign_label("✦  Shard-Tor  ✦", 40, tint.lerp(Color.WHITE, 0.25))
	sub.offset = Vector2(0, 80)   # in Pixeln über dem Namen (Schild hat feste Bildschirmgröße)
	sign_root.add_child(sub)


func _sign_label(text: String, font_size: int, col: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = font_size
	l.outline_size = 22
	l.outline_modulate = Color(0.05, 0.03, 0.13, 1.0)
	# feste Größe auf dem Bildschirm: von der Plaza-Mitte wie vom Startpunkt aus lesbar
	l.fixed_size = true
	l.pixel_size = 0.0007
	l.no_depth_test = true        # Banner und Kristalle verdecken das Schild nicht
	l.render_priority = 2
	l.outline_render_priority = 1
	l.modulate = col
	l.shaded = false
	l.double_sided = true
	return l


func _on_zone_entered(body: Node3D, idx: int) -> void:
	if body == player:
		_near_portal = idx
		_update_prompt()


func _on_zone_exited(body: Node3D, idx: int) -> void:
	if body == player and _near_portal == idx:
		_near_portal = -1
		_update_prompt()


func _enter_portal(idx: int) -> void:
	var lvl := _level_of(idx)
	# Gebiet noch nicht gebaut: freundlicher Hinweis statt Absturz
	if not ResourceLoader.exists(str(Expedition.LEVELS[lvl]["world"])):
		_sealed_until = Time.get_ticks_msec() / 1000.0 + 2.5
		_update_prompt()
		get_tree().create_timer(2.6).timeout.connect(_update_prompt)
		return
	_leaving = true
	Engine.set_meta(RETURN_META, idx)
	Expedition.start(lvl)   # neue Runde im Gebiet hinter diesem Tor: 3 Wächter + Boss
	_prompt.text = "Das Shard-Tor erwacht …"
	# Kurzer Lichtblitz am Tor, dann Ladebildschirm -> Kampf
	var portal := _portals[idx]
	var flash := OmniLight3D.new()
	flash.light_color = _tint(idx).lerp(Color.WHITE, 0.15)
	flash.omni_range = 18.0
	flash.light_energy = 0.0
	portal.add_child(flash)
	flash.position = Vector3(0, 4.9, 0)
	var tw := create_tween()
	tw.tween_property(flash, "light_energy", 16.0, 0.35)
	await tw.finished
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	SceneLoader.change_scene(Expedition.WORLD_SCENE)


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
	_prompt.offset_left = -500
	_prompt.offset_right = 500
	_prompt.add_theme_font_size_override("font_size", 26)
	_prompt.add_theme_color_override("font_color", Color(0.85, 0.92, 1.0))
	_prompt.add_theme_color_override("font_outline_color", Color(0.1, 0.08, 0.2, 0.9))
	_prompt.add_theme_constant_override("outline_size", 8)
	_prompt.visible = false
	$HUD.add_child(_prompt)


func _update_prompt() -> void:
	_prompt.visible = _near_portal >= 0 and player_cam.current
	if _leaving or _near_portal < 0:
		return
	if Time.get_ticks_msec() / 1000.0 < _sealed_until:
		_prompt.text = "Dieses Tor ist noch versiegelt"
	else:
		_prompt.text = "E  –  Shard-Tor: %s" % _level_name(_near_portal)


# ---------------------------------------------------------------- Testfotos

## Testmodus (--hubshot=<Präfix>): Überblick vom Startpunkt, dann vor jedes Tor stellen
## (Schild und Einblendung sichtbar), je ein Bild speichern, beenden.
func _take_test_shots() -> void:
	await get_tree().create_timer(2.0).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shot + "_start.png")
	# von der Plaza-Mitte aus: beide Schilder müssen lesbar sein
	for idx in _portals.size():
		var o := _portals[idx].global_position
		var dir := Vector3(o.x, 0, o.z).normalized()
		player.global_position = Vector3(0, 4.0, 0) - dir * 2.0
		player.get_node("Pivot").rotation.y = atan2(-dir.x, -dir.z)
		await get_tree().create_timer(1.2).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_mitte%d.png" % [_shot, idx])
	for idx in _portals.size():
		var origin := _portals[idx].global_position
		var to_center := Vector3(-origin.x, 0, -origin.z).normalized()
		player.global_position = origin + to_center * 4.0 + Vector3.UP * 3.0
		player.get_node("Pivot").rotation.y = atan2(to_center.x, to_center.z)   # Blick zum Tor
		await get_tree().create_timer(1.5).timeout
		await RenderingServer.frame_post_draw
		var lvl := _level_of(idx)
		print("Hubshot: Tor %d -> Gebiet %d „%s“ -> %s (vorhanden: %s) | Einblendung: %s" % [idx, lvl,
			_level_name(idx), Expedition.LEVELS[lvl]["world"],
			ResourceLoader.exists(str(Expedition.LEVELS[lvl]["world"])), _prompt.text])
		get_viewport().get_texture().get_image().save_png("%s_tor%d.png" % [_shot, idx])
	# Übersicht (Tab): einmal im Hub ohne Expedition, einmal je Gebiet wie unterwegs
	for lvl in range(-1, Expedition.LEVELS.size()):
		if lvl >= 0:
			Expedition.start(lvl)
		_open_gear(StatsScreen.new())
		await get_tree().create_timer(1.0).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_uebersicht%s.png" % [_shot, "_hub" if lvl < 0 else "_gebiet%d" % lvl])
		_gear.close()
		await get_tree().process_frame
	Expedition.reset()
	get_tree().quit()
