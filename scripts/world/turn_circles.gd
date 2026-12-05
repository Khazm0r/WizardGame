class_name TurnCircles
extends Node3D
## Bodenmarkierungen im Duell: ein grüner Standkreis unter dir, ein roter unter
## dem Gegner. Wer am Zug ist, zeigt der Stundenzeiger der Uhr in der Mitte des
## Kampfkreises: er dreht sich zügig zum Aktiven (XII = Gegner, VI = du).
## Ist dieselbe Seite nochmal dran, dreht er schnell eine ganze Runde.
## Der Standkreis des Aktiven wird heller. Jede Seite hat daneben einen kleinen
## Gehilfenkreis (höchstens ein Gehilfe je Seite).

const PLAYER_COLOR := Color(0.35, 0.92, 0.45)
const ENEMY_COLOR := Color(0.95, 0.25, 0.2)
const RING_SIZE := 1.86     ## Durchmesser der Standkreise (m): mit etwas Abstand innerhalb der goldenen Linien
const LIFT := 0.05          ## knapp über dem Kampfkreis (der liegt auf 0.04)
const HAND_TIME := 0.8      ## Sekunden für eine halbe Umdrehung des Stundenzeigers (früher 2.2)
const SPIN_TIME := 0.55     ## schnelle ganze Runde, wenn dieselbe Seite nochmal dran ist
const MINION_SIZE := 1.2    ## Durchmesser der Gehilfenkreise (m)
const MINION_ANGLE := 0.5   ## Versatz (rad) entlang des Runenbands vom Standkreis
const MINION_EMPTY := 0.3   ## Helligkeit eines leeren Gehilfenkreises
const MINION_FULL := 0.95

var _player_ring: MeshInstance3D
var _enemy_ring: MeshInstance3D
var _circle: ShaderMaterial    ## Material des Kampfkreises (Uhr)
var _player_pos := Vector3.ZERO
var _enemy_pos := Vector3.ZERO
var _player_turn := true
var _angle := 0.0              ## Zielrichtung des Stundenzeigers (rad, in xz)
var _shown := 0.0              ## aktuell gezeigte Richtung
var _first := true             ## erster Zug des Kampfes: noch keine Drehung
var _turn_tw: Tween
var _player_minion: MeshInstance3D
var _enemy_minion: MeshInstance3D


func setup(player_pos: Vector3, enemy_pos: Vector3, circle_mat: ShaderMaterial = null) -> void:
	_player_pos = Vector3(player_pos.x, 0, player_pos.z)
	_enemy_pos = Vector3(enemy_pos.x, 0, enemy_pos.z)
	_player_ring = _make_plane(RING_SIZE, preload("res://shaders/stand_circle.gdshader"), 1)
	_player_ring.position = _player_pos + Vector3.UP * LIFT
	_player_ring.material_override.set_shader_parameter("ring_color", PLAYER_COLOR)
	_enemy_ring = _make_plane(RING_SIZE, preload("res://shaders/stand_circle.gdshader"), 1)
	_enemy_ring.position = _enemy_pos + Vector3.UP * LIFT
	_enemy_ring.material_override.set_shader_parameter("ring_color", ENEMY_COLOR)
	_enemy_ring.material_override.set_shader_parameter("rotation_speed", -0.02)
	_player_ring.material_override.set_shader_parameter("intensity", 1.0)
	_enemy_ring.material_override.set_shader_parameter("intensity", 0.5)
	_circle = circle_mat
	_angle = _dir(true).angle()
	_shown = _angle
	if _circle:
		_circle.set_shader_parameter("stand_a", Vector2(_player_pos.x, _player_pos.z))
		_circle.set_shader_parameter("stand_b", Vector2(_enemy_pos.x, _enemy_pos.z))
		_circle.set_shader_parameter("stand_radius", RING_SIZE * 0.5 * 0.96)
		_circle.set_shader_parameter("turn_dir", _dir(true))
	_player_minion = _make_minion_ring(true)
	_enemy_minion = _make_minion_ring(false)


func _make_plane(size: float, shader: Shader, priority: int) -> MeshInstance3D:
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(size, size)
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.render_priority = priority   # immer über dem Kampfkreis, Tiefentest bleibt an
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


## xz-Richtung von der Kreismitte zum Aktiven.
func _dir(player_turn: bool) -> Vector2:
	var t := _player_pos if player_turn else _enemy_pos
	return Vector2(t.x, t.z).normalized() if Vector2(t.x, t.z).length() > 0.01 else Vector2(0, 1)


## Stundenzeiger zu dem drehen, der am Zug ist; dessen Kreis leuchtet auf.
## Ist dieselbe Seite zweimal hintereinander dran, macht der Zeiger eine schnelle
## ganze Runde (360°) und zeigt wieder auf sie.
func set_turn(player_turn: bool, instant := false) -> void:
	if _player_ring == null:
		return
	var changed := player_turn != _player_turn
	var again := not changed and not _first
	_first = false
	_player_turn = player_turn
	if _turn_tw:
		_turn_tw.kill()
	if instant:
		_angle = _dir(player_turn).angle()
		_shown = _angle
		if _circle:
			_circle.set_shader_parameter("turn_dir", _dir(player_turn))
		_apply(1.0, player_turn)
		return
	_turn_tw = create_tween().set_parallel()
	if _circle and changed:
		# Stundenzeiger im Uhrzeigersinn eine halbe Umdrehung weiter, ruhig wie ein Uhrwerk;
		# startet dort, wo er gerade steht (falls der letzte Wechsel noch lief)
		var from := _shown
		_angle += PI
		_turn_tw.tween_method(_set_hand, from, _angle, HAND_TIME) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	elif _circle and again:
		# noch einmal dieselbe Seite: schnelle ganze Runde
		var from := _shown
		_angle += TAU
		_turn_tw.tween_method(_set_hand, from, _angle, SPIN_TIME) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_turn_tw.tween_method(_apply.bind(player_turn), 0.0, 1.0, 0.45) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# kurzer Lichtpuls auf Uhr und aktivem Kreis
	var ring := _player_ring if player_turn else _enemy_ring
	var flash := func(v: float) -> void:
		ring.material_override.set_shader_parameter("pulse", v)
		if _circle:
			_circle.set_shader_parameter("star_glow", v)
	_turn_tw.tween_method(flash, 1.0, 0.0, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## Helligkeit der Standkreise überblenden (t = 0 alter Zustand … 1 neuer Zustand).
func _apply(t: float, player_turn: bool) -> void:
	var on := 1.0 if player_turn else 0.5
	var off := 0.5 if player_turn else 1.0
	var pm := _player_ring.material_override as ShaderMaterial
	var em := _enemy_ring.material_override as ShaderMaterial
	pm.set_shader_parameter("intensity", lerpf(pm.get_shader_parameter("intensity"), on, t))
	em.set_shader_parameter("intensity", lerpf(em.get_shader_parameter("intensity"), off, t))


func _set_hand(a: float) -> void:
	_shown = a
	_circle.set_shader_parameter("turn_dir", Vector2(cos(a), sin(a)))


## Bodenposition des Gehilfenkreises einer Seite (im Runenband neben dem Standkreis,
## punktsymmetrisch zur Mitte: deiner und der des Gegners auf gegenüberliegenden Seiten).
func minion_spot(player_side := true) -> Vector3:
	var base := _player_pos if player_side else _enemy_pos
	var v := Vector2(base.x, base.z).rotated(-MINION_ANGLE)   # punktsymmetrisch: deiner rechts, der des Gegners links
	return Vector3(v.x, 0.0, v.y)


func _make_minion_ring(player_side: bool) -> MeshInstance3D:
	var ring := _make_plane(MINION_SIZE, preload("res://shaders/stand_circle.gdshader"), 1)
	ring.position = minion_spot(player_side) + Vector3.UP * LIFT
	var mat := ring.material_override as ShaderMaterial
	mat.set_shader_parameter("ring_color", PLAYER_COLOR.lightened(0.2) if player_side else ENEMY_COLOR.lightened(0.2))
	mat.set_shader_parameter("intensity", MINION_EMPTY)
	mat.set_shader_parameter("rotation_speed", 0.03 if player_side else -0.03)
	if _circle:
		var p := minion_spot(player_side)
		_circle.set_shader_parameter(&"minion_a" if player_side else &"minion_b",
			Vector3(p.x, p.z, MINION_SIZE * 0.5 * 0.96))
	return ring


## Gehilfenkreis einer Seite besetzt (hell, kurzer Puls) oder leer (gedämpft).
func set_minion(player_side: bool, occupied: bool) -> void:
	var ring := _player_minion if player_side else _enemy_minion
	if ring == null:
		return
	var mat := ring.material_override as ShaderMaterial
	var tw := ring.create_tween().set_parallel()
	tw.tween_method(func(v: float) -> void: mat.set_shader_parameter("intensity", v),
		mat.get_shader_parameter("intensity"), MINION_FULL if occupied else MINION_EMPTY, 0.4)
	if occupied:
		tw.tween_method(func(v: float) -> void: mat.set_shader_parameter("pulse", v), 1.0, 0.0, 0.8) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## Kurzes Aufleuchten eines Gehilfenkreises, wenn der Gehilfe handelt.
func flash_minion(player_side := true) -> void:
	var ring := _player_minion if player_side else _enemy_minion
	if ring == null:
		return
	var mat := ring.material_override as ShaderMaterial
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void: mat.set_shader_parameter("pulse", v), 1.0, 0.0, 0.8) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## Wartet, bis der Stundenzeiger beim Aktiven angekommen ist (erst dann wird gehandelt).
func wait_hand() -> void:
	while _turn_tw and _turn_tw.is_valid() and _turn_tw.is_running() and absf(_shown - _angle) > 0.01:
		await get_tree().process_frame
