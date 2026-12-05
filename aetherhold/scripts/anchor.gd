extends Node3D
## Ein Shard-Anker: Teleporter zu einem Gebiet.
## Gesperrt = grau und ohne Strahl, befreit = Farbe, Strahl zur Insel, Portal offen.

@export var shard_id := "ashen"
@export var display_name := "Ashen Frontier"
@export var shard_color := Color(1.0, 0.48, 0.18)
@export var island_path: NodePath
@export var beam_path: NodePath
## Szene des Gebiets, z. B. "res://scenes/ashen_frontier.tscn". Leer = Platzhalter-Reise zurück in den Hub.
@export_file("*.tscn") var target_scene := ""

var unlocked := false
var _lit_mat: StandardMaterial3D
var _off_mat: StandardMaterial3D
var _beam_mats: Array[ShaderMaterial] = []
var _beam_base: Array[float] = []
var _tween: Tween

static var _grey_overlay: StandardMaterial3D

@onready var crystal: MeshInstance3D = $Crystal
@onready var portal: MeshInstance3D = $Portal
@onready var light: OmniLight3D = $Light
@onready var rune: MeshInstance3D = $RuneRing
@onready var channel: MeshInstance3D = $Channel
@onready var motes: GPUParticles3D = $Motes
@onready var label: Label3D = $Label
@onready var trigger: Area3D = $Trigger
@onready var island: Node3D = get_node_or_null(island_path)
@onready var beam: Node3D = get_node_or_null(beam_path)


func _ready() -> void:
	add_to_group("interactable")
	_lit_mat = StandardMaterial3D.new()
	_lit_mat.albedo_color = shard_color.lightened(0.3)
	_lit_mat.emission_enabled = true
	_lit_mat.emission = shard_color
	_lit_mat.emission_energy_multiplier = 4.0
	_lit_mat.roughness = 0.15
	_off_mat = StandardMaterial3D.new()
	_off_mat.albedo_color = Color(0.56, 0.55, 0.66)
	_off_mat.roughness = 0.4
	if _grey_overlay == null:
		_grey_overlay = StandardMaterial3D.new()
		_grey_overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_grey_overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_grey_overlay.albedo_color = Color(0.66, 0.65, 0.76, 0.78)
	if beam:
		for m in beam.find_children("*", "MeshInstance3D", true, false):
			var sm := (m as MeshInstance3D).material_override as ShaderMaterial
			if sm:
				_beam_mats.append(sm)
				_beam_base.append(float(sm.get_shader_parameter("intensity")))
	trigger.body_entered.connect(_on_enter)
	trigger.body_exited.connect(_on_exit)


func _process(delta: float) -> void:
	crystal.rotate_y(delta * (1.4 if unlocked else 0.25))
	crystal.position.y = 3.1 + sin(Time.get_ticks_msec() / 700.0) * (0.15 if unlocked else 0.03)


func set_unlocked(value: bool, animated := false) -> void:
	unlocked = value
	crystal.material_override = _lit_mat if value else _off_mat
	rune.material_override = _lit_mat if value else _off_mat
	channel.material_override = _lit_mat if value else _off_mat
	portal.visible = value
	motes.emitting = value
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
	return to_global(Vector3(0, 0.6, 5.0))


func _on_enter(body: Node) -> void:
	if body.is_in_group("player"):
		get_tree().get_first_node_in_group("hub").set_focus(self)


func _on_exit(body: Node) -> void:
	if body.is_in_group("player"):
		get_tree().get_first_node_in_group("hub").clear_focus(self)
