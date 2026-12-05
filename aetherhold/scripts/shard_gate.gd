extends Node3D
## Das große Shard-Tor vor dem Pfeiler. Für jeden befreiten Shard leuchtet ein Edelstein (Gem_<id> im Modell).

const PORTAL_SHADER := preload("res://aetherhold/shaders/portal.gdshader")
const GEMS := ["void", "frost", "sturm", "archiv", "toten", "hain", "ashen"]

@onready var model: Node3D = $Model
var _portal_mat: ShaderMaterial
var _gem_mats := {}


func _ready() -> void:
	var portal := model.find_child("Portal", true, false) as MeshInstance3D
	if portal == null:
		var found := model.find_children("Portal_0*", "", true, false)
		portal = found[0] as MeshInstance3D if found.size() > 0 else null
	if portal:
		_portal_mat = ShaderMaterial.new()
		_portal_mat.shader = PORTAL_SHADER
		_portal_mat.set_shader_parameter("inner_color", Color(0.7, 0.85, 1.0))
		_portal_mat.set_shader_parameter("outer_color", Color(0.3, 0.55, 0.95))
		_portal_mat.set_shader_parameter("intensity", 0.6)
		_portal_mat.set_shader_parameter("strength", 0.8)
		_portal_mat.set_shader_parameter("radius", 0.97)
		portal.material_override = _portal_mat


func set_state(unlocked: Array, colors: Dictionary, attack: bool) -> void:
	for id in GEMS:
		var gem := model.find_child("Gem_" + id, true, false) as MeshInstance3D
		if gem == null:
			continue
		var lit: bool = (id == "void" and attack) or (id in unlocked)
		var col: Color = colors.get(id, Color(1.0, 0.25, 0.7))
		if not _gem_mats.has(id):
			_gem_mats[id] = StandardMaterial3D.new()
		var m: StandardMaterial3D = _gem_mats[id]
		m.albedo_color = col if lit else Color(0.45, 0.44, 0.55)
		m.emission_enabled = lit
		m.emission = col
		m.emission_energy_multiplier = 5.0
		m.metallic = 0.2
		m.roughness = 0.15
		gem.material_override = m
	if _portal_mat:
		_portal_mat.set_shader_parameter("inner_color", Color(0.05, 0.0, 0.08) if attack else Color(0.7, 0.85, 1.0))
		_portal_mat.set_shader_parameter("outer_color", Color(1.0, 0.25, 0.7) if attack else Color(0.3, 0.55, 0.95))
