class_name Minimap
extends Control
## Runde Karte oben rechts in der Kampfwelt.
## Die Welt wird beim Start einmal von oben fotografiert; die Karte folgt dann live
## der Spielfigur (Norden oben). Pfeil = du, rote Punkte = Wächter, lila = Boss.

const FRAME_PATH := "res://assets/ui/map_frame.png"   ## Rahmen (Meshy)
const SHADER := preload("res://scripts/world/minimap.gdshader")
const HALF := 85.0          ## halbe Kantenlänge der fotografierten Fläche in Metern
const VIEW_RADIUS := 26.0   ## so viele Meter zeigt die Karte um dich herum
const SIZE := 310.0
const INNER := 0.56         ## Karte reicht bis unter den Innenrand des Rahmenbilds (Anteil der Bildbreite)

var _player: Node3D
var _player_body: Node3D
var _foes: Dictionary
var _arena: Node3D          ## NatureArena oder JungleArena
var _mat: ShaderMaterial
var _marks: Control
var _vp: SubViewport


func setup(world: Node3D, player: Node3D, foes: Dictionary, arena: Node3D) -> void:
	_player = player
	_player_body = player.get_node("Body")
	_foes = foes
	_arena = arena
	custom_minimum_size = Vector2(SIZE, SIZE)
	size = Vector2(SIZE, SIZE)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	var inner := SIZE * INNER
	var map := ColorRect.new()
	map.size = Vector2(inner, inner)
	map.position = (Vector2(SIZE, SIZE) - map.size) * 0.5
	map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter("span", VIEW_RADIUS / HALF)
	_mat.set_shader_parameter("world_size", HALF * 2.0)
	map.material = _mat
	add_child(map)

	_marks = Control.new()
	_marks.size = map.size
	_marks.position = map.position
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.draw.connect(_draw_marks)
	add_child(_marks)

	var frame := TextureRect.new()
	frame.texture = load(FRAME_PATH)
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frame.size = Vector2(SIZE, SIZE)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frame)

	_photograph(world)


## Ein Foto der Welt von senkrecht oben (orthografisch), nur einmal gerendert.
func _photograph(world: Node3D) -> void:
	_vp = SubViewport.new()
	_vp.size = Vector2i(1536, 1536)
	_vp.transparent_bg = true   # wo nichts ist, malt der Shader Wald hin
	_vp.world_3d = world.get_world_3d()
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = HALF * 2.0
	cam.near = 1.0
	cam.far = 200.0
	cam.cull_mask = 1               # Namensschilder (Ebene 2) nicht mitfotografieren
	cam.position = Vector3(0, 90, 0)
	cam.rotation_degrees = Vector3(-90, 0, 0)   # Bild-oben = Norden (−Z)
	# gleiche Umgebung wie die Welt, aber ohne Nebel (von oben sähe alles milchig aus)
	var envs := world.find_children("*", "WorldEnvironment", true, false)
	if not envs.is_empty() and (envs[0] as WorldEnvironment).environment:
		var env := (envs[0] as WorldEnvironment).environment.duplicate() as Environment
		env.fog_enabled = false
		env.volumetric_fog_enabled = false
		cam.environment = env
	_vp.add_child(cam)
	cam.current = true
	_mat.set_shader_parameter("map_tex", _vp.get_texture())

	# Figuren kurz ausblenden, damit sie nicht im Foto stehen
	var hidden: Array[Node3D] = [_player]
	for f: Node3D in _foes.values():
		hidden.append(f)
	for n in hidden:
		n.visible = false
	await get_tree().process_frame
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	for n in hidden:
		if is_instance_valid(n):
			n.visible = true


func _process(_delta: float) -> void:
	if _player == null:
		return
	# oben rechts, unter der Fortschrittsanzeige
	position = Vector2(get_viewport_rect().size.x - SIZE + 6.0, -6.0)   # ganz in die Ecke oben rechts
	var p := _player.global_position
	_mat.set_shader_parameter("center", Vector2(p.x + HALF, p.z + HALF) / (HALF * 2.0))
	_marks.queue_redraw()


## Weltposition -> Punkt auf der Karte (Mitte = Spielfigur).
func _to_map(world: Vector3) -> Vector2:
	var rel := Vector2(world.x - _player.global_position.x, world.z - _player.global_position.z)
	return _marks.size * 0.5 + rel / VIEW_RADIUS * (_marks.size.x * 0.5)


func _draw_marks() -> void:
	var c := _marks.size * 0.5
	var r := _marks.size.x * 0.5 - 4.0
	# Weg zur Arena (Trampelpfad unter den Bäumen sichtbar machen)
	var lines: Array[PackedVector2Array] = []
	if _arena.has_method("map_paths"):
		# Urwald: mehrere Wege (Eingang, Rundweg, Abzweige zu den Lichtungen)
		for line: PackedVector2Array in _arena.map_paths():
			var mapped := PackedVector2Array()
			for p2 in line:
				mapped.append(_to_map(Vector3(p2.x, 0, p2.y)))
			lines.append(mapped)
	else:
		var pts := PackedVector2Array()
		var along := 0.0
		while along <= 60.0:
			var p2: Vector2 = _arena._path_point(along)
			pts.append(_to_map(Vector3(p2.x, 0, p2.y)))
			along += 2.0
		lines.append(pts)
	for pts in lines:
		for i in pts.size() - 1:
			if pts[i].distance_to(c) < r and pts[i + 1].distance_to(c) < r:
				_marks.draw_line(pts[i], pts[i + 1], Color(0.95, 0.85, 0.6, 0.55), 3.0, true)
	# Arena
	var arena := _to_map(Vector3.ZERO)
	if arena.distance_to(c) < r + 10.0:
		_marks.draw_arc(arena, _arena.arena_radius / VIEW_RADIUS * c.x, 0, TAU, 32, Color(0.75, 0.85, 1.0, 0.6), 2.0, true)
	# Gegner (am Rand festgehalten, wenn sie außerhalb sind)
	for i: int in _foes:
		var foe := _foes[i] as Node3D
		if not is_instance_valid(foe):
			continue
		var m := _to_map(foe.global_position)
		var off := m - c
		var edge := off.length() > r
		if edge:
			m = c + off.normalized() * r
		var boss := Expedition.is_boss(i)
		var col := Color(0.8, 0.45, 1.0) if boss else Color(1.0, 0.35, 0.3)
		var rad := (6.5 if boss else 5.0) * (0.75 if edge else 1.0)
		_marks.draw_circle(m, rad + 1.5, Color(0, 0, 0, 0.7))
		_marks.draw_circle(m, rad, col)
	# Du: Pfeil in Blickrichtung
	var yaw := _player_body.rotation.y
	var fwd := Vector2(sin(yaw), cos(yaw))
	var side := fwd.orthogonal()
	var tip := c + fwd * 10.0
	var arrow := PackedVector2Array([tip, c - fwd * 6.0 + side * 6.5, c - fwd * 2.5, c - fwd * 6.0 - side * 6.5])
	_marks.draw_colored_polygon(arrow, Color(0, 0, 0, 0.6))
	var inner_arrow := PackedVector2Array()
	for v in arrow:
		inner_arrow.append(c + (v - c) * 0.78)
	_marks.draw_colored_polygon(inner_arrow, Color(1.0, 0.92, 0.55))
