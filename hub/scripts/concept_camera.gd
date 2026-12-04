extends Camera3D
## Kamerafahrt aus dem Blickwinkel des Konzeptbilds, mit langsamer Bewegung.

@export var target := Vector3(0, 12, -14)
@export var drift := Vector3(9.0, 2.5, 4.0)
@export var drift_speed := 0.05

var _base := Vector3.ZERO
var _t := 0.0


func _ready() -> void:
	_base = position
	look_at(target)


func _process(delta: float) -> void:
	_t += delta * drift_speed
	position = _base + Vector3(sin(_t) * drift.x, sin(_t * 1.3) * drift.y, cos(_t * 0.7) * drift.z - drift.z)
	look_at(target)
