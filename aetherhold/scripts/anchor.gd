extends Node3D
## Ein Shard-Anker: Teleporter zu einem Gebiet.
## Gesperrt = Runen und Kristall erloschen, kein Strahl. Befreit = Farbe, Strahl zur Insel, Portal offen.
## Das Modell kommt aus dem Blender-Baukasten (assets/models/anker_<id>.glb).

@export var shard_id := "ashen"
@export var display_name := "Ashen Frontier"
@export var shard_color := Color(1.0, 0.48, 0.18)
@export var island_path: NodePath
@export var beam_path: NodePath
## Szene des Gebiets, z. B. "res://scenes/ashen_frontier.tscn". Leer = Platzhalter-Reise zurück in den Hub.
@export_file("*.tscn") var target_scene := ""

const PORTAL_SHADER := preload("res://aetherhold/shaders/portal.gdshader")

var unlocked := false
var _off_mat: StandardMaterial3D
var _glowers: Array[MeshInstance3D] = []
var _veils: Array[MeshInstance3D] = []   # durchsichtige Leuchtteile (Nebel, Wasser): bei Sperre ausblenden
var _beam_mats: Array[ShaderMaterial] = []
var _beam_base: Array[float] = []
var _tween: Tween
var _crystal_base := Vector3.ZERO
var _gimbals: Array[Node3D] = []

static var _grey_overlay: StandardMaterial3D

@onready var model: Node3D = $Model
@onready var light: OmniLight3D = $Light
@onready var channel: MeshInstance3D = $Channel
@onready var motes: GPUParticles3D = $Motes
@onready var label: Label3D = $Label
@onready var trigger: Area3D = $Trigger
@onready var island: Node3D = get_node_or_null(island_path)
@onready var beam: Node3D = get_node_or_null(beam_path)
@onready var crystal: Node3D = _part("Kristall")
@onready var splinters: Node3D = _part("Kristall_Splitter")
@onready var portal: MeshInstance3D = _part("Portal")
@onready var sparks: Node3D = _part("Funken")


func _part(part_name: String) -> Node:
	# Teil im Modell finden, auch wenn Blender beim Export ".001" angehängt hat
	var n := model.find_child(part_name, true, false)
	if n:
		return n
	var found := model.find_children(part_name + "_0*", "", true, false)
	return found[0] if found.size() > 0 else null


func _ready() -> void:
	add_to_group("interactable")
	_off_mat = StandardMaterial3D.new()
	_off_mat.albedo_color = Color(0.48, 0.47, 0.6)
	_off_mat.roughness = 0.45
	if _grey_overlay == null:
		_grey_overlay = StandardMaterial3D.new()
		_grey_overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_grey_overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_grey_overlay.albedo_color = Color(0.15, 0.14, 0.26, 0.78)
	# alles, was im Modell leuchtet (Runen, Kristall, Glut ...), erlischt bei gesperrtem Anker
	for m in model.find_children("*", "MeshInstance3D", true, false):
		var mat := (m as MeshInstance3D).get_active_material(0) as BaseMaterial3D
		if m == portal or mat == null or not mat.emission_enabled:
			continue
		if mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			_veils.append(m)
		else:
			_glowers.append(m)
	if portal:
		var sm := ShaderMaterial.new()
		sm.shader = PORTAL_SHADER
		# helle Shard-Farben (Frost, Sturm) brauchen weniger Intensität, sonst strahlt das Portal weiß aus
		var lum := shard_color.get_luminance()
		sm.set_shader_parameter("inner_color", shard_color.lightened(0.3))
		sm.set_shader_parameter("outer_color", shard_color.darkened(0.45))
		sm.set_shader_parameter("intensity", 0.85 * 0.55 / maxf(0.55, lum))
		sm.set_shader_parameter("radius", 0.97)
		sm.set_shader_parameter("strength", 0.75)
		portal.material_override = sm
	if crystal:
		_crystal_base = crystal.position
	for n in ["Gimbal_A", "Gimbal_B"]:
		var g := _part(n) as Node3D
		if g:
			_gimbals.append(g)
	if beam:
		for m in beam.find_children("*", "MeshInstance3D", true, false):
			var sm := (m as MeshInstance3D).material_override as ShaderMaterial
			if sm:
				_beam_mats.append(sm)
				_beam_base.append(float(sm.get_shader_parameter("intensity")))
	trigger.body_entered.connect(_on_enter)
	trigger.body_exited.connect(_on_exit)


func _process(delta: float) -> void:
	if crystal:
		crystal.rotate_y(delta * (1.4 if unlocked else 0.25))
		crystal.position = _crystal_base + Vector3(0, sin(Time.get_ticks_msec() / 700.0) * (0.15 if unlocked else 0.03), 0)
	if splinters:
		splinters.rotate_y(delta * (-0.9 if unlocked else -0.1))
	for i in _gimbals.size():
		_gimbals[i].rotate_y(delta * (0.7 if i == 0 else -0.5))


func set_unlocked(value: bool, animated := false) -> void:
	unlocked = value
	for g in _glowers:
		g.material_override = null if value else _off_mat
	for v in _veils:
		v.visible = value
	if portal:
		portal.visible = value
	if sparks:
		sparks.visible = value
	motes.emitting = value
	var ch := StandardMaterial3D.new()
	ch.albedo_color = shard_color if value else Color(0.6, 0.58, 0.72)
	ch.emission_enabled = value
	ch.emission = shard_color
	ch.emission_energy_multiplier = 3.0
	channel.material_override = ch
	light.light_energy = 2.5 if value else 0.15
	label.modulate = shard_color.lightened(0.25) if value else Color(0.75, 0.74, 0.85)
	label.text = display_name if value else display_name + "\n(versiegelt)"
	if island:
		for g in island.find_children("*", "GeometryInstance3D", true, false):
			(g as GeometryInstance3D).material_overlay = null if value else _grey_overlay
		for p in island.find_children("*", "GPUParticles3D", true, false):
			(p as GPUParticles3D).emitting = value
		for l in island.find_children("*", "Light3D", true, false):
			(l as Light3D).visible = value
	if beam:
		if _tween:
			_tween.kill()
		if value and animated:
			beam.visible = true
			_tween = create_tween().set_parallel(true)
			for i in _beam_mats.size():
				var mat := _beam_mats[i]
				mat.set_shader_parameter("intensity", 0.0)
				_tween.tween_method(func(v: float): mat.set_shader_parameter("intensity", v), 0.0, _beam_base[i], 2.0)
		else:
			beam.visible = value
			for i in _beam_mats.size():
				_beam_mats[i].set_shader_parameter("intensity", _beam_base[i])


func get_prompt() -> String:
	if unlocked:
		return "[E] Reise nach %s" % display_name
	return "%s ist versiegelt" % display_name


func interact(hub: Node) -> void:
	if unlocked:
		hub.travel(self)
	else:
		hub.ui.toast("Versiegelt. Dieses Gebiet ist noch nicht erreichbar.")


func get_return_point() -> Vector3:
	return to_global(Vector3(0, 0.6, 5.2))


func _on_enter(body: Node) -> void:
	if body.is_in_group("player"):
		get_tree().get_first_node_in_group("hub").set_focus(self)


func _on_exit(body: Node) -> void:
	if body.is_in_group("player"):
		get_tree().get_first_node_in_group("hub").clear_focus(self)
