extends Node3D
## Lässt Schwebeinseln sanft auf und ab schweben und langsam drehen.

@export var amplitude := 1.2
@export var speed := 0.35
@export var spin := 0.02

var _base := Vector3.ZERO
var _phase := 0.0


func _ready() -> void:
	_base = position
	_phase = fmod(absf(position.x * 0.37 + position.z * 0.71), TAU)


func _process(delta: float) -> void:
	position.y = _base.y + sin(Time.get_ticks_msec() / 1000.0 * speed + _phase) * amplitude
	rotate_y(spin * delta)
