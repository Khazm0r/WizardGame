extends CharacterBody3D
## Spielfigur im Hub (Third Person) – dieselbe Figur wie im Kampf (ModularCharacter).
## WASD laufen, Shift rennen, Leertaste springen, Maus umsehen, Mausrad Zoom.

@export var speed := 6.0
@export var sprint_speed := 12.0
@export var jump_velocity := 6.0
@export var mouse_sensitivity := 0.0025

@onready var pivot: Node3D = $Pivot
@onready var arm: SpringArm3D = $Pivot/SpringArm3D
@onready var cam: Camera3D = $Pivot/SpringArm3D/Camera3D
@onready var body: Node3D = $Body
@onready var figure: ModularCharacter = $Body/Figur

var gravity := float(ProjectSettings.get_setting("physics/3d/default_gravity"))
var spawn := Vector3.ZERO
var _anim := ""


func _ready() -> void:
	spawn = global_position
	arm.add_excluded_object(get_rid())


func _unhandled_input(event: InputEvent) -> void:
	if not cam.current:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		pivot.rotation.y -= event.relative.x * mouse_sensitivity
		arm.rotation.x = clampf(arm.rotation.x - event.relative.y * mouse_sensitivity, -1.25, 0.35)
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			MOUSE_BUTTON_WHEEL_UP:
				arm.spring_length = maxf(2.0, arm.spring_length - 0.6)
			MOUSE_BUTTON_WHEEL_DOWN:
				arm.spring_length = minf(18.0, arm.spring_length + 0.6)


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta
	var active := cam.current
	if active and Input.is_key_pressed(KEY_SPACE) and is_on_floor():
		velocity.y = jump_velocity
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
	move_and_slide()
	_update_animation()
	if global_position.y < -40.0:
		global_position = spawn
		velocity = Vector3.ZERO


## Wählt die passende Animation der Kampf-Figur: stehen, laufen, rennen, springen.
func _update_animation() -> void:
	var flat := Vector2(velocity.x, velocity.z).length()
	var anim := "Idle"
	if not is_on_floor() and absf(velocity.y) > 1.0:
		anim = "Jump"
	elif flat > speed + 1.0:
		anim = "Sprint"
	elif flat > 0.1:
		anim = "Jog_Fwd"
	if anim != _anim:
		_anim = anim
		figure.play(anim, 0.2)
