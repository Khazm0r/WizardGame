extends Node3D
## Lässt schwebende Dinge sanft auf und ab gleiten.

@export var amplitude := 0.5
@export var speed := 0.4
var _base_y := 0.0
var _phase := 0.0


func _ready() -> void:
	_base_y = position.y
	_phase = randf() * TAU


func _process(_delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	position.y = _base_y + sin(t * speed + _phase) * amplitude
