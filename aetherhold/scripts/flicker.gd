extends Node3D
## Blitze über den Sturmspitzen: Kinder blitzen zufällig auf.

@export var light_path: NodePath
@export var min_wait := 0.6
@export var max_wait := 3.0
var _light: OmniLight3D


func _ready() -> void:
	_light = get_node_or_null(light_path)
	for c in get_children():
		c.visible = false
	_loop()


func _loop() -> void:
	while is_inside_tree():
		await get_tree().create_timer(randf_range(min_wait, max_wait)).timeout
		if get_child_count() == 0:
			return
		var bolt: Node3D = get_child(randi() % get_child_count())
		for i in randi_range(1, 3):
			bolt.visible = true
			if _light:
				_light.light_energy = 12.0
			await get_tree().create_timer(randf_range(0.04, 0.09)).timeout
			bolt.visible = false
			if _light:
				_light.light_energy = 1.5
			await get_tree().create_timer(randf_range(0.03, 0.08)).timeout
