extends CharacterBody3D
## Spielfigur in Aetherhold – Kopie von hub/scripts/player.gd (der alte Hub bleibt unberührt).
## Dazu: „frozen“ (Reise durch einen Shard-Anker), Gruppe „player“ (Anker und Infozonen
## erkennen die Figur daran) und automatisches Stufensteigen für Treppen und Sockel.
## WASD laufen, Shift rennen, Leertaste springen, Maus umsehen, Mausrad Zoom.

@export var speed := 4.2
@export var sprint_speed := 7.5
@export var jump_velocity := 6.0
@export var mouse_sensitivity := 0.0025
@export var step_height := 0.45

var frozen := false      ## true: Figur steht still (Reise durch einen Anker)

@onready var pivot: Node3D = $Pivot
@onready var arm: SpringArm3D = $Pivot/SpringArm3D
@onready var cam: Camera3D = $Pivot/SpringArm3D/Camera3D
@onready var body: Node3D = $Body
@onready var figure: ModularCharacter = $Body/Figur

var gravity := float(ProjectSettings.get_setting("physics/3d/default_gravity"))
var spawn := Vector3.ZERO
var _anim := ""
var _air := false        ## in der Luft (Sprung oder Fall) – bleibt bis zur Landung gesetzt
var _air_time := 0.0     ## wie lange schon ohne Bodenkontakt
var _jumped := false     ## in diesem Physikschritt abgesprungen
var _land_left := 0.0    ## Restzeit der Lande-Animation im Stand

# Glättung: Physik läuft mit 60 Hz, das Bild oft mit 120+ Hz. Figur und Kamera werden
# dazwischen interpoliert, sonst springt alles alle zwei Bilder (wirkt wie Unschärfe/Doppelbild).
var _prev_pos := Vector3.ZERO
var _cur_pos := Vector3.ZERO
var _body_base := Vector3.ZERO
var _pivot_base := Vector3.ZERO


func _enter_tree() -> void:
	add_to_group("player")


func _ready() -> void:
	spawn = global_position
	arm.add_excluded_object(get_rid())
	_body_base = body.position
	_pivot_base = pivot.position
	_prev_pos = global_position
	_cur_pos = global_position


func _process(_delta: float) -> void:
	var off := Vector3.ZERO
	# Nur glätten, wenn sich seit dem letzten Physikschritt nichts von außen verschoben hat (Teleport).
	if is_physics_processing() and global_position.is_equal_approx(_cur_pos):
		off = _prev_pos.lerp(_cur_pos, Engine.get_physics_interpolation_fraction()) - _cur_pos
		off = global_basis.inverse() * off
	body.position = _body_base + off
	pivot.position = _pivot_base + off


func _unhandled_input(event: InputEvent) -> void:
	if not cam.current:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var sens := mouse_sensitivity * GameSettings.mouse_sens
		pivot.rotation.y -= event.relative.x * sens
		arm.rotation.x = clampf(arm.rotation.x - event.relative.y * sens, -1.25, 0.35)
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			MOUSE_BUTTON_WHEEL_UP:
				arm.spring_length = maxf(2.0, arm.spring_length - 0.6)
			MOUSE_BUTTON_WHEEL_DOWN:
				arm.spring_length = minf(18.0, arm.spring_length + 0.6)


func _physics_process(delta: float) -> void:
	_prev_pos = global_position
	if not is_on_floor():
		velocity.y -= gravity * delta
	var active := cam.current and not frozen
	_jumped = false
	if active and Input.is_key_pressed(KEY_SPACE) and is_on_floor():
		velocity.y = jump_velocity
		_jumped = true
	var input := Vector2.ZERO
	if active:
		input.x = float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A))
		input.y = float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W))
	var dir := pivot.global_transform.basis * Vector3(input.x, 0.0, input.y)
	dir.y = 0.0
	dir = dir.normalized()
	var s := sprint_speed if Input.is_key_pressed(KEY_SHIFT) else speed
	velocity.x = dir.x * s
	velocity.z = dir.z * s
	if dir.length() > 0.01:
		body.rotation.y = lerp_angle(body.rotation.y, atan2(dir.x, dir.z), 10.0 * delta)
	if frozen:   # Reise: die Hub-Szene bewegt die Figur selbst (Tween nach oben)
		velocity = Vector3.ZERO
	else:
		_try_step_up(delta)
		move_and_slide()
	_air_time = 0.0 if is_on_floor() else _air_time + delta
	_update_animation(delta)
	if global_position.y < -40.0:
		global_position = spawn
		velocity = Vector3.ZERO
		_prev_pos = global_position
	_cur_pos = global_position


## Wählt die passende Animation der Kampf-Figur: stehen, laufen, rennen, springen.
## Ein Sprung läuft genau einmal durch: Absprung -> Flugpose -> Landung. Solange die Figur
## in der Luft ist, wird nicht zurück auf Stehen/Laufen gewechselt (früher kippte die
## Animation am Scheitelpunkt, wo velocity.y ~ 0 ist, kurz weg und startete den Sprung neu).
func _update_animation(delta: float) -> void:
	var flat := Vector2(velocity.x, velocity.z).length()
	if _jumped:
		_air = true
		_land_left = 0.0
		_set_anim("Jump_Start", 0.1, 0.18, true)   # Ausholen überspringen – wir heben sofort ab
		return
	if not _air and _air_time > 0.15:   # von einer Kante gefallen
		_air = true
		_set_anim("Jump", 0.25)
	if _air:
		if not is_on_floor():
			var ap := figure.anim_player
			if _anim == "Jump_Start" and ap and ap.current_animation_position >= ap.current_animation_length - 0.3:
				_set_anim("Jump", 0.3)
			return
		_air = false
		if flat < 0.1:
			_land_left = 0.55
			_set_anim("Jump_Land", 0.1, 0.12)
			return
	if _land_left > 0.0:
		_land_left -= delta
		if flat < 0.1:
			return
		_land_left = 0.0
	var anim := "Idle"
	if flat > speed + 1.0:
		anim = "Sprint"
	elif flat > 0.1:
		anim = "Jog_Fwd"
	_set_anim(anim, 0.2)


func _set_anim(anim: String, blend: float, from := 0.0, force := false) -> void:
	if anim == _anim and not force:
		return
	_anim = anim
	figure.play(anim, blend)
	if from > 0.0 and figure.anim_player:
		figure.anim_player.seek(from, true)


## Kleine Stufen (Treppen, Sockel) automatisch hochsteigen.
func _try_step_up(delta: float) -> void:
	var motion := Vector3(velocity.x, 0.0, velocity.z) * delta
	if motion.length() < 0.001 or not is_on_floor():
		return
	if not test_move(global_transform, motion):
		return
	var up := Vector3(0, step_height, 0)
	if test_move(global_transform, up):
		return
	if test_move(global_transform.translated(up), motion):
		return
	global_position += up
