class_name FinisherFx
extends Node
## Inszenierung des Todesstoßes: Zeitlupe, Kamerafahrt zum Gegner, zwei Klingenhiebe
## in Gold und Blutrot, Bildblitz, Erschütterung und ein großer Schriftzug.
##
## strike() kehrt im Moment des Einschlags zurück – dann zeigt main.gd den Schaden.
## Der Ausklang (Zeit läuft wieder normal, Kamera fährt exakt zurück, Overlay blendet
## aus) läuft danach von selbst weiter; der Knoten räumt sich am Ende selbst weg.
## Alle Zeiten hier sind echte Sekunden (unabhängig von Engine.time_scale).

const GOLD := Color(1.0, 0.8, 0.35)
const CRIMSON := Color(0.9, 0.12, 0.08)
const SLASH_SHADER := preload("res://shaders/finisher_slash.gdshader")
const SLOWMO := 0.35      ## Zeitlupe beim Ausholen
const HITSTOP := 0.04     ## fast eingefroren im Moment des Treffers
const PUSH := 0.36        ## wie weit die Kamera auf den Gegner zufährt (Anteil der Strecke)
const TITLE := "TODESSTOSS!"

var push := 0.0           ## 0 = Kamera an ihrem Platz, 1 = ganz herangefahren
var shake := 0.0          ## Stärke der Erschütterung in Metern

var _cam: Camera3D
var _cam_home: Transform3D
var _cam_target: Transform3D
var _layer: CanvasLayer
var _vignette: ShaderMaterial
var _flash: ColorRect
var _bars: Array[ColorRect] = []
var _title: Label
var _blade: ColorRect
var _finished := false



## Spielt die Sequenz bis zum Einschlag ab (await-bar) und gibt den Effekt-Knoten zurück.
static func strike(host: Node3D, cam: Camera3D, attacker: Node3D, target: Node3D) -> FinisherFx:
	var fx := FinisherFx.new()
	host.add_child(fx)
	await fx._run(host, cam, attacker, target)
	return fx


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(_delta: float) -> void:
	if _finished or not is_instance_valid(_cam):
		return
	var t := _cam_home.interpolate_with(_cam_target, push)
	if shake > 0.001:
		t.origin += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * shake
	_cam.global_transform = t


func _exit_tree() -> void:
	_restore()   # falls die Szene mitten in der Sequenz wechselt


## Zeit und Kamera exakt zurücksetzen.
func _restore() -> void:
	if _finished:
		return
	_finished = true
	Engine.time_scale = 1.0
	if is_instance_valid(_cam):
		_cam.global_transform = _cam_home


func _tween() -> Tween:
	return create_tween().set_ignore_time_scale(true)


func _real_wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout


# ---------------------------------------------------------------- Ablauf

func _run(host: Node3D, cam: Camera3D, attacker: Node3D, target: Node3D) -> void:
	_cam = cam
	_cam_home = cam.global_transform
	var chest := target.global_position + Vector3.UP * _fit(target, 1.15)
	var eye := _cam_home.origin.lerp(chest, PUSH)
	_cam_target = Transform3D(Basis(), eye).looking_at(chest + Vector3.UP * 0.35, Vector3.UP)
	_cam_target.basis = _cam_target.basis.rotated(_cam_target.basis.z, 0.05)   # leicht schräg
	_build_overlay()

	# 1 · Ausholen: Zeitlupe, Kamera fährt heran, Bild wird dunkel und schmal
	Engine.time_scale = SLOWMO
	var tw := _tween().set_parallel()
	tw.tween_property(self, "push", 1.0, 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v: float) -> void: _vignette.set_shader_parameter("amount", v), 0.0, 1.0, 0.35)
	for i in _bars.size():
		var bar := _bars[i]
		var h := bar.size.y
		tw.tween_property(bar, "position:y", 0.0 if i == 0 else bar.position.y - h, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_charge(host, attacker, target)
	_show_title()

	# 2 · Zwei Klingenhiebe kreuzen sich am Gegner
	await _real_wait(0.5)
	_slash(host, chest, 0.55, 3.6)
	await _real_wait(0.14)
	_slash(host, chest + Vector3.UP * 0.1, -0.7, 3.2)
	await _real_wait(0.16)

	# 3 · Einschlag: Treffer-Stopp, Blitz, Erschütterung, Funkenregen
	Engine.time_scale = HITSTOP
	_flash.color.a = 0.85
	var ft := _tween()
	ft.tween_property(_flash, "color:a", 0.0, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	shake = 0.16
	_tween().tween_property(self, "shake", 0.0, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_impact(host, target)
	_aftermath()


func _aftermath() -> void:
	await _real_wait(0.13)
	if _finished:
		return
	# Zeit läuft wieder an
	_tween().tween_method(func(v: float) -> void:
		if not _finished:
			Engine.time_scale = v, HITSTOP, 1.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await _real_wait(0.4)
	if _finished:
		return
	# Kamera zurück, Overlay blendet aus
	var tw := _tween().set_parallel()
	tw.tween_property(self, "push", 0.0, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_method(func(v: float) -> void: _vignette.set_shader_parameter("amount", v), 1.0, 0.0, 0.5)
	tw.tween_property(_title, "modulate:a", 0.0, 0.45)
	tw.tween_property(_title, "scale", Vector2(1.15, 1.15), 0.45)
	tw.tween_property(_blade, "modulate:a", 0.0, 0.35)
	for i in _bars.size():
		var bar := _bars[i]
		tw.tween_property(bar, "position:y", -bar.size.y if i == 0 else bar.position.y + bar.size.y, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	await tw.finished
	_restore()
	queue_free()


# ---------------------------------------------------------------- 2D: Blitz, Vignette, Balken, Titel

func _build_overlay() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 40
	add_child(_layer)
	var vp := get_viewport().get_visible_rect().size

	var vig := ColorRect.new()
	vig.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
uniform float amount = 0.0;
void fragment() {
	float r = length((UV - 0.5) * vec2(1.5, 1.0));
	float v = smoothstep(0.32, 0.95, r);
	COLOR = vec4(mix(vec3(0.0), vec3(0.35, 0.02, 0.0), v), v * 0.85 * amount);
}"""
	_vignette = ShaderMaterial.new()
	_vignette.shader = sh
	vig.material = _vignette
	_layer.add_child(vig)

	var bar_h := vp.y * 0.085
	for i in 2:
		var bar := ColorRect.new()
		bar.color = Color(0.02, 0.0, 0.0)
		bar.size = Vector2(vp.x, bar_h)
		bar.position = Vector2(0, -bar_h if i == 0 else vp.y)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_layer.add_child(bar)
		_bars.append(bar)

	_flash = ColorRect.new()
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash.color = Color(1.0, 0.93, 0.75, 0.0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_flash)

	# Klingenlinie hinter dem Titel: glüht von der Mitte nach außen auf
	_blade = ColorRect.new()
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	grad.colors = PackedColorArray([Color(CRIMSON, 0.0), Color(1.0, 0.85, 0.5, 1.0), Color(CRIMSON, 0.0)])
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	var tex_rect := TextureRect.new()
	tex_rect.texture = gt
	tex_rect.stretch_mode = TextureRect.STRETCH_SCALE
	tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_blade.color = Color(0, 0, 0, 0)
	_blade.size = Vector2(vp.x * 0.62, 5)
	_blade.position = Vector2(vp.x * 0.19, vp.y * 0.2 + 52)
	_blade.pivot_offset = _blade.size * 0.5
	_blade.scale = Vector2(0.0, 1.0)
	_blade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_blade.add_child(tex_rect)
	_layer.add_child(_blade)

	_title = Label.new()
	_title.text = TITLE
	_title.add_theme_font_override("font", UiFonts.title())
	_title.add_theme_font_size_override("font_size", 92)
	_title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.55))
	_title.add_theme_color_override("font_outline_color", Color(0.35, 0.02, 0.0))
	_title.add_theme_constant_override("outline_size", 22)
	_title.add_theme_color_override("font_shadow_color", Color(1.0, 0.2, 0.05, 0.6))
	_title.add_theme_constant_override("shadow_outline_size", 40)
	_title.add_theme_constant_override("shadow_offset_x", 0)
	_title.add_theme_constant_override("shadow_offset_y", 0)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.size = Vector2(vp.x, 120)
	_title.position = Vector2(0, vp.y * 0.2 - 60)
	_title.pivot_offset = _title.size * 0.5
	_title.modulate.a = 0.0
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_title)


func _show_title() -> void:
	_title.scale = Vector2(2.6, 2.6)
	var tw := _tween().set_parallel()
	tw.tween_property(_title, "modulate:a", 1.0, 0.18).set_delay(0.12)
	tw.tween_property(_title, "scale", Vector2.ONE, 0.32).set_delay(0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_blade, "scale:x", 1.0, 0.35).set_delay(0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


# ---------------------------------------------------------------- 3D: Aufladen, Hiebe, Einschlag

func _glow(color: Color, energy := 3.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m


## Glut sammelt sich in der Hand des Spielers, ein Licht glimmt am Gegner auf.
func _charge(host: Node3D, attacker: Node3D, target: Node3D) -> void:
	var hand := attacker.global_position + Vector3.UP * 1.35 + attacker.global_basis.z * 0.6
	var p := CPUParticles3D.new()
	p.amount = 60
	p.lifetime = 0.5
	p.one_shot = true
	p.explosiveness = 0.2
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 1.0
	p.gravity = Vector3.ZERO
	p.radial_accel_min = -12.0
	p.radial_accel_max = -8.0
	var mesh := SphereMesh.new()
	mesh.radius = 0.04
	mesh.height = 0.08
	mesh.radial_segments = 6
	mesh.rings = 3
	mesh.material = _glow(GOLD, 4.0)
	p.mesh = mesh
	host.add_child(p)
	p.global_position = hand
	p.emitting = true
	get_tree().create_timer(1.5, true, false, true).timeout.connect(p.queue_free)

	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.35, 0.15)
	light.light_energy = 0.0
	light.omni_range = 5.0
	host.add_child(light)
	light.global_position = target.global_position + Vector3(0, 1.4, 0.8)
	var tw := _tween()
	tw.tween_property(light, "light_energy", 5.0, 0.8)
	tw.tween_property(light, "light_energy", 0.0, 0.8)
	tw.tween_callback(light.queue_free)


func _slash(host: Node3D, pos: Vector3, angle: float, size: float) -> void:
	var mi := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	mi.mesh = quad
	var mat := ShaderMaterial.new()
	mat.shader = SLASH_SHADER
	mat.set_shader_parameter("angle", angle)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(mi)
	mi.global_position = pos
	var tw := _tween()
	tw.tween_method(func(v: float) -> void: mat.set_shader_parameter("progress", v), 0.0, 1.0, 0.16).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_interval(0.25)
	tw.tween_method(func(v: float) -> void: mat.set_shader_parameter("fade", v), 1.0, 0.0, 0.45)
	tw.tween_callback(mi.queue_free)


func _impact(host: Node3D, target: Node3D) -> void:
	var at := target.global_position + Vector3.UP * _fit(target, 1.2)
	SpellVfx.burst(host, at, GOLD, 120)
	SpellVfx.burst(host, at, CRIMSON, 80)
	# Druckwelle am Boden
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.9
	torus.outer_radius = 1.0
	var mat := _glow(Color(1.0, 0.55, 0.2), 4.0)
	torus.material = mat
	ring.mesh = torus
	host.add_child(ring)
	ring.global_position = target.global_position + Vector3.UP * 0.08
	ring.scale = Vector3(0.3, 0.3, 0.3)
	var tw := _tween().set_parallel()
	tw.tween_property(ring, "scale", Vector3(3.2, 1.0, 3.2), 0.7).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.7)
	tw.chain().tween_callback(ring.queue_free)
	# heller Lichtschlag
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.75, 0.4)
	light.light_energy = 14.0
	light.omni_range = 9.0
	host.add_child(light)
	light.global_position = at + Vector3(0, 0.3, 0.6)
	var lt := _tween()
	lt.tween_property(light, "light_energy", 0.0, 0.6)
	lt.tween_callback(light.queue_free)


## Höhe für eine menschengroße Figur auf das Ziel umrechnen (Monster sind kleiner/größer).
static func _fit(target: Node3D, h: float) -> float:
	return (target as ModularCharacter).fit_height(h) if target is ModularCharacter else h
