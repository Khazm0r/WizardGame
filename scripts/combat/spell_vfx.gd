class_name SpellVfx
## Einfache, wiederverwendbare Zauber-Effekte. Die Farbe kommt von der Schule.


static func _glow(color: Color, energy := 3.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m


static func _spark_mesh(color: Color, radius := 0.05) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0
	s.radial_segments = 8
	s.rings = 4
	s.material = _glow(color)
	return s


static func _free_later(node: Node, seconds: float) -> void:
	node.get_tree().create_timer(seconds).timeout.connect(node.queue_free)


## Leuchtkugel fliegt im Bogen von "from" nach "to". Der zurückgegebene Tween
## endet beim Einschlag (await tween.finished).
static func projectile(parent: Node3D, from: Vector3, to: Vector3, color: Color, duration := 0.45) -> Tween:
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = from
	var ball := MeshInstance3D.new()
	ball.mesh = _spark_mesh(color.lightened(0.3), 0.17)
	root.add_child(ball)
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 3.0
	light.omni_range = 5.0
	root.add_child(light)
	var trail := CPUParticles3D.new()
	trail.amount = 48
	trail.lifetime = 0.45
	trail.local_coords = false
	trail.mesh = _spark_mesh(color, 0.06)
	trail.spread = 180.0
	trail.initial_velocity_min = 0.2
	trail.initial_velocity_max = 0.9
	trail.gravity = Vector3.ZERO
	trail.scale_amount_min = 0.4
	trail.scale_amount_max = 1.0
	root.add_child(trail)

	var tw := parent.create_tween()
	tw.tween_method(func(t: float) -> void:
		root.global_position = from.lerp(to, t) + Vector3.UP * sin(t * PI) * 0.7, 0.0, 1.0, duration)
	tw.finished.connect(func() -> void:
		burst(parent, to, color)
		root.queue_free())
	return tw


## Funkenexplosion beim Einschlag.
static func burst(parent: Node3D, pos: Vector3, color: Color, amount := 40) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = amount
	p.lifetime = 0.7
	p.mesh = _spark_mesh(color, 0.07)
	p.spread = 180.0
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 5.0
	p.gravity = Vector3(0, -7, 0)
	p.scale_amount_min = 0.3
	p.scale_amount_max = 1.0
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 6.0
	light.omni_range = 6.0
	p.add_child(light)
	parent.create_tween().tween_property(light, "light_energy", 0.0, 0.4)
	_free_later(p, 1.2)


## Leuchtring, der am Körper aufsteigt (Schild, Klinge).
static func ring(parent: Node3D, pos: Vector3, color: Color, rings := 1) -> void:
	for i in rings:
		var mesh := TorusMesh.new()
		mesh.inner_radius = 0.62
		mesh.outer_radius = 0.7
		var mat := _glow(color, 2.5)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mesh.material = mat
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		parent.add_child(mi)
		mi.global_position = pos + Vector3.UP * 0.1
		var tw := parent.create_tween().set_parallel()
		var delay := i * 0.18
		tw.tween_property(mi, "global_position:y", pos.y + 1.9, 0.9).set_delay(delay)
		tw.tween_property(mat, "albedo_color:a", 0.0, 0.9).set_delay(delay)
		_free_later(mi, 1.4)


## Aufsteigende Funken (Heilung).
static func rise(parent: Node3D, pos: Vector3, color: Color) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.3
	p.amount = 50
	p.lifetime = 1.2
	p.mesh = _spark_mesh(color, 0.06)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.6
	p.direction = Vector3.UP
	p.spread = 15.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 2.2
	p.gravity = Vector3(0, 0.5, 0)
	parent.add_child(p)
	p.global_position = pos + Vector3.UP * 0.4
	p.emitting = true
	_free_later(p, 2.0)


## Schwebender Text über einer Figur (Schadenszahlen usw.).
static func floating_text(parent: Node3D, pos: Vector3, text: String, color: Color, size := 120) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = UiFonts.title()
	l.font_size = size
	l.pixel_size = 0.004
	l.outline_size = 38
	l.modulate = color.lerp(Color.WHITE, 0.45)            # helle Füllung …
	l.outline_modulate = color.darkened(0.82)             # … mit dunklem, farbigem Rand
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = false
	l.render_priority = 20         # über allen Effekten zeichnen, auch der Rand
	l.outline_render_priority = 19
	parent.add_child(l)
	l.global_position = pos
	l.scale = Vector3.ONE * 0.5
	var tw := parent.create_tween().set_parallel()
	tw.tween_property(l, "scale", Vector3.ONE, 0.22).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_property(l, "global_position:y", pos.y + 0.9, 1.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(l, "modulate:a", 0.0, 0.45).set_delay(1.1)
	tw.tween_property(l, "outline_modulate:a", 0.0, 0.45).set_delay(1.1)
	_free_later(l, 1.7)


## Leuchtende, sanft schwebende Kugel (Platzhalter für beschworene Verbündete).
static func orb(parent: Node3D, color: Color) -> Node3D:
	var root := Node3D.new()
	parent.add_child(root)
	var ball := MeshInstance3D.new()
	ball.mesh = _spark_mesh(color.lightened(0.2), 0.22)
	root.add_child(ball)
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 2.0
	light.omni_range = 3.0
	root.add_child(light)
	var glow := CPUParticles3D.new()
	glow.amount = 24
	glow.lifetime = 0.8
	glow.mesh = _spark_mesh(color, 0.05)
	glow.spread = 180.0
	glow.initial_velocity_min = 0.1
	glow.initial_velocity_max = 0.4
	glow.gravity = Vector3(0, 0.6, 0)
	root.add_child(glow)
	var tw := ball.create_tween().set_loops()
	tw.tween_property(ball, "position:y", 0.15, 0.9).set_trans(Tween.TRANS_SINE)
	tw.tween_property(ball, "position:y", -0.15, 0.9).set_trans(Tween.TRANS_SINE)
	return root
