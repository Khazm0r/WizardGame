extends Node3D
## Dreht den Knoten gleichmäßig um eine Achse (Ringe, Halo, Messingringe).

@export var axis := Vector3.UP
@export var speed := 0.3


func _process(delta: float) -> void:
	rotate_object_local(axis.normalized(), speed * delta)
