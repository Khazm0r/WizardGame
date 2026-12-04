extends Node3D
## Dreht ein Objekt langsam um eine Achse (Halo-Ringe, Kristalle).

@export var axis := Vector3.FORWARD
@export var degrees_per_second := 6.0


func _process(delta: float) -> void:
	rotate_object_local(axis.normalized(), deg_to_rad(degrees_per_second) * delta)
