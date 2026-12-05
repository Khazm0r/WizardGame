extends Node3D
## Aetherhold: verwaltet Fortschritt (welche Shards befreit sind), Angriffsmodus und Reisen.
##
## Tasten (Demo): U = nächsten Shard freischalten, K = Angriff in Akt 3 an/aus, H = Hilfe.

const ORDER := ["ashen", "frost", "sturm", "hain", "archiv", "toten"]

@export var unlocked: Array[String] = ["ashen"]
@export var attack_mode := false

@onready var player: CharacterBody3D = $Player
@onready var ui: CanvasLayer = $UI
@onready var env: Environment = $WorldEnvironment.environment
@onready var sun: DirectionalLight3D = $Sun
@onready var gate: Node3D = $Pillar/ShardGate

var anchors := {}
var focus: Node = null
var busy := false
var _sky_mat: ShaderMaterial
var _calm := {}
var _attack_tw: Tween
var _spinners: Array = []   # [Node3D, Achse, Geschwindigkeit]


func _ready() -> void:
	add_to_group("hub")
	for a in $Anchors.get_children():
		anchors[a.shard_id] = a
	_sky_mat = env.sky.sky_material as ShaderMaterial
	_calm = {
		"fog": env.fog_light_color,
		"sun": sun.light_color,
		"ambient": env.ambient_light_color,
	}
	# drehende Teile aus den Blender-Modellen
	for entry in [["Kern_RingA", Vector3.UP, 0.35], ["Kern_RingB", Vector3.UP, -0.25], ["Echo_Kristall", Vector3.UP, 0.8]]:
		var n := find_child(entry[0], true, false) as Node3D
		if n:
			_spinners.append([n, entry[1], entry[2]])
	for n in $Outer.find_children("Kristall*", "Node3D", true, false):
		_spinners.append([n, Vector3.UP, 0.6])
	_apply_progress(false)
	_apply_attack(false)
	await get_tree().create_timer(0.6).timeout
	ui.show_title("Aetherhold", "Der Kranz der Tore", 3.5)


func _process(delta: float) -> void:
	for s in _spinners:
		(s[0] as Node3D).rotate(s[1], s[2] * delta)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") and focus and not busy:
		focus.interact(self)
	elif event.is_action_pressed("unlock_next") and not busy:
		_unlock_next()
	elif event.is_action_pressed("toggle_attack") and not busy:
		attack_mode = not attack_mode
		_apply_attack(true)
		ui.toast("Akt 3: Der Leerenriss öffnet sich!" if attack_mode else "Das Siegel hält wieder.")


func set_focus(node: Node) -> void:
	focus = node
	ui.set_prompt(node.get_prompt())


func clear_focus(node: Node) -> void:
	if focus == node:
		focus = null
		ui.set_prompt("")


func _unlock_next() -> void:
	for id in ORDER:
		if id not in unlocked:
			unlocked.append(id)
			anchors[id].set_unlocked(true, true)
			_update_gate()
			ui.toast("%s befreit! Der Strahl zum Shard leuchtet." % anchors[id].display_name)
			if focus:
				ui.set_prompt(focus.get_prompt())
			return
	unlocked = ["ashen"]
	_apply_progress(false)
	ui.toast("Fortschritt zurückgesetzt: nur die Ashen Frontier ist frei.")


func _apply_progress(animated: bool) -> void:
	for id in anchors:
		anchors[id].set_unlocked(id in unlocked, animated)
	_update_gate()


func _update_gate() -> void:
	var colors := {}
	for id in anchors:
		colors[id] = anchors[id].shard_color
	gate.set_state(unlocked, colors, attack_mode)


func _apply_attack(animated: bool) -> void:
	var t := 1.0 if attack_mode else 0.0
	for n in get_tree().get_nodes_in_group("calm_only"):
		n.visible = not attack_mode
	for n in get_tree().get_nodes_in_group("attack_only"):
		n.visible = attack_mode
	var fog: Color = Color(0.55, 0.22, 0.5) if attack_mode else _calm["fog"]
	var sun_c: Color = Color(1.0, 0.45, 0.75) if attack_mode else _calm["sun"]
	var amb: Color = Color(0.5, 0.25, 0.55) if attack_mode else _calm["ambient"]
	if _attack_tw:
		_attack_tw.kill()
	if animated:
		_attack_tw = create_tween().set_parallel(true)
		_attack_tw.tween_method(func(v: float): _sky_mat.set_shader_parameter("attack", v), float(_sky_mat.get_shader_parameter("attack")), t, 2.5)
		_attack_tw.tween_property(env, "fog_light_color", fog, 2.5)
		_attack_tw.tween_property(env, "ambient_light_color", amb, 2.5)
		_attack_tw.tween_property(sun, "light_color", sun_c, 2.5)
	else:
		_sky_mat.set_shader_parameter("attack", t)
		env.fog_light_color = fog
		env.ambient_light_color = amb
		sun.light_color = sun_c
	_update_gate()


func travel(anchor: Node3D) -> void:
	busy = true
	player.frozen = true
	ui.set_prompt("")
	var start := player.global_position
	var tw := create_tween().set_parallel(true)
	tw.tween_property(player, "global_position", start + Vector3(0, 16, 0), 1.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_property(ui.fade, "color:a", 1.0, 1.3).set_delay(0.5)
	await tw.finished
	if anchor.target_scene != "" and ResourceLoader.exists(anchor.target_scene):
		get_tree().change_scene_to_file(anchor.target_scene)
		return
	ui.show_title(anchor.display_name, "Hier lädt später das Gebiet.\nIm Prototyp geht es zurück nach Aetherhold.", 1.6)
	await get_tree().create_timer(2.6).timeout
	player.global_position = anchor.get_return_point()
	player.velocity = Vector3.ZERO
	var tw2 := create_tween()
	tw2.tween_property(ui.fade, "color:a", 0.0, 1.2)
	await tw2.finished
	player.frozen = false
	busy = false
	if focus:
		ui.set_prompt(focus.get_prompt())
