extends Node3D
## Ein Zauber-Effekt, der aufsteigt, kurz stehen bleibt und wieder verschwindet.
## Das Material wird hier auf das Modell gelegt (eine importierte GLB-Szene
## hat selbst keine Material-Eigenschaft).

@export var fire_material: ShaderMaterial
@export var spin_speed := 1.4       ## Umdrehung in rad/s
@export var light_color := Color(1.0, 0.5, 0.15)

var _light: OmniLight3D


func _ready() -> void:
	for mi: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		mi.material_override = fire_material
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_light = OmniLight3D.new()
	_light.light_color = light_color
	_light.light_energy = 0.0
	_light.omni_range = 9.0
	_light.position = Vector3(0, 1.5, 0)
	add_child(_light)


func _process(delta: float) -> void:
	rotate_y(spin_speed * delta)


## Spielt den Effekt einmal ab und entfernt ihn danach.
func play(size := 1.0, hold := 1.5) -> void:
	scale = Vector3(0.25, 0.02, 0.25) * size
	var tw := create_tween()
	tw.set_parallel()
	tw.tween_property(self, "scale", Vector3.ONE * size, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_light, "light_energy", 5.0, 0.4)
	tw.chain().tween_interval(hold)
	tw.chain()
	tw.tween_property(self, "scale", Vector3(0.05, 1.25, 0.05) * size, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(_light, "light_energy", 0.0, 0.45)
	tw.chain().tween_callback(queue_free)
