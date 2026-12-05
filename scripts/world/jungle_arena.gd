class_name JungleArena
extends Node3D
## Urwald der vier Lichtungen – begehbare Welt für Gebiet 1 (nach docs/urwald_konzept.png).
##
##  * Mitte: große, ebene Wiese (hier steht der Boss, hier liegt im Kampf der Zauberkreis)
##  * Süden: Eingangsweg mit dem Runen-Wegstein
##  * Westen: Steinkreis hinter dem Bach, über den eine Steinbrücke führt
##  * Nordwesten: uralter Baum mit Wurzelhöhle
##  * Osten: Lichtung der Riesenpilze mit Felshöhle
##  * Norden: überwuchertes Ruinentor
##  * ringsum dichter Urwald aus knorrigen Bäumen
##
## Alles ist über "world_seed" reproduzierbar. Mit backdrop = true dient dieselbe Welt
## als Kulisse der Kampfszene (siehe install_battle_backdrop).

const NATURE := "res://Game/Stylized Nature MegaKit[Standard]/glTF/"
const VILLAGE := "res://Game/Medieval Village MegaKit[Standard]/Medieval Village MegaKit[Standard]/glTF/"
const OWN := "res://assets/props/"
const WATER_SHADER := "res://shaders/jungle_water.gdshader"

## Orte (x, z) – Norden ist −Z, Osten +X
const STONE_C := Vector2(-25.0, 1.0)      ## Mitte des Steinkreises
const MUSH_C := Vector2(23.0, -3.0)       ## Mitte der Pilzlichtung
const TREE_C := Vector2(-20.5, -15.5)     ## Lichtung vor dem uralten Baum
const TREE_POS := Vector2(-27.5, -22.0)   ## Stamm des uralten Baums
const RUIN_C := Vector2(0.0, -36.0)       ## Ruinentor
const CAVE_POS := Vector2(31.0, -5.5)     ## Felshöhle an der Pilzlichtung
const WAYSTONE := Vector2(5.8, 25.5)
const BRIDGE := Vector2(-16.5, 2.0)
const START := Vector2(2.6, 46.0)

const GN := 201          ## Raster für Abstandsfelder (1 m, −100 … +100)
const GH := 100.0
const GMAX := 12.0

@export var world_seed := 21
@export var arena_radius := 8.0          ## bis hier ist die Wiese exakt eben (Höhe 0)
@export var meadow_radius := 14.5        ## bis hier offene Wiese
@export var terrain_size := 180.0
@export var terrain_resolution := 240
## Kulisse für die Kampfszene: nur was die Kampfkamera sehen kann, keine Kollision.
@export var backdrop := false
## Kampfkamera – der Blick von hier auf die Wiesenmitte bleibt frei.
@export var view_from := Vector3(7.0, 3.9, 9.8)

## Gelände wird nur einmal berechnet und dann wiederverwendet (Welt <-> Kampf wechseln oft).
static var _terrain_cache := {}    # Schlüssel -> {"mesh": Mesh, "shape": Shape3D}

var noise := FastNoiseLite.new()
var patch := FastNoiseLite.new()
var rng := RandomNumberGenerator.new()
## Runde Hindernisse für die Kollision: x, z, Radius
var obstacles: Array[Vector3] = []

var _scenes := {}
var _batches := {}                 # Schlüssel -> Array[Transform3D] für MultiMesh
var _batch_cfg := {}               # Schlüssel -> {path, shadow, mat}
var _blockers: Array[Vector3] = [] # x, z, Radius großer Objekte
var _trunks: Array[Vector3] = []   # x, z, Größe der Bäume (für Unterholz)
var _paths: Array[PackedVector2Array] = []
var _stream := PackedVector2Array()
var _pd := PackedFloat32Array()    # Abstand zum nächsten Weg
var _sd := PackedFloat32Array()    # Abstand zur Bachmitte
var _clearings: Array = []         # [Mitte, Radius, Höhe]
var _cam := Vector2.ZERO
var _view_dir := Vector2.UP
var _rock_mat: Material
var _leaf_mat: Material            # grünes Laub (die knorrigen Bäume wären sonst rot)


func _ready() -> void:
	rng.seed = world_seed
	noise.seed = world_seed
	noise.frequency = 0.02
	noise.fractal_octaves = 3
	patch.seed = world_seed + 11
	patch.frequency = 0.09
	_cam = Vector2(view_from.x, view_from.z)
	_view_dir = -_cam.normalized() if _cam.length() > 0.1 else Vector2.UP

	var tree: Node3D = _scene(_nat("CommonTree_1")).instantiate()
	for mi: MeshInstance3D in tree.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			if mi.mesh.surface_get_material(i).resource_name.begins_with("Leaves"):
				_leaf_mat = mi.mesh.surface_get_material(i)
	tree.free()

	_build_layout()
	_build_terrain()
	_build_water()
	_build_entry()
	_build_stone_circle()
	_build_bridge()
	_build_mushroom_clearing()
	_build_great_tree()
	_build_ruin()
	_build_stream_rocks()
	_build_boulders()
	_build_forest()
	_build_meadow()
	_flush_batches()


# ================================================================ Schnittstelle

## 0 = Steinkreis, 1 = Pilzlichtung, 2 = Lichtung am uralten Baum, 3 = Boss in der Wiesenmitte
func foe_spot(i: int) -> Vector3:
	var p: Vector2 = [STONE_C, MUSH_C, TREE_C, Vector2.ZERO][clampi(i, 0, 3)]
	return Vector3(p.x, height_at(p.x, p.y), p.y)


## Punkt, auf den der Gegner schaut: dorthin, wo die Spielfigur herkommt.
func foe_look_at(i: int) -> Vector3:
	var p: Vector2 = [STONE_C + Vector2(8.0, 0.6), MUSH_C + Vector2(-8.0, 1.2),
		TREE_C + Vector2(-3.0, 6.5), Vector2(0.0, 12.0)][clampi(i, 0, 3)]
	return Vector3(p.x, height_at(p.x, p.y), p.y)


## Start am Eingangsweg im Süden, Blick zur Wiese.
func player_start() -> Dictionary:
	var d := Vector2(3.6, 38.0) - START
	return {"pos": Vector3(START.x, height_at(START.x, START.y), START.y), "yaw": atan2(d.x, d.y)}


## Wege als Linienzüge (x, z) – für die Minimap.
func map_paths() -> Array[PackedVector2Array]:
	return _paths


## Ersetzt in der Kampfszene die Waldlichtung (NatureArena) durch die Urwaldwiese.
## Tut nichts, wenn gerade nicht im Urwald (Gebiet 1) gekämpft wird.
## Aufruf: in main.gd als erste Zeile von _ready() (oder schon in _enter_tree()).
static func install_battle_backdrop(main: Node3D) -> void:
	if Expedition.level != 1:
		return
	var index := -1
	var old := main.get_node_or_null("NatureArena")
	if old != null:
		index = old.get_index()
		main.remove_child(old)
		old.queue_free()
	var jungle := JungleArena.new()
	jungle.name = "JungleArena"
	jungle.backdrop = true
	var cam := main.get_node_or_null("Camera3D") as Camera3D
	if cam != null:
		jungle.view_from = cam.position
	main.add_child(jungle)
	if index >= 0:
		main.move_child(jungle, index)
	# Stimmung wie in der Urwaldwelt: grünlicher Dunst, etwas mehr Leuchten
	var we := main.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if we != null and we.environment != null:
		var env := we.environment.duplicate() as Environment
		tune_environment(env)
		we.environment = env


## Nebel und Leuchten des Urwalds (Welt und Kampfkulisse benutzen dieselben Werte).
static func tune_environment(env: Environment) -> void:
	env.fog_light_color = Color(0.62, 0.8, 0.74)
	env.fog_density = 0.0045
	env.fog_sky_affect = 0.35
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.15
	env.ambient_light_energy = 0.6


# ================================================================ Grundriss

func _n01(n: FastNoiseLite, x: float, z: float) -> float:
	return n.get_noise_2d(x, z) * 0.5 + 0.5


## Glättet Stützpunkte zu einem Linienzug (Catmull-Rom), etwa alle "step" Meter ein Punkt.
func _smooth(ctrl: Array, step: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var n := ctrl.size()
	for i in n - 1:
		var a: Vector2 = ctrl[i]
		var b: Vector2 = ctrl[i + 1]
		var pre: Vector2 = ctrl[maxi(i - 1, 0)]
		var post: Vector2 = ctrl[mini(i + 2, n - 1)]
		var segs := maxi(1, ceili(a.distance_to(b) / step))
		for k in segs:
			pts.append(a.cubic_interpolate(b, pre, post, float(k) / segs))
	pts.append(ctrl[n - 1])
	return pts


func _ring(center: Vector2, rx: float, rz: float, count: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in count + 1:
		var a := TAU * i / count
		pts.append(center + Vector2(cos(a) * rx, sin(a) * rz))
	return pts


func _build_layout() -> void:
	_clearings = [
		[STONE_C, 7.0, 0.0],
		[MUSH_C, 8.5, 0.25],
		[TREE_C, 6.0, 0.15],
		[RUIN_C, 8.0, 1.3],
	]
	# Wege: Eingang von Süden, Rundweg um die Wiese, Abzweige zu den Lichtungen
	_paths = [
		_smooth([Vector2(3.0, 62.0), START, Vector2(4.4, 36.0), Vector2(2.6, 27.0), Vector2(0.6, 19.0), Vector2(0.0, 12.6)], 1.5),
		_ring(Vector2.ZERO, 13.4, 12.6, 56),
		_smooth([Vector2(-13.3, 1.2), BRIDGE, Vector2(-20.0, 1.6)], 1.5),
		_ring(STONE_C, 5.4, 5.2, 28),
		_smooth([Vector2(13.3, -1.0), Vector2(16.0, -1.8), Vector2(18.2, -2.2)], 1.5),
		_ring(MUSH_C, 5.2, 4.6, 28),
		_smooth([Vector2(27.6, -4.2), CAVE_POS + Vector2(-1.5, 0.3)], 1.5),
		_smooth([Vector2(0.0, -12.6), Vector2(-1.2, -19.0), Vector2(0.9, -26.0), Vector2(0.0, -33.5)], 1.5),
		_smooth([Vector2(-25.5, -4.2), Vector2(-24.6, -9.0), Vector2(-22.0, -12.5), TREE_C + Vector2(-1.0, 1.0), TREE_POS + Vector2(4.2, 3.6)], 1.5),
	]
	# Bach: kommt aus dem Norden, fließt westlich an der Wiese vorbei nach Südwesten
	_stream = _smooth([Vector2(-7.0, -70.0), Vector2(-9.0, -50.0), Vector2(-11.5, -37.0), Vector2(-12.6, -27.0),
		Vector2(-13.2, -17.0), Vector2(-15.6, -8.0), BRIDGE, Vector2(-15.6, 11.0), Vector2(-17.0, 20.0),
		Vector2(-22.0, 29.0), Vector2(-30.0, 38.0), Vector2(-40.0, 50.0), Vector2(-52.0, 68.0)], 0.75)
	_pd = _distance_field(_paths, 9.0)
	_sd = _distance_field([_stream], GMAX)


## Abstandsfeld zu Linienzügen auf einem 1-m-Raster (alles weiter weg zählt als "cap").
func _distance_field(lines: Array, cap: float) -> PackedFloat32Array:
	var g := PackedFloat32Array()
	g.resize(GN * GN)
	g.fill(cap)
	var pad := int(ceil(cap))
	for line: PackedVector2Array in lines:
		for i in line.size() - 1:
			var a := line[i]
			var b := line[i + 1]
			var x0 := clampi(int(floor(minf(a.x, b.x) + GH)) - pad, 0, GN - 1)
			var x1 := clampi(int(ceil(maxf(a.x, b.x) + GH)) + pad, 0, GN - 1)
			var z0 := clampi(int(floor(minf(a.y, b.y) + GH)) - pad, 0, GN - 1)
			var z1 := clampi(int(ceil(maxf(a.y, b.y) + GH)) + pad, 0, GN - 1)
			for iz in range(z0, z1 + 1):
				for ix in range(x0, x1 + 1):
					var p := Vector2(ix - GH, iz - GH)
					var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))
					var idx := iz * GN + ix
					if d < g[idx]:
						g[idx] = d
	return g


func _field(g: PackedFloat32Array, p: Vector2) -> float:
	var fx := clampf(p.x + GH, 0.0, GN - 1.001)
	var fz := clampf(p.y + GH, 0.0, GN - 1.001)
	var ix := int(fx)
	var iz := int(fz)
	var tx := fx - ix
	var tz := fz - iz
	var i := iz * GN + ix
	return lerpf(lerpf(g[i], g[i + 1], tx), lerpf(g[i + GN], g[i + GN + 1], tx), tz)


func _path_dist(p: Vector2) -> float:
	return _field(_pd, p)


func _stream_dist(p: Vector2) -> float:
	return _field(_sd, p)


## Uferhöhe des Bachs: fällt in vier kleinen Stufen (Wasserfälle) von Nord nach Süd.
func _bank(z: float) -> float:
	return 1.7 - 0.8 * smoothstep(-33.0, -31.6, z) - 0.9 * smoothstep(-25.0, -23.6, z) \
		- 0.9 * smoothstep(17.0, 18.4, z) - 0.9 * smoothstep(30.0, 31.4, z)


# ================================================================ Gelände

func height_at(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var r := p.length()
	if r <= arena_radius:
		return 0.0   # die Wiesenmitte ist exakt eben (Zauberkreis!)
	# sanftes Relief, außen Hügel; der Eingangsweg läuft durch ein Tal
	var h := noise.get_noise_2d(x, z) * 1.1 * smoothstep(12.0, 26.0, r)
	var hills := smoothstep(38.0, 68.0, r) * (2.0 + 9.0 * _n01(noise, x + 300.0, z))
	hills *= 1.0 - 0.85 * (1.0 - smoothstep(4.0, 8.5, _path_dist(p)))
	h += hills
	h += 1.6 * exp(-p.distance_squared_to(TREE_POS) / 40.0)                 # Wurzelhügel
	h += 6.0 * exp(-p.distance_squared_to(Vector2(40.5, -8.0)) / 90.0)      # Felshang hinter der Höhle
	h += 4.5 * exp(-p.distance_squared_to(Vector2(32.0, -30.0)) / 160.0)    # Felsen im Nordosten
	h += 2.5 * exp(-p.distance_squared_to(Vector2(0.0, -47.0)) / 120.0)     # Anhöhe hinter dem Tor
	h += patch.get_noise_2d(x, z) * 0.12
	# Lichtungen sind eben
	for c: Array in _clearings:
		var cr: float = c[1]
		var w := 1.0 - smoothstep(cr * 0.55, cr * 1.15, p.distance_to(c[0]))
		if w > 0.0:
			h = lerpf(h, c[2], w)
	# Bach: Ufer auf Bachhöhe, in der Mitte das Bett
	var sd := _stream_dist(p)
	if sd < 9.0:
		h = lerpf(h, _bank(z), 1.0 - smoothstep(2.5, 9.0, sd))
		h -= 0.95 * (1.0 - smoothstep(0.7, 2.6, sd))
		# kleine Dämme an beiden Brückenenden, damit man ohne Stufe auf die Brücke kommt
		var ramp := minf(p.distance_to(BRIDGE + Vector2(3.95, 0.0)), p.distance_to(BRIDGE - Vector2(3.95, 0.0)))
		if ramp < 4.6:
			h += 0.62 * (1.0 - smoothstep(1.3, 4.6, ramp)) * smoothstep(1.7, 3.0, sd)
	return h * smoothstep(arena_radius + 0.3, meadow_radius, r)


func _dirt_at(p: Vector2) -> float:
	var d := _path_dist(p) + patch.get_noise_2d(p.x * 2.0, p.y * 2.0) * 0.45
	return 1.0 - smoothstep(0.85, 1.75, d)


## 0 = offen (Wiese, Lichtung, Weg, Bach), 1 = Wald
func _forest_at(p: Vector2) -> float:
	var f := smoothstep(meadow_radius + 1.0, meadow_radius + 7.0, p.length())
	for c: Array in _clearings:
		var cr: float = c[1]
		f *= smoothstep(cr * 0.85, cr * 1.3, p.distance_to(c[0]))
	f *= smoothstep(2.4, 5.0, _path_dist(p))
	f *= smoothstep(2.6, 4.6, _stream_dist(p))
	return f


func _color_at(p: Vector2) -> Color:
	var n := _n01(patch, p.x, p.y)
	var meadow := Color(0.38, 0.63, 0.2).lerp(Color(0.56, 0.73, 0.25), n)
	var forest_floor := Color(0.16, 0.34, 0.15).lerp(Color(0.24, 0.41, 0.17), n)
	var dirt := Color(0.63, 0.49, 0.33).lerp(Color(0.52, 0.41, 0.28), n)
	var c := meadow.lerp(forest_floor, _forest_at(p) * 0.85)
	c = c.lerp(dirt, _dirt_at(p) * 0.92)
	# Bachbett: nasser Kies, am Ufer dunkles Moos
	var sd := _stream_dist(p)
	if sd < 5.0:
		c = c.lerp(Color(0.2, 0.42, 0.18), (1.0 - smoothstep(2.4, 4.6, sd)) * 0.6)
		c = c.lerp(Color(0.45, 0.5, 0.42).lerp(Color(0.36, 0.44, 0.4), n), 1.0 - smoothstep(1.3, 2.3, sd))
	return c


func _terrain_key() -> String:
	return "%d_%d_%d" % [world_seed, terrain_resolution, int(terrain_size)]


## Kollision für den Boden (die Form wird wie das Netz zwischengespeichert).
func add_terrain_collision() -> void:
	var entry: Dictionary = _terrain_cache[_terrain_key()]
	if not entry.has("shape"):
		entry["shape"] = (entry["mesh"] as Mesh).create_trimesh_shape()
	var body := StaticBody3D.new()
	body.name = "Boden"
	var shape := CollisionShape3D.new()
	shape.shape = entry["shape"]
	body.add_child(shape)
	get_node("Terrain").add_child(body)


func _build_terrain() -> void:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 1.0
	var mi := MeshInstance3D.new()
	mi.name = "Terrain"
	mi.material_override = mat
	add_child(mi)
	var key := _terrain_key()
	if _terrain_cache.has(key):
		mi.mesh = _terrain_cache[key]["mesh"]
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := terrain_resolution
	var step := terrain_size / n
	var half := terrain_size * 0.5
	for iz in n + 1:
		for ix in n + 1:
			var x := -half + ix * step
			var z := -half + iz * step
			st.set_color(_color_at(Vector2(x, z)))
			st.add_vertex(Vector3(x, height_at(x, z), z))
	for iz in n:
		for ix in n:
			var i := iz * (n + 1) + ix
			st.add_index(i); st.add_index(i + 1); st.add_index(i + n + 1)
			st.add_index(i + 1); st.add_index(i + n + 2); st.add_index(i + n + 1)
	st.generate_normals()
	mi.mesh = st.commit()
	_terrain_cache[key] = {"mesh": mi.mesh}


## Wasserband entlang des Bachs; im Gefälle bekommt es Schaum (Vertexfarbe).
func _build_water() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half_w := 2.7
	var along := 0.0
	var rows := 0
	for i in _stream.size():
		var p := _stream[i]
		if i > 0:
			along += p.distance_to(_stream[i - 1])
		if p.length() > 84.0:
			continue
		var dir := (_stream[mini(i + 1, _stream.size() - 1)] - _stream[maxi(i - 1, 0)]).normalized()
		var side := dir.orthogonal()
		var y := _bank(p.y) - 0.4
		var fall := clampf(absf(_bank(p.y + 1.3) - _bank(p.y - 1.3)) * 1.5, 0.0, 1.0)
		for k in 5:
			var off := (k - 2) * half_w * 0.5
			var q := p + side * off
			st.set_color(Color(fall, 0, 0))
			st.set_uv(Vector2(off, along))
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(q.x, y, q.y))
		if rows > 0:
			var b := (rows - 1) * 5
			for k in 4:
				st.add_index(b + k); st.add_index(b + k + 5); st.add_index(b + k + 1)
				st.add_index(b + k + 1); st.add_index(b + k + 5); st.add_index(b + k + 6)
		rows += 1
	var mat := ShaderMaterial.new()
	mat.shader = load(WATER_SHADER)
	var mi := MeshInstance3D.new()
	mi.name = "Bach"
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


# ================================================================ Landmarken

## Eingangsweg: Wegstein auf kleinem Steinsockel, große bemooste Felsen, Farne, Leuchtpilze.
func _build_entry() -> void:
	var h := height_at(WAYSTONE.x, WAYSTONE.y)
	_place(_nat("RockPath_Round_Wide"), WAYSTONE, 1.25, 0.4, 0.0)
	for i in 9:
		var q := WAYSTONE + Vector2.from_angle(TAU * i / 9.0 + 0.2) * 1.55
		_queue("Pebble_Square_%d" % (i % 6 + 1), q, rng.randf_range(1.6, 2.4))
	_put(OWN + "waystone.glb", Vector3(WAYSTONE.x, h + 1.22, WAYSTONE.y), Vector3.ONE * 2.3, -0.5)
	_glow(Vector3(WAYSTONE.x - 0.5, h + 1.5, WAYSTONE.y + 1.0), Color(0.35, 1.0, 0.9), 1.6, 5.0)
	_blockers.append(Vector3(WAYSTONE.x, WAYSTONE.y, 3.0))
	obstacles.append(Vector3(WAYSTONE.x, WAYSTONE.y, 0.8))
	_flower_patch(WAYSTONE + Vector2(2.4, 1.4), "Flower_3_Group", 14, 1.2)
	_flower_patch(WAYSTONE + Vector2(-1.2, -2.6), "Flower_4_Group", 10, 1.0)
	# Vordergrund am Start: große Felsen links und rechts des Wegs
	for spot: Array in [[Vector2(-3.4, 43.5), 3.6, 0.4], [Vector2(8.4, 42.0), 3.0, 2.1], [Vector2(-5.4, 36.0), 2.2, 1.2],
			[Vector2(9.6, 33.5), 2.6, 4.0], [Vector2(-4.2, 28.5), 1.6, 5.2], [Vector2(-6.6, 46.5), 2.4, 3.0]]:
		var c: Vector2 = spot[0]
		var s: float = spot[1]
		_boulder(c, s, spot[2])
		_blockers.append(Vector3(c.x, c.y, s * 0.7))
		obstacles.append(Vector3(c.x, c.y, s * 0.42))
		for i in 4:
			var q := c + Vector2.from_angle(rng.randf() * TAU) * (s * 0.55 + rng.randf_range(0.2, 1.0))
			if _path_dist(q) > 1.8:
				_queue("Fern_1", q, rng.randf_range(0.35, 0.6))
		_cyan_cluster(c + Vector2.from_angle(rng.randf() * TAU) * (s * 0.6), 4)
		_flower_patch(c + Vector2.from_angle(rng.randf() * TAU) * (s * 0.7 + 0.8), "Flower_3_Group", 7, 0.8)
	_glow(Vector3(-4.6, height_at(-4.6, 42.0) + 0.6, 42.0), Color(0.3, 1.0, 0.95), 1.2, 4.5)


## Steinkreis: neun stehende Steine, Runen zur Mitte, einer ist umgestürzt.
func _build_stone_circle() -> void:
	var count := 9
	for i in count:
		var a := TAU * i / count + 0.35
		var p := STONE_C + Vector2.from_angle(a) * (3.9 + rng.randf_range(-0.2, 0.2))
		var s := rng.randf_range(1.7, 2.6)
		var tilt := rng.randf_range(-0.06, 0.06)
		var h := height_at(p.x, p.y)
		var yaw := atan2(STONE_C.x - p.x, STONE_C.y - p.y) + rng.randf_range(-0.3, 0.3)
		if i == 6:
			# umgestürzt
			var fallen := _put(OWN + "standing_stone.glb", Vector3(p.x, h + 0.3, p.y), Vector3.ONE * 2.0, yaw)
			if fallen != null:
				fallen.rotation.x = -1.35
		else:
			var stone := _put(OWN + "standing_stone.glb", Vector3(p.x, h + 0.5 * s - 0.12, p.y), Vector3(s * 0.9, s, s * 0.9), yaw)
			if stone != null:
				stone.rotation.z = tilt
		obstacles.append(Vector3(p.x, p.y, 0.5))
		for k in 2:
			_queue("Pebble_Round_%d" % (rng.randi() % 5 + 1), p + Vector2.from_angle(rng.randf() * TAU) * 0.9, rng.randf_range(1.2, 2.0))
	_blockers.append(Vector3(STONE_C.x, STONE_C.y, 6.5))
	# flache Steinplatten in der Mitte, Leuchtpilze und Blumen am Rand
	for i in 5:
		var q := STONE_C + Vector2.from_angle(TAU * i / 5.0) * 1.5
		_place(_nat("RockPath_Round_Small_%d" % (i % 3 + 1)), q, 0.9, rng.randf() * TAU, -0.03)
	_cyan_cluster(STONE_C + Vector2(-5.6, -3.8), 6)
	_cyan_cluster(STONE_C + Vector2(-4.4, 5.2), 5)
	_flower_patch(STONE_C + Vector2(3.0, 6.4), "Flower_3_Group", 12, 1.2)
	_flower_patch(STONE_C + Vector2(-6.6, 1.0), "Flower_4_Group", 12, 1.2)
	_glow(Vector3(STONE_C.x, 1.4, STONE_C.y), Color(0.45, 0.9, 1.0), 0.9, 7.0)


## Steinbrücke über den Bach – begehbar.
func _build_bridge() -> void:
	var s := 7.6
	var bridge := _put(OWN + "footbridge.glb", Vector3(BRIDGE.x, _bank(BRIDGE.y) + 0.25, BRIDGE.y), Vector3(s, s, s * 1.15), 0.0)
	_blockers.append(Vector3(BRIDGE.x, BRIDGE.y, 5.0))
	if bridge != null:
		bridge.name = "Bruecke"
		if not backdrop:
			for mi: MeshInstance3D in bridge.find_children("*", "MeshInstance3D", true, false):
				mi.create_trimesh_collision()
	for spot: Array in [[Vector2(-3.6, 2.6), 1.5], [Vector2(3.8, -2.4), 1.3], [Vector2(3.4, 2.8), 1.1], [Vector2(-3.9, -2.6), 1.0]]:
		var off: Vector2 = spot[0]
		_boulder(BRIDGE + off, spot[1], rng.randf() * TAU)
		_queue("Fern_1", BRIDGE + off * 1.25, rng.randf_range(0.3, 0.5))
	_flower_patch(BRIDGE + Vector2(5.0, 3.4), "Flower_3_Group", 10, 0.9)
	_cyan_cluster(BRIDGE + Vector2(-4.6, 3.6), 5)


## Pilzlichtung: Riesenpilze mit warmem Leuchten, dahinter die Felshöhle.
func _build_mushroom_clearing() -> void:
	var spots := [
		[Vector2(4.6, -6.4), 8.5], [Vector2(6.6, -5.0), 5.5], [Vector2(2.6, -7.4), 4.5],
		[Vector2(6.4, 5.2), 9.0], [Vector2(4.4, 6.8), 5.0], [Vector2(8.0, 3.6), 4.0],
		[Vector2(-3.4, -7.6), 6.5], [Vector2(-5.0, 6.6), 6.0], [Vector2(-2.6, 7.6), 3.5],
	]
	var mat := _mushroom_mat(Color(1.0, 0.52, 0.38), Color(1.0, 0.42, 0.16), 0.22)
	for spot: Array in spots:
		var off: Vector2 = spot[0]
		var p := MUSH_C + off
		var s: float = spot[1]
		var m := _place(_nat("Mushroom_Common"), p, s, rng.randf() * TAU, -0.01)
		if m != null:
			for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
				mi.material_override = mat
		if s > 5.0:
			obstacles.append(Vector3(p.x, p.y, 0.5))
		for k in 3:
			_queue("Mushroom_Common", p + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.8, 2.0), rng.randf_range(1.2, 2.4), "warm")
	_blockers.append(Vector3(MUSH_C.x, MUSH_C.y, 9.0))
	_glow(Vector3(MUSH_C.x + 5.4, height_at(MUSH_C.x + 5.4, MUSH_C.y - 5.8) + 2.2, MUSH_C.y - 5.8), Color(1.0, 0.62, 0.3), 2.6, 9.0)
	_glow(Vector3(MUSH_C.x + 6.0, height_at(MUSH_C.x + 6.0, MUSH_C.y + 5.0) + 2.4, MUSH_C.y + 5.0), Color(1.0, 0.62, 0.3), 2.6, 9.0)
	_glow(Vector3(MUSH_C.x - 4.0, height_at(MUSH_C.x - 4.0, MUSH_C.y) + 2.0, MUSH_C.y), Color(1.0, 0.66, 0.36), 1.2, 9.0)
	# Felshöhle im Hang
	_cave_mouth(CAVE_POS, Vector2(-1.0, 0.12).normalized(), 1.15)
	for spot: Array in [[Vector2(3.6, -5.5), 2.6, 1.0], [Vector2(4.0, 5.2), 2.3, 2.6], [Vector2(7.5, -1.0), 3.2, 4.1],
			[Vector2(1.0, -7.6), 1.5, 0.3], [Vector2(0.6, 7.0), 1.4, 5.0], [Vector2(8.0, -8.6), 2.4, 3.3], [Vector2(8.4, 7.4), 2.2, 0.9]]:
		var off: Vector2 = spot[0]
		var q := CAVE_POS + off
		var s: float = spot[1]
		_place(_nat("Rock_Medium_%d" % (rng.randi() % 3 + 1)), q, s, spot[2], -0.25)
		obstacles.append(Vector3(q.x, q.y, s * 1.1))
	_blockers.append(Vector3(CAVE_POS.x + 4.0, CAVE_POS.y, 9.0))
	obstacles.append(Vector3(CAVE_POS.x + 1.6, CAVE_POS.y, 2.6))
	_cyan_cluster(CAVE_POS + Vector2(-2.6, 3.6), 6)
	_cyan_cluster(CAVE_POS + Vector2(-2.2, -3.8), 5)
	for i in 8:
		_queue("Fern_1", CAVE_POS + Vector2(rng.randf_range(-3.5, 1.0), rng.randf_range(3.2, 6.5) * (1.0 if i % 2 == 0 else -1.0)), rng.randf_range(0.35, 0.6))


## Uralter Baum mit Wurzelhöhle, auf einem kleinen Hügel.
func _build_great_tree() -> void:
	_place(_nat("TwistedTree_2"), TREE_POS, 1.9, 2.3, -0.25)
	_blockers.append(Vector3(TREE_POS.x, TREE_POS.y, 8.0))
	_blockers.append(Vector3(TREE_C.x, TREE_C.y, 5.5))
	obstacles.append(Vector3(TREE_POS.x, TREE_POS.y, 2.6))
	var facing := (TREE_C - TREE_POS).normalized()
	_cave_mouth(TREE_POS + facing * 3.4, facing, 0.85)
	# Wurzeln: Felsen und bemooste Brocken rund um den Stamm
	for i in 9:
		var a := facing.angle() + 0.9 + i * 0.62
		var q := TREE_POS + Vector2.from_angle(a) * rng.randf_range(3.2, 4.6)
		_boulder(q, rng.randf_range(1.6, 2.8), rng.randf() * TAU)
		obstacles.append(Vector3(q.x, q.y, 0.9))
		_queue("Fern_1", q + Vector2.from_angle(a) * 1.6, rng.randf_range(0.35, 0.6))
	for i in 6:
		_queue("Mushroom_Laetiporus", TREE_POS + Vector2.from_angle(facing.angle() + rng.randf_range(-1.4, 1.4)) * rng.randf_range(2.6, 3.4), rng.randf_range(0.8, 1.3))
	_cyan_cluster(TREE_POS + facing * 4.6 + facing.orthogonal() * 2.6, 7)
	_cyan_cluster(TREE_POS + facing * 4.2 - facing.orthogonal() * 2.8, 6)
	_cyan_cluster(TREE_C + Vector2(4.0, -3.0), 5)
	var gp := TREE_POS + facing * 4.4
	_glow(Vector3(gp.x, height_at(gp.x, gp.y) + 1.0, gp.y), Color(0.3, 1.0, 0.9), 1.8, 7.0)
	_flower_patch(TREE_C + Vector2(3.4, 3.0), "Flower_3_Group", 12, 1.2)


## Dunkle Höhlenöffnung, eingefasst von Felsen. "facing" zeigt aus der Höhle heraus.
func _cave_mouth(at: Vector2, facing: Vector2, size: float) -> void:
	var h := height_at(at.x, at.y)
	var yaw := atan2(facing.x, facing.y)
	var side := facing.orthogonal()
	if not _culled(at):
		var hole := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 1.0
		sphere.height = 2.0
		hole.mesh = sphere
		var dark := StandardMaterial3D.new()
		dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		dark.albedo_color = Color(0.015, 0.02, 0.025)
		hole.material_override = dark
		hole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hole.scale = Vector3(2.1, 2.4, 1.0) * size
		hole.rotation.y = yaw
		var hp := at - facing * 0.85 * size
		hole.position = Vector3(hp.x, h + 0.1, hp.y)
		add_child(hole)
	for s: float in [-1.0, 1.0]:
		var q := at + side * s * 2.65 * size - facing * 0.5 * size
		_put(_nat("Rock_Medium_1" if s < 0.0 else "Rock_Medium_3"), Vector3(q.x, height_at(q.x, q.y) - 0.3, q.y),
			Vector3(0.62, 1.25, 0.8) * size, yaw + s * 0.5)
		obstacles.append(Vector3(q.x, q.y, 1.0 * size))
	var top := at - facing * 0.9 * size
	_put(_nat("Rock_Medium_2"), Vector3(top.x, h + 2.0 * size, top.y), Vector3(2.2, 0.95, 1.35) * size, yaw + 0.15)
	var back := at - facing * 3.3 * size
	_put(_nat("Rock_Medium_3"), Vector3(back.x, height_at(back.x, back.y) - 0.4, back.y), Vector3(2.1, 2.0, 1.8) * size, yaw + 1.2)
	obstacles.append(Vector3(at.x - facing.x * 1.6 * size, at.y - facing.y * 1.6 * size, 1.9 * size))
	_boulder(at + side * 3.3 * size + facing * 0.9 * size, 1.5 * size, yaw)
	_boulder(at - side * 3.4 * size + facing * 0.7 * size, 1.2 * size, yaw + 1.0)


## Ruinentor im Norden: Bogen, Mauerreste, Pfeiler und Stufen – halb überwuchert.
func _build_ruin() -> void:
	_blockers.append(Vector3(RUIN_C.x, RUIN_C.y, 9.5))
	_blockers.append(Vector3(RUIN_C.x, RUIN_C.y + 7.0, 5.0))
	var h := height_at(RUIN_C.x, RUIN_C.y)
	var root := Node3D.new()
	root.name = "Ruinentor"
	root.position = Vector3(RUIN_C.x, h, RUIN_C.y)
	add_child(root)
	var corner: Node3D = _scene(VILLAGE + "Corner_Exterior_Brick.gltf").instantiate()
	for mi: MeshInstance3D in corner.find_children("*", "MeshInstance3D", true, false):
		_rock_mat = mi.mesh.surface_get_material(0)
	corner.free()
	var piece := func(n: String, pos: Vector3, scl: Vector3, yaw := 0.0, tilt := 0.0) -> void:
		var inst: Node3D = _scene(VILLAGE + n + ".gltf").instantiate()
		inst.position = pos
		inst.scale = scl
		inst.rotation = Vector3(0.0, yaw, tilt)
		root.add_child(inst)
		_stonify(inst)
	# Tor: Mauer mit Rundbogen, steinerner Rahmen, dahinter Dunkelheit
	piece.call("Wall_UnevenBrick_Door_Round", Vector3(0, -0.2, 0), Vector3.ONE * 2.7)
	piece.call("DoorFrame_Round_Brick", Vector3(0, -0.2, 0.05), Vector3.ONE * 2.7)
	var dark := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(4.2, 6.9, 0.2)
	dark.mesh = box
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.albedo_color = Color(0.015, 0.02, 0.03)
	dark.material_override = dm
	dark.position = Vector3(0, 3.2, -0.55)
	root.add_child(dark)
	piece.call("Wall_UnevenBrick_Straight", Vector3(0, -0.2, -1.0), Vector3.ONE * 2.7, PI)
	# Mauerflügel (links höher, rechts eingestürzt) und Pfeiler
	piece.call("Wall_UnevenBrick_Straight", Vector3(-4.7, -0.3, 0), Vector3(2.0, 2.3, 2.0))
	piece.call("Wall_UnevenBrick_Window_Thin_Round", Vector3(4.7, -0.3, 0), Vector3(2.0, 1.7, 2.0))
	piece.call("Wall_UnevenBrick_Straight", Vector3(8.3, -0.5, 0.4), Vector3(1.7, 0.9, 2.0), -0.25)
	piece.call("Wall_UnevenBrick_Straight", Vector3(-8.4, -0.5, 0.5), Vector3(1.8, 1.3, 2.0), 0.3)
	for px: float in [-2.75, 2.75]:
		piece.call("Corner_ExteriorWide_Brick", Vector3(px, -0.2, 0.55), Vector3(2.0, 2.9, 2.0), PI * 0.25)
	piece.call("Prop_Chimney", Vector3(-6.9, -0.3, 0.8), Vector3(1.7, 3.0, 1.7), 0.1)
	piece.call("Prop_Chimney", Vector3(6.8, -0.3, 0.9), Vector3(1.5, 1.6, 1.5), -0.2)
	piece.call("Prop_Chimney", Vector3(-5.4, -0.3, 6.2), Vector3(1.2, 1.1, 1.2), 0.5, 0.08)
	piece.call("Prop_Chimney", Vector3(5.6, -0.3, 6.6), Vector3(1.2, 1.5, 1.2), 0.2)
	# Stufen und gepflasterter Vorplatz
	for k in 4:
		var sz := 5.4 + k * 1.15
		var sy := height_at(RUIN_C.x, RUIN_C.y + sz + 0.55) - h
		piece.call("Prop_ExteriorBorder_Straight1", Vector3(0.0, sy - 0.08, sz), Vector3(2.6 + k * 0.25, 2.4, 1.75))
	for ix in 3:
		for iz in 2:
			piece.call("Floor_UnevenBrick", Vector3((ix - 1) * 3.2, 0.03 + ix * 0.004, 1.9 + iz * 2.0), Vector3(1.6, 1.0, 1.0))
	# Trümmer
	for i in 14:
		var q := Vector2(rng.randf_range(-8.0, 8.0), rng.randf_range(1.5, 8.5))
		var bs := rng.randf_range(1.6, 3.2)
		var brot := rng.randf() * TAU
		var btilt := rng.randf_range(-0.4, 0.4)
		if absf(q.x) < 2.2:
			q.x += 3.0 * signf(q.x + 0.01)
		var wy := height_at(RUIN_C.x + q.x, RUIN_C.y + q.y) - h
		piece.call("Prop_Brick%d" % (i % 4 + 1), Vector3(q.x, wy + 0.15, q.y), Vector3.ONE * bs, brot, btilt)
	# Bewuchs: Ranken an den Mauern, Büsche und Farne am Fuß
	piece.call("Prop_Vine6", Vector3(-1.2, 8.0, 0.35), Vector3.ONE * 2.0)
	piece.call("Prop_Vine5", Vector3(3.2, 7.4, 0.35), Vector3.ONE * 2.0)
	piece.call("Prop_Vine1", Vector3(-4.8, 6.3, 0.3), Vector3.ONE * 2.2)
	piece.call("Prop_Vine2", Vector3(5.2, 4.6, 0.3), Vector3.ONE * 2.0)
	piece.call("Prop_Vine9", Vector3(-6.9, 8.6, 0.9), Vector3.ONE * 1.3)
	piece.call("Prop_Vine4", Vector3(6.9, 4.5, 1.5), Vector3.ONE * 1.8)
	for spot: Array in [[Vector2(-5.4, 1.8), 1.3], [Vector2(5.8, 1.9), 1.5], [Vector2(-9.6, 2.0), 1.6], [Vector2(9.6, 1.6), 1.4],
			[Vector2(-3.4, 1.4), 0.8], [Vector2(7.6, 3.4), 1.0]]:
		var off: Vector2 = spot[0]
		_place(_nat("Bush_Common_Flowers"), RUIN_C + off, spot[1], rng.randf() * TAU, -0.1)
	for i in 14:
		var q := RUIN_C + Vector2(rng.randf_range(-10.0, 10.0), rng.randf_range(0.9, 3.2))
		var fs := rng.randf_range(0.35, 0.65)
		if absf(q.x - RUIN_C.x) > 2.6:
			_queue("Fern_1", q, fs)
	_cyan_cluster(RUIN_C + Vector2(-3.6, 2.4), 5)
	_cyan_cluster(RUIN_C + Vector2(7.4, 5.6), 5)
	_flower_patch(RUIN_C + Vector2(5.0, 8.6), "Flower_3_Group", 12, 1.3)
	_flower_patch(RUIN_C + Vector2(-5.6, 9.0), "Flower_4_Group", 12, 1.3)
	# Kollision: Mauer samt Tor ist zu, Pfeiler stehen im Weg
	for ox in range(-10, 11, 2):
		obstacles.append(Vector3(RUIN_C.x + ox, RUIN_C.y - 0.2, 1.25))
	for o: Vector2 in [Vector2(-6.9, 0.8), Vector2(6.8, 0.9), Vector2(-5.4, 6.2), Vector2(5.6, 6.6)]:
		obstacles.append(Vector3(RUIN_C.x + o.x, RUIN_C.y + o.y, 1.0))


## Holz- und Putzflächen der Dorfbauteile durch Stein ersetzen (es ist eine Ruine).
func _stonify(node: Node3D) -> void:
	if _rock_mat == null:
		return
	for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i)
			if m != null and (m.resource_name.contains("Wood") or m.resource_name.contains("Plaster")):
				mi.set_surface_override_material(i, _rock_mat)


## Felsstufen an den vier Wasserfällen, bemooste Brocken und Kiesel am Ufer.
func _build_stream_rocks() -> void:
	var last_fall := -100.0
	var along := 0.0
	for i in range(1, _stream.size() - 1):
		var p := _stream[i]
		along += p.distance_to(_stream[i - 1])
		if p.length() > 62.0:
			continue
		var side := (_stream[i + 1] - _stream[i - 1]).normalized().orthogonal()
		var drop := absf(_bank(p.y + 0.6) - _bank(p.y - 0.6))
		if drop > 0.5 and along - last_fall > 6.0:
			last_fall = along
			# Wasserfall: Felsriegel quer durchs Bachbett, an den Seiten große Brocken
			var up := p - Vector2(0.0, 0.9)
			for k in 4:
				var off := (k - 1.5) * 1.15 + rng.randf_range(-0.2, 0.2)
				var q := up + side * off
				_put(_nat("Rock_Medium_%d" % (k % 3 + 1)), Vector3(q.x, _bank(up.y - 1.0) - 0.95, q.y),
					Vector3.ONE * rng.randf_range(0.42, 0.56), rng.randf() * TAU)
			for s: float in [-1.0, 1.0]:
				var q := p + side * s * 3.3
				_boulder(q, rng.randf_range(1.8, 2.6), rng.randf() * TAU)
				obstacles.append(Vector3(q.x, q.y, 0.9))
				_queue("Fern_1", q + side * s * 1.4, rng.randf_range(0.35, 0.55))
			continue
		if i % 5 == 0 and p.distance_to(BRIDGE) > 6.0:
			var s := 1.0 if rng.randf() < 0.5 else -1.0
			var roll := rng.randf()
			var q := p + side * s * rng.randf_range(2.1, 3.2)
			if roll < 0.4:
				_boulder(q, rng.randf_range(0.7, 1.7), rng.randf() * TAU)
			elif roll < 0.7:
				_queue("Fern_1", q + side * s * 0.6, rng.randf_range(0.3, 0.5))
			elif roll < 0.82:
				_cyan_cluster(q + side * s * 0.5, 4)
			for k in 2:
				_queue("Pebble_Round_%d" % (rng.randi() % 5 + 1), p + side * rng.randf_range(-1.9, 1.9), rng.randf_range(1.5, 2.6))


## Bemooste Felsbrocken: ein paar kleine Gruppen am Wiesenrand, viele im Wald.
func _build_boulders() -> void:
	var made := 0
	var tries := 0
	while made < 7 and tries < 300:
		tries += 1
		var c := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(9.6, 12.2)
		if _in_view(c, 2.2) or not _is_free(c, 3.5) or _path_dist(c) < 1.6:
			continue
		made += 1
		_blockers.append(Vector3(c.x, c.y, 1.5))
		_boulder(c, rng.randf_range(0.8, 1.25), rng.randf() * TAU)
		_boulder(c + Vector2.from_angle(rng.randf() * TAU) * 0.9, rng.randf_range(0.4, 0.6), rng.randf() * TAU)
		for k in 3:
			_queue("Pebble_Round_%d" % (rng.randi() % 5 + 1), c + _gauss2(0.9), rng.randf_range(1.2, 2.0))
		_flower_patch(c + _gauss2(0.6), "Flower_3_Single" if made % 2 == 0 else "Flower_4_Single", 6, 0.8)
	made = 0
	tries = 0
	while made < 34 and tries < 1500:
		tries += 1
		var c := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(15.5, 46.0)
		if not _is_free(c, 2.5) or _path_dist(c) < 2.2 or _stream_dist(c) < 3.0:
			continue
		var open := false
		for cl: Array in _clearings:
			var cr: float = cl[1]
			if c.distance_to(cl[0]) < cr * 0.8:
				open = true
		if open:
			continue
		made += 1
		var s := rng.randf_range(1.2, 3.0)
		_blockers.append(Vector3(c.x, c.y, s * 0.6))
		_boulder(c, s, rng.randf() * TAU)
		if s > 1.6:
			obstacles.append(Vector3(c.x, c.y, s * 0.4))
		if rng.randf() < 0.6:
			_boulder(c + Vector2.from_angle(rng.randf() * TAU) * s * 0.75, s * rng.randf_range(0.35, 0.55), rng.randf() * TAU)
		for k in 2:
			_queue("Fern_1", c + Vector2.from_angle(rng.randf() * TAU) * (s * 0.55 + 0.5), rng.randf_range(0.3, 0.55))
		if rng.randf() < 0.4:
			_cyan_cluster(c + Vector2.from_angle(rng.randf() * TAU) * (s * 0.6 + 0.3), 4)


# ================================================================ Wald

func _build_forest() -> void:
	var common := ["CommonTree_1", "CommonTree_2", "CommonTree_3", "CommonTree_4", "CommonTree_5"]
	var twisted := ["TwistedTree_1", "TwistedTree_2", "TwistedTree_3", "TwistedTree_4", "TwistedTree_5"]
	var placed := 0
	var tries := 0
	while placed < 400 and tries < 16000:
		tries += 1
		var r := sqrt(rng.randf_range(pow(meadow_radius + 1.0, 2), pow(66.0, 2)))
		var p := Vector2.from_angle(rng.randf() * TAU) * r
		var gnarled := rng.randf() < (0.5 if r < 40.0 else 0.3)
		var s := rng.randf_range(0.42, 0.72) if gnarled else rng.randf_range(1.0, 1.5)
		var rot := rng.randf() * TAU
		var pick := rng.randi() % 5
		if rng.randf() > _forest_at(p) * (0.7 if r < 36.0 else 1.0):
			continue
		# die Allee zum Ruinentor bleibt breit offen (das Tor soll von der Wiese aus zu sehen sein)
		if absf(p.x) < 5.5 and p.y < -12.0 and p.y > -36.0:
			continue
		if not _is_free(p, 4.2 if gnarled else 2.4):
			continue
		_place(_nat(twisted[pick] if gnarled else common[pick]), p, s, rot, -0.2)
		_blockers.append(Vector3(p.x, p.y, 1.6 if gnarled else 1.0))
		_trunks.append(Vector3(p.x, p.y, s * 1.6 if gnarled else s))
		obstacles.append(Vector3(p.x, p.y, 0.85 * s if gnarled else 0.42 * s))
		placed += 1

	# Unterholz: Farne, große Pflanzen, Büsche, Baumpilze und Leuchtpilze im Schatten der Stämme
	for t in _trunks:
		var tp := Vector2(t.x, t.y)
		if tp.length() > 50.0:
			continue
		for k in 2:
			var roll := rng.randf()
			var q := tp + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(1.3, 2.6)
			if _path_dist(q) < 1.8 or _stream_dist(q) < 2.4 or q.length() < meadow_radius - 1.0:
				continue
			if roll < 0.38:
				_queue("Fern_1", q, rng.randf_range(0.32, 0.62))
			elif roll < 0.52:
				_queue("Plant_1_Big", q, rng.randf_range(0.35, 0.6))
			elif roll < 0.72:
				_queue("Bush_Common", q, rng.randf_range(0.6, 1.1), "bush")
			elif roll < 0.8:
				_queue("Mushroom_Laetiporus", tp + (q - tp).normalized() * 0.75 * t.z, rng.randf_range(0.5, 0.9))
			elif roll < 0.92 and tp.length() < 42.0:
				_cyan_cluster(tp + (q - tp).normalized() * rng.randf_range(0.9, 1.4) * maxf(t.z, 0.8), rng.randi_range(3, 5))


# ================================================================ Wiese

func _build_meadow() -> void:
	var short_grass := ["Grass_Common_Short", "Grass_Wispy_Short"]
	var tall_grass := ["Grass_Common_Tall", "Grass_Wispy_Tall"]
	for i in 30000:
		var r := sqrt(rng.randf_range(pow(6.6, 2), pow(58.0, 2)))
		var p := Vector2.from_angle(rng.randf() * TAU) * r
		var roll := rng.randf()
		var pick := rng.randi() % 2
		var jitter := rng.randf_range(0.85, 1.2)
		var density := 1.0 - smoothstep(0.15, 0.5, _dirt_at(p))
		density *= lerpf(0.35, 1.0, smoothstep(0.3, 0.6, _n01(patch, p.x + 40.0, p.y)))   # fleckig
		var forest := _forest_at(p)
		density *= lerpf(1.0, 0.5, forest)                                              # im Waldschatten weniger
		density *= smoothstep(1.7, 2.6, _stream_dist(p))                                # nicht im Wasser
		if roll > density or (backdrop and p.distance_to(_cam) < 3.5):
			continue
		# auf der Wiese kurz, zum Wald hin höher; rund um den Zauberkreis ganz niedrig
		var far := maxf(forest, 0.3 * smoothstep(arena_radius + 1.0, meadow_radius + 6.0, r))
		var names := tall_grass if jitter * far > 0.8 else short_grass
		_queue(names[pick], p, lerpf(0.24, 0.55, far) * jitter)

	# Blumen- und Kleeflecken auf der offenen Wiese und an den Wegrändern
	var kinds := ["Flower_3_Group", "Flower_4_Group", "Flower_3_Single", "Flower_4_Single"]
	var made := 0
	var tries := 0
	while made < 26 and tries < 900:
		tries += 1
		var c := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(arena_radius + 1.5, 34.0)
		if _path_dist(c) < 1.9 or _stream_dist(c) < 2.6 or not _is_free(c, 1.5) or _forest_at(c) > 0.75:
			continue
		if made % 4 == 3:
			for i in 26:
				_queue(["Clover_1", "Clover_2"][i % 2], c + _gauss2(1.6), rng.randf_range(0.3, 0.45))
		else:
			_flower_patch(c, kinds[made % kinds.size()], rng.randi_range(12, 22), rng.randf_range(1.1, 1.9))
		made += 1
	# Kiesel an den Wegrändern
	for line: PackedVector2Array in _paths:
		for i in line.size():
			if rng.randf() < 0.45:
				var q := line[i] + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(1.2, 1.9)
				if q.length() > arena_radius + 1.0:
					_queue("Pebble_Round_%d" % (rng.randi() % 5 + 1), q, rng.randf_range(0.9, 1.6))


func _flower_patch(center: Vector2, kind: String, count: int, radius: float) -> void:
	for i in count:
		var q := center + _gauss2(radius)
		var s := rng.randf_range(0.3, 0.48)
		if _dirt_at(q) < 0.3 and _stream_dist(q) > 2.2 and q.length() > arena_radius + 0.5:
			_queue(kind, q, s, "purple" if kind.begins_with("Flower_3") else "")


## Grüppchen kleiner, türkis leuchtender Pilze.
func _cyan_cluster(center: Vector2, count: int) -> void:
	for i in count:
		var q := center + _gauss2(0.45)
		var s := rng.randf_range(0.7, 1.5)
		if q.length() > arena_radius + 1.0 and _stream_dist(q) > 1.9:
			_queue("Mushroom_Common", q, s, "cyan")


# ================================================================ Helfer

func _gauss2(sigma: float) -> Vector2:
	return Vector2(rng.randfn(0.0, sigma), rng.randfn(0.0, sigma))


func _nat(n: String) -> String:
	return NATURE + n + ".gltf"


## Liegt p im Sichtkorridor zwischen Kampfkamera und Wiesenmitte?
func _in_view(p: Vector2, margin: float) -> bool:
	var seg := Geometry2D.get_closest_point_to_segment(p, Vector2.ZERO, _cam * 1.5)
	return p.distance_to(seg) < margin


## Kulisse: was hinter der Kampfkamera liegt, wird gar nicht erst gebaut.
func _culled(p: Vector2) -> bool:
	return backdrop and (p - _cam).dot(_view_dir) < -2.0


func _is_free(p: Vector2, radius: float) -> bool:
	for b in _blockers:
		if Vector2(b.x, b.y).distance_to(p) < radius + b.z:
			return false
	return true


func _scene(path: String) -> PackedScene:
	if not _scenes.has(path):
		_scenes[path] = load(path)
	return _scenes[path]


## Stellt ein Modell auf den Boden (sink = wie tief es einsinkt, mal Größe).
func _place(path: String, p: Vector2, s: float, rot: float, sink := 0.0) -> Node3D:
	return _put(path, Vector3(p.x, height_at(p.x, p.y) + sink * s, p.y), Vector3.ONE * s, rot)


## Stellt ein Modell frei in den Raum. null, wenn es in der Kulisse nicht gebraucht wird.
func _put(path: String, pos: Vector3, scl: Vector3, rot: float) -> Node3D:
	if _culled(Vector2(pos.x, pos.z)):
		return null
	var inst: Node3D = _scene(path).instantiate()
	inst.position = pos
	inst.rotation.y = rot
	inst.scale = scl
	add_child(inst)
	if path.contains("TwistedTree"):
		for mi: MeshInstance3D in inst.find_children("*", "MeshInstance3D", true, false):
			for i in mi.mesh.get_surface_count():
				if mi.mesh.surface_get_material(i).resource_name.begins_with("Leaves"):
					mi.set_surface_override_material(i, _leaf_mat)
	return inst


## Bemooster Felsbrocken (eigenes Modell, 1 m breit, um seine Mitte zentriert) – gebündelt.
func _boulder(p: Vector2, s: float, yaw: float) -> void:
	var squash := rng.randf_range(0.9, 1.5)
	if _culled(p):
		return
	if not _batches.has("boulder"):
		_batches["boulder"] = []
		_batch_cfg["boulder"] = {"path": OWN + "boulder.glb", "shadow": true}
	var b := Basis(Vector3.UP, yaw).scaled(Vector3(s, s * squash, s))
	_batches["boulder"].append(Transform3D(b, Vector3(p.x, height_at(p.x, p.y) + 0.2 * s * squash - 0.1 * s, p.y)))


## Merkt eine kleine Pflanze/einen Kiesel für gebündeltes Rendern vor.
## kind: "" = normal, "cyan"/"warm" = leuchtende Pilze, "bush" = mit Schatten.
func _queue(n: String, p: Vector2, s: float, kind := "") -> void:
	var yaw := rng.randf() * TAU
	if _culled(p):
		return
	var key := n + "|" + kind
	if not _batches.has(key):
		_batches[key] = []
		var cfg := {"path": _nat(n), "shadow": kind == "bush"}
		if kind == "bush":
			cfg["mat"] = _leaf_mat
		elif kind == "purple":
			cfg["flowers"] = Color(0.62, 0.5, 1.35)
		elif kind == "cyan":
			cfg["mat"] = _mushroom_mat(Color(0.35, 0.95, 1.0), Color(0.1, 0.95, 1.0), 2.6)
		elif kind == "warm":
			cfg["mat"] = _mushroom_mat(Color(1.0, 0.55, 0.4), Color(1.0, 0.45, 0.18), 0.45)
		_batch_cfg[key] = cfg
	var b := Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s)
	_batches[key].append(Transform3D(b, Vector3(p.x, height_at(p.x, p.y) - 0.02, p.y)))


## Pilzmaterial mit Farbstich und Eigenleuchten.
func _mushroom_mat(tint: Color, glow: Color, energy: float) -> Material:
	var src: Node3D = _scene(_nat("Mushroom_Common")).instantiate()
	var mat: StandardMaterial3D = null
	for mi: MeshInstance3D in src.find_children("*", "MeshInstance3D", true, false):
		mat = (mi.mesh.surface_get_material(0) as StandardMaterial3D).duplicate()
	src.free()
	mat.albedo_color = tint
	mat.emission_enabled = true
	mat.emission = glow
	mat.emission_energy_multiplier = energy
	mat.emission_texture = mat.albedo_texture
	mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	return mat


## Kleines Stimmungslicht ohne Schatten (sparsam einsetzen).
func _glow(pos: Vector3, color: Color, energy: float, reach: float) -> void:
	if _culled(Vector2(pos.x, pos.z)):
		return
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.shadow_enabled = false
	light.light_specular = 0.2
	add_child(light)


func _flush_batches() -> void:
	for key: String in _batches:
		var transforms: Array = _batches[key]
		var cfg: Dictionary = _batch_cfg[key]
		var src: Node3D = _scene(cfg["path"]).instantiate()
		for mi: MeshInstance3D in src.find_children("*", "MeshInstance3D", true, false):
			var local := Transform3D.IDENTITY
			var node: Node = mi
			while node and node != src:
				if node is Node3D:
					local = (node as Node3D).transform * local
				node = node.get_parent()
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mi.mesh
			if cfg.has("flowers"):
				# Blüten umfärben (lila wie im Konzeptbild): Kopie des Netzes mit getöntem Blütenmaterial
				var mesh := mi.mesh.duplicate() as Mesh
				for si in mesh.get_surface_count():
					var fm := mesh.surface_get_material(si) as StandardMaterial3D
					if fm != null and fm.resource_name == "Flowers":
						fm = fm.duplicate()
						fm.albedo_color = cfg["flowers"]
						mesh.surface_set_material(si, fm)
				mm.mesh = mesh
			mm.instance_count = transforms.size()
			for i in transforms.size():
				mm.set_instance_transform(i, transforms[i] * local)
			var mmi := MultiMeshInstance3D.new()
			mmi.name = key.replace("|", "_")
			mmi.multimesh = mm
			if cfg.has("mat"):
				mmi.material_override = cfg["mat"]
			if not cfg["shadow"]:
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mmi)
		src.free()
