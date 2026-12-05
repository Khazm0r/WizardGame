extends Node3D
## Schmückt den Hub beim Start aus – mystisch statt möbliert:
## Kristall-Schreine mit Runenkreisen auf den Seiten- und Hinterplattformen,
## schwebende Kristallsplitter um den Brunnen, Kristall-Laternen am Hauptweg,
## kleine Gärten, Glühwürmchen, Irrlichter, Blütenblätter, Aether-Schleier am Brunnen.
##
## Pflanzen kommen aus dem Quaternius-Naturpaket, das auch die Kampf-Arena nutzt.
## Kristalle, Runen und Laternen sind im Stein-/Gold-/Kristall-Stil des Hubs gebaut.
## Positionen sind Weltkoordinaten (x, z), die Höhe wird automatisch auf den Boden gesetzt.

const NATURE := "res://Game/Stylized Nature MegaKit[Standard]/glTF/"
const PROPS := "res://Game/Fantasy Props MegaKit[Standard]/Exports/glTF/"

const MAT_STONE := preload("res://hub/materials/stone.tres")
const MAT_GOLD := preload("res://hub/materials/gold.tres")
const MOTE_SHADER := preload("res://hub/shaders/mote.gdshader")
const SPIN := preload("res://hub/scripts/spin.gd")
const FLOATER := preload("res://hub/scripts/floater.gd")

## Gleicher Wert = gleiche Anordnung bei jedem Start
@export var world_seed := 11
## Schalter, falls etwas zu viel wird oder Leistung kostet
@export var gardens := true
@export var schreine := true
@export var lamps := true
@export var effects := true

## Seitenplattformen (Gärten): Mitte, Radius innen/außen, Richtung zur Brücke (wird frei gelassen)
const GARDENS := [
	{"center": Vector2(-25.1, 14.5), "r_in": 4.0, "r_out": 5.7, "bridge": Vector2(-17.3, 10.0), "count": 18},
	{"center": Vector2(25.1, 14.5), "r_in": 4.0, "r_out": 5.7, "bridge": Vector2(17.3, 10.0), "count": 18},
	{"center": Vector2(-30.8, -14.4), "r_in": 3.2, "r_out": 4.5, "bridge": Vector2(-20.0, -8.0), "count": 8},
	{"center": Vector2(30.8, -14.4), "r_in": 3.2, "r_out": 4.5, "bridge": Vector2(20.0, -8.0), "count": 8},
]
const PLANTS := [
	["Flower_3_Group", 0.55, 0.8, 3],
	["Flower_4_Group", 0.45, 0.65, 3],
	["Bush_Common_Flowers", 0.7, 1.0, 2],
	["Grass_Wispy_Tall", 0.6, 0.9, 3],
	["Grass_Common_Short", 0.8, 1.2, 2],
	["Clover_2", 0.7, 1.0, 2],
	["Fern_1", 0.5, 0.7, 1],
	["Plant_1_Big", 0.45, 0.6, 1],
]

## Kristall-Schreine: Mitte (x, z), Runenkreis-Radius, Farbe, Größe des Kristalls
const SHRINES := [
	[Vector2(-25.1, 14.5), 3.4, "lila", 1.0],
	[Vector2(25.1, 14.5), 3.4, "blau", 1.0],
	[Vector2(-30.8, -14.4), 2.7, "blau", 0.75],
	[Vector2(30.8, -14.4), 2.7, "lila", 0.75],
]
## Kristall-Laternen: x, z, Farbe
const LAMPS := [
	[-5.4, 24.0, "blau"], [5.4, 24.0, "lila"], [-4.6, 34.0, "lila"], [4.6, 34.0, "blau"],
	[-4.6, 44.0, "blau"], [4.6, 44.0, "lila"], [-4.6, 54.0, "lila"], [4.6, 54.0, "blau"],
	# links und rechts der Shard-Tore
	[-24.0, -6.3, "blau"], [-24.0, 2.5, "blau"], [24.0, -6.3, "lila"], [24.0, 2.5, "lila"],
	# Turmbrücke
	[-4.2, -27.0, "weiss"], [4.2, -27.0, "weiss"],
]
const LAMP_COLORS := {
	"blau": [Color(0.55, 0.72, 1.0), Color(0.45, 0.65, 1.0)],
	"lila": [Color(0.78, 0.5, 1.0), Color(0.7, 0.4, 1.0)],
	"weiss": [Color(0.9, 0.93, 1.0), Color(0.85, 0.9, 1.0)],
}
## Lila Bäume (für fallende Blütenblätter)
const TREES := [Vector3(-29.4, 0, 12.9), Vector3(25.9, 0, 19.0)]

var _rng := RandomNumberGenerator.new()
var _cache := {}
var _exclude: Array[RID] = []


func _ready() -> void:
	_rng.seed = world_seed
	var player := get_parent().get_node_or_null("Spielfigur") as CollisionObject3D
	if player:
		_exclude.append(player.get_rid())
	# Bodenhöhe per Strahl – dafür muss die Physik einmal gelaufen sein
	await get_tree().physics_frame
	await get_tree().physics_frame
	if gardens:
		_build_gardens()
	if schreine:
		_build_shrines()
	if lamps:
		_build_lamps()
	if effects:
		_build_effects()


# ---------------------------------------------------------------- Gärten

func _build_gardens() -> void:
	var root := _group("Gaerten")
	var weights := 0
	for p in PLANTS:
		weights += p[3]
	for g: Dictionary in GARDENS:
		var c: Vector2 = g["center"]
		var to_bridge: Vector2 = (g["bridge"] - c).normalized()
		var placed := 0
		var tries := 0
		while placed < g["count"] and tries < g["count"] * 6:
			tries += 1
			var ang := _rng.randf() * TAU
			var dir := Vector2(cos(ang), sin(ang))
			if dir.dot(to_bridge) > 0.8:
				continue  # Weg zur Brücke frei lassen
			var r := sqrt(_rng.randf_range(g["r_in"] * g["r_in"], g["r_out"] * g["r_out"]))
			var xz := c + dir * r
			var pick := _rng.randi() % weights
			var plant: Array = PLANTS[0]
			for p in PLANTS:
				pick -= p[3]
				if pick < 0:
					plant = p
					break
			if _place(root, NATURE + plant[0] + ".gltf", xz, _rng.randf() * 360.0, _rng.randf_range(plant[1], plant[2])):
				placed += 1
	# kleine Blumeninseln vor den Obelisken der Plaza
	for i in 6:
		var a := deg_to_rad([0.0, 45.0, 135.0, 180.0, 250.0, 290.0][i])
		var base := Vector2(cos(a), sin(a)) * 15.6
		for k in 3:
			var off := Vector2(_rng.randf_range(-1.2, 1.2), _rng.randf_range(-1.2, 1.2))
			var plant: Array = PLANTS[[0, 1, 4][k]]
			_place(root, NATURE + plant[0] + ".gltf", base + off, _rng.randf() * 360.0, _rng.randf_range(plant[1], plant[2]) * 0.8)


# ---------------------------------------------------------------- Kristall-Schreine

func _build_shrines() -> void:
	var root := _group("Schreine")
	for sh: Array in SHRINES:
		var ground = _ground(sh[0])
		if ground == null:
			continue
		var cols: Array = LAMP_COLORS[sh[2]]
		var r: float = sh[1]
		var k: float = sh[3]
		# Runenkreis am Boden, dreht sich langsam
		var circle := _spinner(root, ground + Vector3(0, 0.04, 0), Vector3.UP, 7.0)
		_rune_circle(circle, r, cols[1])
		# drei Kristalle, die schwebend um den Sockel in der Mitte kreisen
		var orbit := _spinner(root, ground + Vector3(0, 2.3, 0), Vector3.UP, -14.0)
		orbit.name = "SchreinKristalle"
		var cm := _glow_mat(cols[0], cols[1], 1.6)
		for i in 3:
			var a := TAU * i / 3.0
			var c := Node3D.new()
			c.position = Vector3(cos(a), 0, sin(a)) * r * 0.82
			c.set_script(FLOATER)
			c.set("amplitude", 0.3)
			c.set("speed", 0.9)
			c.set("spin", 0.6)
			orbit.add_child(c)
			_mesh(c, _crystal_mesh(), cm, Vector3.ZERO).scale = Vector3(1.5, 1.8, 1.5) * k
			var halo := _spinner(c, Vector3.ZERO, Vector3.RIGHT, 45.0)
			_mesh(halo, _torus(0.42 * k, 0.48 * k), MAT_GOLD, Vector3.ZERO)
		_light(root, ground + Vector3(0, 2.4, 0), cols[1], 1.6, r * 3.0, false)
		# Aether steigt aus dem Kreis zum Kristall
		_motes(root, "SchreinAether", ground + Vector3(0, 0.3, 0), Vector3(r * 0.9, 0.1, r * 0.9), cols[0],
			34, 3.5, Vector3(0, 0.7, 0), 0.1, 0.2)
	# Kristallsplitter, die langsam um den Brunnen kreisen
	var orbit := _spinner(root, Vector3(0, 4.2, 0), Vector3.UP, 9.0)
	orbit.name = "BrunnenSplitter"
	for i in 8:
		var a := TAU * i / 8.0
		var shard := Node3D.new()
		shard.position = Vector3(cos(a) * 7.0, 0, sin(a) * 7.0)
		shard.set_script(FLOATER)
		shard.set("amplitude", 0.45)
		shard.set("speed", 0.7)
		shard.set("spin", 0.8)
		orbit.add_child(shard)
		var col: Color = LAMP_COLORS["blau" if i % 2 == 0 else "lila"][1]
		_mesh(shard, _crystal_mesh(), _glow_mat(col, col, 1.8), Vector3.ZERO).scale = Vector3.ONE * 1.2


## Leuchtender Runenkreis: zwei Ringe, ein Hexagramm und kleine Runenzeichen dazwischen
func _rune_circle(parent: Node3D, r: float, col: Color) -> void:
	var m := _glow_mat(col, col, 2.2)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color.a = 0.85
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for rr in [r, r * 0.8]:
		_mesh(parent, _torus(rr - 0.09, rr), m, Vector3.ZERO).scale = Vector3(1, 0.2, 1)
	# Hexagramm aus zwei Dreiecken
	var inner := r * 0.78
	for t in 2:
		for i in 3:
			var a0 := TAU * i / 3.0 + t * PI / 3.0
			var a1 := TAU * (i + 1) / 3.0 + t * PI / 3.0
			var p0 := Vector3(cos(a0), 0, sin(a0)) * inner
			var p1 := Vector3(cos(a1), 0, sin(a1)) * inner
			var bar := BoxMesh.new()
			bar.size = Vector3(p0.distance_to(p1), 0.02, 0.08)
			var mi := _mesh(parent, bar, m, (p0 + p1) * 0.5)
			mi.rotation.y = -atan2(p1.z - p0.z, p1.x - p0.x)
	# Runenzeichen zwischen den beiden Ringen
	for i in 12:
		var a := TAU * i / 12.0
		var g := BoxMesh.new()
		g.size = Vector3(0.08, 0.02, r * 0.12) if i % 3 else Vector3(r * 0.09, 0.02, r * 0.09)
		var mi := _mesh(parent, g, m, Vector3(cos(a), 0, sin(a)) * r * 0.9)
		mi.rotation.y = -a + (PI / 4.0 if i % 3 == 0 else 0.0)


func _spinner(parent: Node3D, pos: Vector3, axis: Vector3, dps: float) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.set_script(SPIN)
	n.set("axis", axis)
	n.set("degrees_per_second", dps)
	parent.add_child(n)
	return n


func _glow_mat(albedo: Color, emission: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = 0.15
	m.emission_enabled = true
	m.emission = emission
	m.emission_energy_multiplier = energy
	return m


# ---------------------------------------------------------------- Kristall-Laternen

func _build_lamps() -> void:
	var root := _group("Laternen")
	for l: Array in LAMPS:
		var ground = _ground(Vector2(l[0], l[1]))
		if ground == null:
			continue
		var cols: Array = LAMP_COLORS[l[2]]
		var lamp := Node3D.new()
		lamp.name = "Laterne"
		root.add_child(lamp)
		lamp.global_position = ground
		_mesh(lamp, _cyl(0.38, 0.45, 0.25), MAT_STONE, Vector3(0, 0.125, 0))
		_mesh(lamp, _cyl(0.14, 0.18, 2.4), MAT_STONE, Vector3(0, 1.45, 0))
		_mesh(lamp, _cyl(0.22, 0.22, 0.08), MAT_GOLD, Vector3(0, 0.28, 0))
		_mesh(lamp, _cyl(0.24, 0.16, 0.12), MAT_GOLD, Vector3(0, 2.66, 0))
		var cm := StandardMaterial3D.new()
		cm.albedo_color = cols[0]
		cm.roughness = 0.15
		cm.emission_enabled = true
		cm.emission = cols[1]
		cm.emission_energy_multiplier = 5.0
		var crystal := _mesh(lamp, _crystal_mesh(), cm, Vector3(0, 3.15, 0))
		crystal.set_script(preload("res://hub/scripts/spin.gd"))
		crystal.set("axis", Vector3.UP)
		crystal.set("degrees_per_second", 25.0)
		crystal.set_process(true)
		var ring := _mesh(lamp, _torus(0.34, 0.4), MAT_GOLD, Vector3(0, 3.15, 0))
		ring.rotation_degrees = Vector3(90, 0, 0)
		ring.set_script(preload("res://hub/scripts/spin.gd"))
		ring.set("axis", Vector3.RIGHT)
		ring.set("degrees_per_second", 40.0)
		ring.set_process(true)
		_light(lamp, lamp.global_position + Vector3(0, 3.2, 0), cols[1], 1.4, 8.0, false)


# ---------------------------------------------------------------- Effekte

func _build_effects() -> void:
	var root := _group("Effekte")
	# Glühwürmchen in den Gärten
	for g: Dictionary in GARDENS:
		var c: Vector2 = g["center"]
		var y := 0.0
		var hit = _ground(c + Vector2(g["r_in"] + 0.5, 0))
		if hit != null:
			y = hit.y
		_motes(root, "Gluehwuermchen", Vector3(c.x, y + 1.6, c.y), Vector3(g["r_out"], 1.2, g["r_out"]),
			Color(1.0, 0.85, 0.45), 26, 6.0, Vector3.ZERO, 0.09, 0.35)
	# Irrlichter, die langsam über die ganze Insel treiben
	_motes(root, "Irrlichter", Vector3(0, 3.5, 4.0), Vector3(30.0, 2.5, 26.0), Color(0.7, 0.8, 1.0), 70, 10.0,
		Vector3(0, 0.08, 0), 0.24, 0.5)
	# Aether-Schleier, der aus dem Brunnen aufsteigt
	_motes(root, "BrunnenAether", Vector3(0, 0.5, 0), Vector3(3.5, 0.3, 3.5), Color(0.55, 0.85, 1.0), 90, 7.0, Vector3(0, 1.2, 0), 0.18, 0.25)
	# Funken an den Shard-Toren – in der Farbe des Tors (wie in hub_main.gd: Wald blau, Urwald grün)
	var gate_colors := [Color(0.65, 0.8, 1.0), Color(0.4, 1.0, 0.68)]
	var gate_idx := 0
	for gate in get_parent().get_node("ShardTore").get_children():
		if gate is Node3D and gate.has_node("Portalflaeche"):
			_motes(root, "TorFunken", (gate as Node3D).to_global(Vector3(0, 4.9, 0)), Vector3(0.6, 3.2, 3.2),
				gate_colors[mini(gate_idx, gate_colors.size() - 1)], 60, 2.5, Vector3(0, 0.4, 0), 0.1, 0.6)
			gate_idx += 1
	# fallende Blütenblätter unter den lila Bäumen
	var petal_scene := _load(NATURE + "Petal_1.gltf")
	var petal_mesh: Mesh = null
	if petal_scene:
		var tmp := petal_scene.instantiate()
		var mis := tmp.find_children("*", "MeshInstance3D", true, false)
		if not mis.is_empty():
			petal_mesh = (mis[0] as MeshInstance3D).mesh
		tmp.free()
	for t: Vector3 in TREES:
		_petals(root, t + Vector3(0, 6.5, 0), petal_mesh)


# ---------------------------------------------------------------- Bausteine

func _group(n: String) -> Node3D:
	var g := Node3D.new()
	g.name = n
	add_child(g)
	return g


func _load(path: String) -> PackedScene:
	if _cache.has(path):
		return _cache[path]
	var ps: PackedScene = load(path) as PackedScene if ResourceLoader.exists(path) else null
	_cache[path] = ps
	return ps


## Höchster Boden unter (x, z) – oder null, wenn dort nichts ist.
func _ground(xz: Vector2):
	var q := PhysicsRayQueryParameters3D.create(Vector3(xz.x, 30, xz.y), Vector3(xz.x, -20, xz.y))
	q.exclude = _exclude
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or hit.normal.y < 0.8:
		return null
	return hit.position


func _place(parent: Node3D, path: String, xz: Vector2, rot_deg: float, s: float, y_off := 0.0) -> Node3D:
	var ps := _load(path)
	if ps == null:
		return null
	var ground = _ground(xz)
	if ground == null:
		return null
	var n: Node3D = ps.instantiate()
	parent.add_child(n)
	n.global_position = ground + Vector3(0, y_off, 0)
	n.rotation_degrees.y = rot_deg
	n.scale = Vector3.ONE * s
	return n


func _light(parent: Node3D, pos: Vector3, col: Color, energy: float, rng: float, flicker: bool) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	l.shadow_enabled = false
	parent.add_child(l)
	l.global_position = pos
	if flicker:
		var tw := l.create_tween().set_loops()
		var t := _rng.randf_range(0.18, 0.3)
		tw.tween_property(l, "light_energy", energy * 1.25, t).set_trans(Tween.TRANS_SINE)
		tw.tween_property(l, "light_energy", energy * 0.8, t * 1.3).set_trans(Tween.TRANS_SINE)
	return l


func _mesh(parent: Node3D, m: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	parent.add_child(mi)
	mi.position = pos
	return mi


func _cyl(top: float, bottom: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = 12
	return c


func _torus(inner: float, outer: float) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = inner
	t.outer_radius = outer
	t.rings = 24
	t.ring_segments = 6
	return t


## Länglicher, sechskantiger Kristall (zwei Spitzen)
func _crystal_mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := Vector3(0, 0.55, 0)
	var bot := Vector3(0, -0.45, 0)
	var ring: Array[Vector3] = []
	for i in 6:
		var a := TAU * i / 6.0
		ring.append(Vector3(cos(a) * 0.2, 0.05, sin(a) * 0.2))
	for i in 6:
		var a := ring[i]
		var b := ring[(i + 1) % 6]
		st.add_vertex(top); st.add_vertex(b); st.add_vertex(a)
		st.add_vertex(bot); st.add_vertex(a); st.add_vertex(b)
	st.generate_normals()
	return st.commit()


## Leuchtpunkte (Glühwürmchen, Funken, Dampf)
func _motes(parent: Node3D, n: String, pos: Vector3, extents: Vector3, col: Color, amount: int,
		life: float, vel: Vector3, size: float, turbulence := 0.0) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = n
	p.amount = amount
	p.lifetime = life
	p.preprocess = life
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = extents
	pm.gravity = Vector3.ZERO
	pm.direction = vel.normalized() if vel.length() > 0.0 else Vector3.UP
	pm.spread = 25.0
	pm.initial_velocity_min = vel.length() * 0.6
	pm.initial_velocity_max = vel.length() * 1.2
	pm.scale_min = 0.6
	pm.scale_max = 1.3
	if turbulence > 0.0:
		pm.turbulence_enabled = true
		pm.turbulence_noise_strength = 1.0
		pm.turbulence_noise_scale = 3.0
		pm.turbulence_influence_min = turbulence * 0.5
		pm.turbulence_influence_max = turbulence
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.2, 0.75, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)])
	var ft := GradientTexture1D.new()
	ft.gradient = fade
	pm.color_ramp = ft
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var sm := ShaderMaterial.new()
	sm.shader = MOTE_SHADER
	sm.set_shader_parameter("color", col)
	sm.set_shader_parameter("intensity", 4.0)
	q.material = sm
	p.draw_pass_1 = q
	p.visibility_aabb = AABB(-extents - Vector3(4, 4, 4), extents * 2.0 + Vector3(8, 14, 8))
	parent.add_child(p)
	p.global_position = pos
	return p


## Blütenblätter, die langsam taumelnd aus der Baumkrone fallen
func _petals(parent: Node3D, pos: Vector3, petal: Mesh) -> void:
	var p := GPUParticles3D.new()
	p.name = "Bluetenblaetter"
	p.amount = 40
	p.lifetime = 9.0
	p.preprocess = 9.0
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 3.0
	pm.gravity = Vector3(0.25, -0.55, 0.1)
	pm.initial_velocity_min = 0.0
	pm.initial_velocity_max = 0.3
	pm.angular_velocity_min = -90.0
	pm.angular_velocity_max = 90.0
	pm.particle_flag_rotate_y = true
	pm.angle_min = 0.0
	pm.angle_max = 360.0
	pm.scale_min = 0.25
	pm.scale_max = 0.45
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 1.5
	pm.turbulence_influence_min = 0.05
	pm.turbulence_influence_max = 0.15
	p.process_material = pm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.82, 0.62, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(0.5, 0.3, 0.8)
	mat.emission_energy_multiplier = 0.6
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var m: Mesh = petal
	if m == null:
		var q := QuadMesh.new()
		q.size = Vector2(0.35, 0.25)
		m = q
	p.draw_pass_1 = m
	p.material_override = mat
	p.visibility_aabb = AABB(Vector3(-8, -10, -8), Vector3(16, 14, 16))
	parent.add_child(p)
	p.global_position = pos
