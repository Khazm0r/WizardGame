extends Node3D
## Das große Shard-Tor vor dem Pfeiler. Für jeden befreiten Shard leuchtet ein Edelstein.

@onready var portal: MeshInstance3D = $Portal
var _gem_mats := {}


func set_state(unlocked: Array, colors: Dictionary, attack: bool) -> void:
	for gem in $Gems.get_children():
		var id := String(gem.name).trim_prefix("Gem_")
		var lit := (id == "void" and attack) or (id in unlocked)
		var col: Color = colors.get(id, Color(1.0, 0.25, 0.7))
		if not _gem_mats.has(id):
			_gem_mats[id] = StandardMaterial3D.new()
		var m: StandardMaterial3D = _gem_mats[id]
		m.albedo_color = col if lit else Color(0.45, 0.44, 0.55)
		m.emission_enabled = lit
		m.emission = col
		m.emission_energy_multiplier = 4.0
		m.metallic = 0.3
		m.roughness = 0.2
		gem.material_override = m
	var sm := portal.material_override as ShaderMaterial
	if sm:
		sm.set_shader_parameter("inner_color", Color(0.05, 0.0, 0.08) if attack else Color(1, 1, 1))
		sm.set_shader_parameter("outer_color", Color(1.0, 0.25, 0.7) if attack else Color(0.45, 0.8, 1.0))
