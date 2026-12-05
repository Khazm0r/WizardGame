extends RefCounted
## Stimmung „Mondnacht im Aether“ für Aetherhold.
## Wird von aetherhold_main.gd vor dem Start angewendet. Die Szene selbst bleibt unverändert:
## Wer die alte helle Goldene Stunde zurück will, nimmt einfach den Aufruf in aetherhold_main.gd raus.
##  - Himmel: tiefes Indigo, violett glühender Horizont, Mond statt Sonne, viele Sterne, Nebelband
##  - Licht: kühles Mondlicht, wenig Umgebungslicht, damit Runen, Portale und Strahlen leuchten
##  - Nebel: violetter Dunst mit Volumen, Lichter der Anker streuen darin
##  - Oberflächen: feine Steinstruktur (Normal- und Rauheitsrauschen), damit nichts glatt wie Plastik wirkt

static var _normal_tex: NoiseTexture2D
static var _rough_tex: NoiseTexture2D
static var _detail_tex: NoiseTexture2D


static func apply(root: Node3D) -> void:
	_environment(root)
	_lights(root)
	_clouds(root)
	_floor(root)
	_surfaces(root)
	_trees(root)   # nach _surfaces: die Bäume haben eigene Rinden-Texturen


## Die klobigen Lavendelbäume werden zu Aetherweiden: echte Baummodelle mit Rinde und Laub
## aus dem Nature-Kit, das Laub violett gefärbt und leicht glimmend. Beet und Kollision bleiben.
const TREE_DIR := "res://Game/Stylized Nature MegaKit[Standard]/glTF/"
const TREE_MODELS := ["TwistedTree_1.gltf", "TwistedTree_3.gltf", "TwistedTree_5.gltf", "TwistedTree_2.gltf", "TwistedTree_4.gltf"]
const TREE_HEIGHT := 8.5   ## Zielhöhe in Metern

static var _leaf_mats := {}


static func _trees(root: Node3D) -> void:
	var gardens := root.get_node_or_null("Gardens")
	if gardens == null:
		return
	var i := 0
	for t in gardens.get_children():
		var old := t.get_node_or_null("Model") as Node3D
		if old == null:
			continue
		var packed := load(TREE_DIR + TREE_MODELS[i % TREE_MODELS.size()]) as PackedScene
		i += 1
		if packed == null:
			continue
		old.visible = false
		var tree := packed.instantiate() as Node3D
		tree.name = "Aetherweide"
		t.add_child(tree)
		tree.position = old.position
		tree.rotation.y = i * 1.7
		var box := _bounds(tree)
		var s := TREE_HEIGHT / maxf(box.size.y, 0.1)
		tree.scale = Vector3.ONE * s
		for mi in tree.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			for k in m.mesh.get_surface_count():
				var mat := m.get_active_material(k) as StandardMaterial3D
				if mat and mat.albedo_texture and mat.albedo_texture.resource_path.get_file().begins_with("Leaves"):
					m.set_surface_override_material(k, _leaf_mat(mat))
		# sanftes violettes Licht in der Krone
		var glow := OmniLight3D.new()
		glow.light_color = Color(0.7, 0.45, 1.0)
		glow.light_energy = 0.8
		glow.omni_range = 7.0
		glow.light_volumetric_fog_energy = 1.2
		t.add_child(glow)
		glow.position = Vector3(0, TREE_HEIGHT * 0.7, 0)


static func _leaf_mat(src: StandardMaterial3D) -> StandardMaterial3D:
	var key := src.get_instance_id()
	if _leaf_mats.has(key):
		return _leaf_mats[key]
	var m := src.duplicate() as StandardMaterial3D
	m.albedo_color = Color(0.74, 0.62, 1.0)
	m.emission_enabled = true
	m.emission = Color(0.42, 0.2, 0.75)
	m.emission_energy_multiplier = 0.35
	_leaf_mats[key] = m
	return m


static func _bounds(n: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var b: AABB = m.transform * m.get_aabb()   # Modelle aus dem Kit sind flach aufgebaut
		box = b if first else box.merge(b)
		first = false
	return box


static func _environment(root: Node3D) -> void:
	var env: Environment = root.get_node("WorldEnvironment").environment
	var sky := env.sky.sky_material as ShaderMaterial
	sky.set_shader_parameter("top_color", Color(0.008, 0.01, 0.04))
	sky.set_shader_parameter("mid_color", Color(0.04, 0.04, 0.13))
	sky.set_shader_parameter("horizon_color", Color(0.26, 0.13, 0.38))
	sky.set_shader_parameter("below_color", Color(0.07, 0.05, 0.15))
	sky.set_shader_parameter("sun_color", Color(0.55, 0.65, 0.9))
	sky.set_shader_parameter("sun_size", 0.022)
	sky.set_shader_parameter("cloud_lit", Color(0.3, 0.28, 0.52))
	sky.set_shader_parameter("cloud_shade", Color(0.06, 0.05, 0.14))
	sky.set_shader_parameter("star_start", 0.04)
	sky.set_shader_parameter("star_amount", 1.4)
	sky.set_shader_parameter("nebula", 1.0)
	env.ambient_light_color = Color(0.24, 0.23, 0.4)
	env.ambient_light_sky_contribution = 0.35
	env.ambient_light_energy = 0.55
	env.tonemap_exposure = 1.05
	env.glow_intensity = 1.0
	env.glow_strength = 1.1
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 1.0
	env.fog_light_color = Color(0.14, 0.1, 0.28)
	env.fog_light_energy = 1.0
	env.fog_sun_scatter = 0.15
	env.fog_density = 0.0032
	env.fog_aerial_perspective = 0.45
	env.fog_sky_affect = 0.25
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.006
	env.volumetric_fog_albedo = Color(0.55, 0.5, 0.85)
	env.volumetric_fog_emission = Color(0.03, 0.02, 0.07)
	env.volumetric_fog_emission_energy = 1.0
	env.volumetric_fog_length = 90.0
	env.volumetric_fog_anisotropy = 0.4
	env.volumetric_fog_sky_affect = 0.0
	env.adjustment_saturation = 1.05
	env.adjustment_contrast = 1.08


static func _lights(root: Node3D) -> void:
	var moon := root.get_node("Sun") as DirectionalLight3D
	moon.light_color = Color(0.72, 0.78, 1.0)
	moon.light_energy = 0.8
	moon.light_volumetric_fog_energy = 0.6
	var fill := root.get_node("FillLight") as DirectionalLight3D
	fill.light_color = Color(0.55, 0.4, 0.95)
	fill.light_energy = 0.18
	# Punktlichter (Anker, Laternen, Kristalle) etwas kräftiger und weiter, sie tragen jetzt die Szene
	for l in root.find_children("*", "OmniLight3D", true, false):
		var o := l as OmniLight3D
		o.light_energy *= 1.2
		o.omni_range *= 1.25
		o.light_volumetric_fog_energy = 1.5


static func _clouds(root: Node3D) -> void:
	for n in ["CloudSea0", "CloudSea1"]:
		var m := root.get_node_or_null(n) as MeshInstance3D
		if m and m.material_override is ShaderMaterial:
			var sm := m.material_override as ShaderMaterial
			sm.set_shader_parameter("lit_color", Color(0.3, 0.27, 0.52))
			sm.set_shader_parameter("shade_color", Color(0.05, 0.04, 0.12))


## Boden: etwas kühlerer Marmor, die Fugen glimmen wie Aether-Runen.
static func _floor(root: Node3D) -> void:
	for m in root.find_children("*", "MeshInstance3D", true, false):
		var sm := (m as MeshInstance3D).material_override as ShaderMaterial
		if sm == null:
			sm = (m as MeshInstance3D).get_active_material(0) as ShaderMaterial
		if sm and sm.shader and sm.shader.resource_path.ends_with("floor.gdshader"):
			sm.set_shader_parameter("base_a", Color(0.82, 0.81, 0.9))
			sm.set_shader_parameter("base_b", Color(0.66, 0.64, 0.76))
			sm.set_shader_parameter("line_color", Color(0.75, 0.62, 0.38))
			sm.set_shader_parameter("line_glow", Color(0.45, 0.7, 1.0))
			sm.set_shader_parameter("line_glow_energy", 0.45)


## Alle undurchsichtigen, nicht leuchtenden Oberflächen bekommen feine Struktur.
## Leuchtende Teile (Runen, Kristalle, Fenster) werden heller, damit sie in der Nacht strahlen.
static func _surfaces(root: Node3D) -> void:
	_make_textures()
	var done := {}
	for g in root.find_children("*", "MeshInstance3D", true, false):
		var mi := g as MeshInstance3D
		if mi.mesh == null or mi.is_in_group("player") or _in_player(mi):
			continue
		if mi.material_override != null:
			# in Godot gebaute Teile (Platz, Treppen, Balkon …) haben ein eigenes Material
			var om := mi.material_override as StandardMaterial3D
			if om:
				var k := om.get_instance_id()
				if not done.has(k):
					done[k] = _upgrade(om)
				mi.material_override = done[k]
			continue
		for s in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(s) as StandardMaterial3D
			if mat == null:
				continue
			var key := mat.get_instance_id()
			if not done.has(key):
				done[key] = _upgrade(mat)
			mi.set_surface_override_material(s, done[key])


static func _in_player(n: Node) -> bool:
	var p := n.get_parent()
	while p:
		if p is CharacterBody3D:
			return true
		p = p.get_parent()
	return false


static func _upgrade(src: StandardMaterial3D) -> StandardMaterial3D:
	var m := src.duplicate() as StandardMaterial3D
	if m.emission_enabled:
		m.emission_energy_multiplier *= 1.8
		return m
	# Metall (Gold) bleibt glatt und glänzend, nur Stein bekommt Struktur
	if m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or m.metallic > 0.5:
		return m
	m.normal_enabled = true
	m.normal_texture = _normal_tex
	m.normal_scale = 0.55
	m.roughness_texture = _rough_tex
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.roughness = clampf(m.roughness + 0.25, 0.3, 1.0)
	m.detail_enabled = true
	m.detail_albedo = _detail_tex
	m.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.35, 0.35, 0.35)
	m.uv2_triplanar = true
	m.uv2_world_triplanar = true
	m.uv2_scale = Vector3(0.18, 0.18, 0.18)
	m.detail_uv_layer = BaseMaterial3D.DETAIL_UV_2
	return m


static func _make_textures() -> void:
	if _normal_tex:
		return
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 0.02
	n.fractal_octaves = 5
	_normal_tex = NoiseTexture2D.new()
	_normal_tex.width = 512
	_normal_tex.height = 512
	_normal_tex.seamless = true
	_normal_tex.as_normal_map = true
	_normal_tex.bump_strength = 6.0
	_normal_tex.noise = n
	var r := FastNoiseLite.new()
	r.frequency = 0.035
	r.fractal_octaves = 3
	_rough_tex = NoiseTexture2D.new()
	_rough_tex.width = 256
	_rough_tex.height = 256
	_rough_tex.seamless = true
	_rough_tex.noise = r
	# großflächige Farbwolken wie im Marmor: Multiplikation zwischen 0,8 und 1,0
	var d := FastNoiseLite.new()
	d.noise_type = FastNoiseLite.TYPE_CELLULAR
	d.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	d.frequency = 0.012
	d.fractal_type = FastNoiseLite.FRACTAL_FBM
	d.fractal_octaves = 3
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.9, 0.89, 0.94))
	ramp.set_color(1, Color(1, 1, 1))
	_detail_tex = NoiseTexture2D.new()
	_detail_tex.width = 512
	_detail_tex.height = 512
	_detail_tex.seamless = true
	_detail_tex.noise = d
	_detail_tex.color_ramp = ramp
