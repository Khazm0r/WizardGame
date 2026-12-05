class_name VikingArena
extends Node3D
## Hrimfjord – verschneites Wikingerdorf am Fjord (Gebiet 2), gebaut aus dem
## "Viking building KitBash"-Paket.
##
##  * Süden: Ankunft am Runenkreis (dorthin bringt der blaue Frost-Anker), ein Pass
##    zwischen verschneiten Hängen, Lager der Späher vor der Palisade
##  * Palisade mit Tor und zwei Wachgerüsten
##  * Dorf: Langhäuser links und rechts des Wegs, Dorfplatz mit Karren und Feuerkorb
##  * Osten: Kiesstrand am Fjord mit Langschiff, Ruderboot, Steg und Fischgestellen
##  * Norden: gepflasterter Platz vor der großen Jarlshalle (hier wartet der Boss,
##    hier liegt im Kampf der Zauberkreis)
##  * ringsum Berge mit Kiefern; jenseits des Fjords steile Gipfel
##
## Norden ist −Z, Osten +X. Mit backdrop = true dient dieselbe Welt als Kulisse
## der Kampfszene (siehe install_battle_backdrop).

const NATURE := "res://Game/Stylized Nature MegaKit[Standard]/glTF/"
const SNOW_OVERLAY := preload("res://viking/shaders/snow_overlay.gdshader")
const SNOW_TERRAIN := preload("res://viking/shaders/snow_terrain.gdshader")
const SNOW_ROCK := preload("res://viking/shaders/snow_rock.gdshader")
const WATER := preload("res://viking/shaders/fjord_water.gdshader")

const WATER_Y := -1.2
const START := Vector2(1.5, 50.0)
const GATE := Vector2(0.0, 33.0)
const SQUARE := Vector2(3.5, 20.0)      ## Dorfplatz
const BEACH := Vector2(24.5, 4.5)       ## Strand mit den Booten
const HALL := Vector2(0.0, -26.0)       ## Jarlshalle (Mitte des Hauses)
const SHORE_X := 30.0                    ## bis hierher kann man laufen (dahinter Wasser)

const GN := 261          ## Raster für Abstandsfelder (1 m, −130 … +130)
const GH := 130.0
const GMAX := 12.0

@export var world_seed := 41
@export var arena_radius := 8.5          ## Platz vor der Halle ist bis hier exakt eben (Höhe 0)
@export var terrain_size := 260.0
@export var terrain_resolution := 260
## Kulisse für die Kampfszene: keine Kollision, kein Sichtschutz vor der Kampfkamera.
@export var backdrop := false
## Kampfkamera – der Blick von hier auf die Platzmitte bleibt frei.
@export var view_from := Vector3(7.0, 3.9, 9.8)

## Gelände und Rauschbilder werden nur einmal berechnet (Welt <-> Kampf wechseln oft).
static var _terrain_cache := {}
static var _tex_cache := {}

var noise := FastNoiseLite.new()
var ridge := FastNoiseLite.new()
var patch := FastNoiseLite.new()
var rng := RandomNumberGenerator.new()
## Runde Hindernisse für die Kollision: x, z, Radius
var obstacles: Array[Vector3] = []
var _boxes: Array = []              ## [Transform3D, Vector3 Größe] für Häuser, Palisade …
var _blockers: Array[Vector3] = []  ## x, z, Radius – hier wächst nichts mehr
var _pads: Array = []               ## [Mitte, Radius, Höhe] – eingeebnete Flächen
var _paths: Array[PackedVector2Array] = []
var _pd := PackedFloat32Array()
var _cam := Vector2.ZERO
var _scenes := {}
var _overlay: ShaderMaterial
var _rock_mat: ShaderMaterial
var _pine_mats := {}
var _snow: GPUParticles3D


func _ready() -> void:
	rng.seed = world_seed
	noise.seed = world_seed
	noise.frequency = 0.018
	noise.fractal_octaves = 4
	ridge.seed = world_seed + 5
	ridge.frequency = 0.012
	ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	ridge.fractal_octaves = 5
	patch.seed = world_seed + 11
	patch.frequency = 0.08
	_cam = Vector2(view_from.x, view_from.z)

	_overlay = ShaderMaterial.new()
	_overlay.shader = SNOW_OVERLAY
	_overlay.set_shader_parameter("detail", _tex("detail"))
	_rock_mat = ShaderMaterial.new()
	_rock_mat.shader = SNOW_ROCK
	_rock_mat.set_shader_parameter("detail", _tex("detail"))
	_rock_mat.set_shader_parameter("detail_normal", _tex("detail_n"))

	if not backdrop:   # eigene Welt: Himmel, Nebel und Licht wie in der Kampfkulisse
		var we := get_parent().get_node_or_null("WorldEnvironment") as WorldEnvironment
		if we != null and we.environment != null:
			tune_environment(we.environment)
		var sun := get_parent().get_node_or_null("Sun") as DirectionalLight3D
		if sun != null:
			tune_sun(sun)

	_build_layout()
	_build_terrain()
	_build_water()
	_build_arrival()
	_build_scout_camp()
	_build_palisade()
	_build_village()
	_build_harbor()
	_build_hall()
	_build_rocks()
	_build_forest()
	_build_snowfall()


func _process(_delta: float) -> void:
	# Schneefall folgt der Kamera, damit es überall schneit
	var cam := get_viewport().get_camera_3d()
	if _snow and cam:
		_snow.global_position = cam.global_position + Vector3.UP * 9.0


# ================================================================ Schnittstelle

## 0 = Späher vor dem Tor, 1 = Dorfplatz, 2 = Strand, 3 = Boss vor der Halle
func foe_spot(i: int) -> Vector3:
	var p: Vector2 = [Vector2(-1.2, 38.5), SQUARE, BEACH, Vector2(0.0, -2.5)][clampi(i, 0, 3)]
	return Vector3(p.x, height_at(p.x, p.y), p.y)


## Punkt, auf den der Gegner schaut: dorthin, wo die Spielfigur herkommt.
func foe_look_at(i: int) -> Vector3:
	var p: Vector2 = [Vector2(0.0, 46.0), SQUARE + Vector2(-1.0, 8.0), BEACH + Vector2(-9.0, 5.0), Vector2(0.0, 8.0)][clampi(i, 0, 3)]
	return Vector3(p.x, height_at(p.x, p.y), p.y)


## Start am Runenkreis im Süden, Blick nach Norden zum Dorf.
func player_start() -> Dictionary:
	var d := Vector2(-1.0, 40.0) - START
	return {"pos": Vector3(START.x, height_at(START.x, START.y), START.y), "yaw": atan2(d.x, d.y)}


func map_paths() -> Array[PackedVector2Array]:
	return _paths


## Feste Kamerablicke für die Testbilder (--worldshot): Name -> [von, nach]
func test_views() -> Dictionary:
	return {
		"_arrival": [Vector3(6.0, 4.0, 60.0), Vector3(0.0, 2.0, 38.0)],
		"_gate": [Vector3(-8.0, 5.0, 46.0), Vector3(1.0, 2.5, 30.0)],
		"_village": [Vector3(-3.0, 6.5, 30.0), Vector3(2.0, 2.0, 8.0)],
		"_harbor": [Vector3(12.0, 5.0, 14.0), Vector3(34.0, 0.0, -2.0)],
		"_hall": [Vector3(6.0, 4.5, 14.0), Vector3(0.0, 5.0, -24.0)],
		"_fjord": [Vector3(26.0, 3.0, 22.0), Vector3(70.0, 8.0, -20.0)],
		"_over": [Vector3(-40.0, 55.0, 70.0), Vector3(5.0, 0.0, 5.0)],
		"_top": [Vector3(0.0, 120.0, 0.5), Vector3(0.0, 0.0, 0.0)],
	}


## Ersetzt in der Kampfszene die Waldlichtung (NatureArena) durch den Platz vor der Jarlshalle.
## Tut nichts, wenn gerade nicht im Hrimfjord (Gebiet 2) gekämpft wird.
static func install_battle_backdrop(main: Node3D) -> void:
	if Expedition.LEVELS[Expedition.level].get("arena", "") != "viking":
		return
	var index := -1
	var old := main.get_node_or_null("NatureArena")
	if old != null:
		index = old.get_index()
		main.remove_child(old)
		old.queue_free()
	var arena := VikingArena.new()
	arena.name = "VikingArena"
	arena.backdrop = true
	var cam := main.get_node_or_null("Camera3D") as Camera3D
	if cam != null:
		arena.view_from = cam.position
	main.add_child(arena)
	if index >= 0:
		main.move_child(arena, index)
	var we := main.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if we != null and we.environment != null:
		var env := we.environment.duplicate() as Environment
		tune_environment(env)
		we.environment = env
	var sun := main.get_node_or_null("Sun") as DirectionalLight3D
	if sun != null:
		tune_sun(sun)


## Stimmung: kalter, bedeckter Himmel, bläulicher Dunst, warme Feuer setzen Akzente.
static func tune_environment(env: Environment) -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.25, 0.31, 0.42)
	sky_mat.sky_horizon_color = Color(0.62, 0.67, 0.75)
	sky_mat.sky_curve = 0.12
	sky_mat.ground_bottom_color = Color(0.2, 0.22, 0.26)
	sky_mat.ground_horizon_color = Color(0.62, 0.67, 0.75)
	sky_mat.sun_angle_max = 12.0
	sky_mat.sun_curve = 0.3
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.75
	env.ambient_light_sky_contribution = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.ssao_enabled = true
	env.ssao_intensity = 1.6
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 1.1
	env.fog_enabled = true
	env.fog_light_color = Color(0.6, 0.66, 0.76)
	env.fog_density = 0.0068
	env.fog_sky_affect = 0.55
	env.fog_aerial_perspective = 0.25
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.88
	env.adjustment_contrast = 1.06


static func tune_sun(sun: DirectionalLight3D) -> void:
	sun.light_color = Color(0.78, 0.84, 1.0)
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-32.0, -145.0, 0.0)


# ================================================================ Grundriss

func _n01(n: FastNoiseLite, x: float, z: float) -> float:
	return n.get_noise_2d(x, z) * 0.5 + 0.5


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


## Häuser: Modell, Mitte, Blickrichtung (Grad; 0 = Tür nach Süden/+Z, 90 = nach Osten)
const HOUSES := [
	["bulding2", Vector2(-15.5, 22.0), 90.0],
	["bulding5", Vector2(16.5, 25.0), -90.0],
	["bulding4", Vector2(-14.5, 6.0), 90.0],
	["bulding7", Vector2(14.5, -1.0), -90.0],
	["bulding1", Vector2(-14.5, -6.5), 90.0],
	["bulding3", Vector2(-27.0, 14.0), 80.0],
	["bulding8", Vector2(-24.0, -15.0), 55.0],
	["bulding4", Vector2(18.0, -19.0), -60.0],
	["bulding7", Vector2(-28.5, 0.5), 95.0],
	["bulding8", Vector2(-4.5, 22.5), 100.0],
]


func _build_layout() -> void:
	_paths = [
		# Hauptweg: Runenkreis -> Tor -> Dorfplatz -> Platz vor der Halle
		_smooth([Vector2(2.5, 66.0), START, Vector2(-1.5, 41.0), GATE, Vector2(2.5, 25.0), SQUARE, Vector2(1.5, 13.0), Vector2(0.0, 8.0)], 1.0),
		# Abzweig zum Strand
		_smooth([Vector2(2.8, 16.5), Vector2(9.0, 13.0), Vector2(16.0, 9.5), Vector2(21.5, 6.5), BEACH + Vector2(1.5, -0.5)], 1.0),
		# Rundweg um den Platz zu den Häusern
		_smooth([Vector2(-8.0, 4.0), Vector2(-10.0, 0.0), Vector2(-9.5, -6.0)], 1.0),
		_smooth([Vector2(8.0, 3.0), Vector2(10.5, 0.0), Vector2(11.0, -2.0)], 1.0),
	]
	_pd = _distance_field(_paths, GMAX)
	_pads.append([Vector2.ZERO, arena_radius + 3.0, 0.0])
	_pads.append([HALL, 15.0, 0.0])
	_pads.append([START, 6.0, _raw_height(START.x, START.y)])
	for h: Array in HOUSES:
		var c: Vector2 = h[1]
		_pads.append([c, 7.5 if h[0] in ["bulding2", "bulding5", "bulding4"] else 5.5, _raw_height(c.x, c.y)])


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


func _path_dist(p: Vector2) -> float:
	var fx := clampf(p.x + GH, 0.0, GN - 1.001)
	var fz := clampf(p.y + GH, 0.0, GN - 1.001)
	var ix := int(fx)
	var iz := int(fz)
	var tx := fx - ix
	var tz := fz - iz
	var i := iz * GN + ix
	return lerpf(lerpf(_pd[i], _pd[i + 1], tx), lerpf(_pd[i + GN], _pd[i + GN + 1], tx), tz)


# ================================================================ Gelände

## Wie weit ist hier schon Fjord (0 = Land, 1 = offenes Wasser)?
func _sea(x: float, z: float) -> float:
	return smoothstep(SHORE_X - 4.0, SHORE_X + 7.0, x + noise.get_noise_2d(x * 0.7, z * 0.7) * 5.0)


## Gelände ohne eingeebnete Flächen
func _raw_height(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var r := p.length()
	var h := noise.get_noise_2d(x, z) * 1.3 * smoothstep(9.0, 28.0, r)
	# Berge ringsum (nicht im Fjord), mit Graten
	var mount := smoothstep(38.0, 92.0, r) * (5.0 + 38.0 * _n01(ridge, x, z))
	mount += smoothstep(55.0, 110.0, r) * 18.0
	var land := 1.0 - smoothstep(10.0, 40.0, x)   # nach Osten zum Fjord hin flacher
	mount *= land
	# Pass im Süden: der Weg läuft durch ein Tal
	mount *= 1.0 - 0.85 * (1.0 - smoothstep(5.0, 16.0, _path_dist(p)))
	h += mount
	# Fjord: Ufer fällt unter den Wasserspiegel
	var sea := _sea(x, z)
	h = lerpf(h, -6.0 - 4.0 * _n01(noise, x * 2.0, z), sea)
	# gegenüberliegendes Ufer: steile Gipfel
	h += smoothstep(88.0, 118.0, x) * (24.0 + 40.0 * _n01(ridge, x + 200.0, z))
	return h


func height_at(x: float, z: float) -> float:
	var p := Vector2(x, z)
	if p.length() <= arena_radius:
		return 0.0   # der Platz ist exakt eben (Zauberkreis!)
	var h := _raw_height(x, z)
	# Wege sind etwas eingesunken und glatter
	var pd := _path_dist(p)
	h -= 0.12 * (1.0 - smoothstep(0.8, 2.2, pd))
	for c: Array in _pads:
		var cr: float = c[1]
		var w := 1.0 - smoothstep(cr * 0.6, cr * 1.2, p.distance_to(c[0]))
		if w > 0.0:
			h = lerpf(h, c[2], w)
	h += patch.get_noise_2d(x * 2.0, z * 2.0) * 0.06
	return h * smoothstep(arena_radius, arena_radius + 2.5, p.length())


func _terrain_key() -> String:
	return "viking_%d_%d_%d" % [world_seed, terrain_resolution, int(terrain_size)]


## Rauschbilder für die Shader (einmal erzeugt, dann wiederverwendet)
func _tex(kind: String) -> Texture2D:
	if _tex_cache.has(kind):
		return _tex_cache[kind]
	var n := FastNoiseLite.new()
	n.seed = 77
	n.fractal_octaves = 5
	var t := NoiseTexture2D.new()
	t.width = 512
	t.height = 512
	t.seamless = true
	t.generate_mipmaps = true
	match kind:
		"detail":
			n.frequency = 0.02
		"detail_n":
			n.frequency = 0.03
			n.fractal_type = FastNoiseLite.FRACTAL_FBM
			t.as_normal_map = true
			t.bump_strength = 6.0
		"coarse":
			n.frequency = 0.008
			n.fractal_octaves = 3
		"wave":
			n.frequency = 0.04
			n.fractal_octaves = 3
			t.as_normal_map = true
			t.bump_strength = 2.5
		"wave2":
			n.seed = 91
			n.frequency = 0.07
			n.fractal_octaves = 2
			t.as_normal_map = true
			t.bump_strength = 1.5
		"floes":
			n.noise_type = FastNoiseLite.TYPE_CELLULAR
			n.frequency = 0.03
			n.fractal_octaves = 1
	t.noise = n
	_tex_cache[kind] = t
	return t


func _build_terrain() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = SNOW_TERRAIN
	mat.set_shader_parameter("detail", _tex("detail"))
	mat.set_shader_parameter("detail_normal", _tex("detail_n"))
	mat.set_shader_parameter("coarse", _tex("coarse"))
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
			var p := Vector2(x, z)
			var pd := _path_dist(p) + patch.get_noise_2d(x * 1.7, z * 1.7) * 0.5
			var path := 1.0 - smoothstep(0.9, 2.1, pd)
			var h := height_at(x, z)
			var shore := (1.0 - smoothstep(0.3, 1.6, h - WATER_Y)) * smoothstep(12.0, 24.0, x)
			var plaza := 1.0 - smoothstep(arena_radius - 0.6, arena_radius + 1.2, p.length() + patch.get_noise_2d(x * 3.0, z * 3.0) * 0.8)
			st.set_color(Color(path, shore, plaza))
			st.set_uv(Vector2(x, z))
			st.add_vertex(Vector3(x, h, z))
	for iz in n:
		for ix in n:
			var i := iz * (n + 1) + ix
			st.add_index(i); st.add_index(i + 1); st.add_index(i + n + 1)
			st.add_index(i + 1); st.add_index(i + n + 2); st.add_index(i + n + 1)
	st.generate_normals()
	st.generate_tangents()
	mi.mesh = st.commit()
	_terrain_cache[key] = {"mesh": mi.mesh}


## Boden, Häuser, Palisade und Hindernisse bekommen Kollision; am Wasser ist Schluss.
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
	var walls := StaticBody3D.new()
	walls.name = "Waende"
	add_child(walls)
	for b: Array in _boxes:
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = b[1]
		cs.shape = box
		cs.transform = b[0]
		walls.add_child(cs)
	# Ufer: unsichtbare Wand, damit man nicht in den Fjord läuft
	var shore := CollisionShape3D.new()
	var sb := BoxShape3D.new()
	sb.size = Vector3(2.0, 30.0, 260.0)
	shore.shape = sb
	shore.position = Vector3(SHORE_X + 1.0, 0.0, 0.0)
	walls.add_child(shore)


func _build_water() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = WATER
	mat.set_shader_parameter("wave_a", _tex("wave"))
	mat.set_shader_parameter("wave_b", _tex("wave2"))
	mat.set_shader_parameter("floes", _tex("floes"))
	var plane := PlaneMesh.new()
	plane.size = Vector2(150.0, 300.0)
	plane.subdivide_width = 1
	plane.subdivide_depth = 1
	var mi := MeshInstance3D.new()
	mi.name = "Fjord"
	mi.mesh = plane
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(SHORE_X - 8.0 + 75.0, WATER_Y, 0.0)
	add_child(mi)


# ================================================================ Bauen – Helfer

func _culled(p: Vector2, margin := 3.0) -> bool:
	if not backdrop:
		return false
	# In der Kampfkulisse: nichts zwischen Kamera und Platzmitte
	var seg := Geometry2D.get_closest_point_to_segment(p, Vector2.ZERO, _cam * 1.6)
	return p.distance_to(seg) < margin


func _place_node(node: Node3D, p: Vector2, yaw_deg: float, s := 1.0, sink := 0.0, snow := true) -> Node3D:
	node.position = Vector3(p.x, height_at(p.x, p.y) - sink, p.y)
	node.rotation.y = deg_to_rad(yaw_deg)
	node.scale = Vector3.ONE * s
	add_child(node)
	if snow:
		for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
			mi.material_overlay = _overlay
	return node


## Gebäude des Kits mit Box-Kollision (etwas kleiner als die Grundfläche).
func _house(model: String, p: Vector2, yaw_deg: float, s := 1.0) -> Node3D:
	if _culled(p, 6.0):
		return null
	var b := VikingKit.building(model)
	_place_node(b, p, yaw_deg, s, 0.05)
	var fp: Rect2 = b.get_meta("footprint")
	var h: float = b.get_meta("height")
	var center := Vector3(fp.get_center().x, h * 0.5, fp.get_center().y) * s
	var xf := Transform3D(b.basis, b.position + b.basis * (center / s))
	_boxes.append([xf, Vector3(fp.size.x * 0.86, h, fp.size.y * 0.86) * s])
	_blockers.append(Vector3(p.x, p.y, maxf(fp.size.x, fp.size.y) * 0.5 * s + 1.5))
	return b


## Einzelteil aus props.fbx (oder einer anderen Datei)
const PROPS := {
	"ladder": ["props", ["Cylinder_041"]],
	"ladder_long": ["props", ["Cylinder_046"]],
	"barrel": ["props", ["Circle_033"]],
	"logs": ["props", ["Cylinder_047"]],
	"planks": ["props", ["Cylinder_048", "Cylinder_045"]],
	"torch": ["props", ["Sphere_014"]],
	"torch_small": ["props", ["Sphere_011"]],
	"brazier": ["props", ["Cube_1174"]],
	"bucket": ["props", ["Cylinder_049"]],
	"banner": ["props", ["Cylinder_050", "Cylinder_051", "Plane", "Plane_004"]],
	"banner2": ["props", ["Cylinder_014", "Plane_002"]],
	"cart": ["props", ["Cube_1177", "Cube_1182", "Cube_1183"]],
	"table": ["props", ["Cube_1185", "Cylinder_052"]],
	"axes": ["props", ["Cylinder_053", "Cylinder_054", "Cylinder_055"]],
	"rack": ["props", ["Cube_1186", "Torus_014", "GeoCables_001"]],
	"platform": ["props", ["Cube_1234"]],
	"stakes": ["props", ["Cylinder_071", "Cylinder_003"]],
	"post": ["props", ["Cylinder_060", "Cylinder_002"]],
	"fence": ["props", ["Cylinder_069", "Cylinder_001"]],
	"shield1": ["props", ["Cylinder_065", "Cylinder_068", "Sphere_020", "Cube_017", "Cube_007"]],
	"shield2": ["props", ["Cylinder_004", "Cylinder_006", "Sphere_001", "Cube_004", "Cube_005"]],
	"shield3": ["props", ["Cylinder_007", "Cylinder_009", "Sphere_002", "Cube_006", "Cube_008"]],
	"shield4": ["props", ["Cylinder_010", "Cylinder_013", "Sphere_003", "Cube_009"]],
	"longship": ["boat", ["Cube_142", "Cube_1236", "Sphere_007", "Sphere_004", "Sphere_008"]],
	"rowboat": ["boat", ["Cube_012", "Cube_011"]],
	"tent": ["tent", ["Cube_002"]],
}


func _prop(kind: String, p: Vector2, yaw_deg: float, s := 1.0, solid := 0.0, sink := 0.02) -> Node3D:
	if _culled(p, 2.0):
		return null
	var def: Array = PROPS[kind]
	var n := VikingKit.piece(def[0], def[1])
	_place_node(n, p, yaw_deg, s, sink)
	if solid > 0.0:
		obstacles.append(Vector3(p.x, p.y, solid * s))
	_blockers.append(Vector3(p.x, p.y, maxf(solid, 0.8) * s))
	return n


## Feuer: Flammen, Funken und warmes, flackerndes Licht.
func _fire(pos: Vector3, size := 1.0, energy := 3.0) -> void:
	var flames := GPUParticles3D.new()
	flames.amount = maxi(10, int(28 * size))
	flames.lifetime = 0.7
	flames.local_coords = false
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.18 * size
	pm.direction = Vector3.UP
	pm.spread = 12.0
	pm.initial_velocity_min = 0.6 * size
	pm.initial_velocity_max = 1.3 * size
	pm.gravity = Vector3(0, 0.6, 0)
	pm.scale_min = 0.5
	pm.scale_max = 1.0
	var curve := CurveTexture.new()
	var c := Curve.new()
	c.add_point(Vector2(0.0, 0.4))
	c.add_point(Vector2(0.25, 1.0))
	c.add_point(Vector2(1.0, 0.0))
	curve.curve = c
	pm.scale_curve = curve
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.7, 0.3, 0.9))
	grad.set_color(1, Color(0.9, 0.2, 0.05, 0.0))
	grad.add_point(0.4, Color(0.95, 0.35, 0.08, 0.7))
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	pm.color_ramp = gt
	flames.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(0.32, 0.46) * size
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	fm.vertex_color_use_as_albedo = true
	fm.albedo_texture = _flame_tex()
	fm.albedo_color = Color(1.25, 1.0, 0.85)
	quad.material = fm
	flames.draw_pass_1 = quad
	flames.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(flames)
	flames.global_position = pos
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.58, 0.28)
	light.light_energy = energy
	light.omni_range = 9.0 * sqrt(size)
	light.omni_attenuation = 1.4
	light.shadow_enabled = not backdrop and size >= 1.0
	light.set_script(preload("res://viking/scripts/fire_flicker.gd"))
	add_child(light)
	light.global_position = pos + Vector3.UP * 0.5


static var _flame: Texture2D
func _flame_tex() -> Texture2D:
	if _flame:
		return _flame
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	t.width = 64
	t.height = 64
	_flame = t
	return t


func _brazier(p: Vector2, energy := 3.0) -> void:
	var b := _prop("brazier", p, rng.randf() * 360.0, 1.0, 0.5)
	if b == null:
		return
	_fire(b.position + Vector3.UP * 0.92, 1.0, energy)


func _torch(p: Vector2, yaw := 0.0) -> void:
	var t := _prop("torch", p, yaw, 1.0, 0.2)
	if t == null:
		return
	_fire(t.position + Vector3.UP * 1.72, 0.45, 1.6)


## Fels aus dem Naturpaket, aber mit Fels-/Schneeshader (wirkt so nicht mehr comichaft)
func _rock(p: Vector2, s: Vector3, yaw: float, sink := 0.3, rune := false) -> Node3D:
	if _culled(p, 2.0 + s.x):
		return null
	var path := NATURE + "Rock_Medium_%d.gltf" % (rng.randi() % 3 + 1)
	if not _scenes.has(path):
		_scenes[path] = load(path)
	var r: Node3D = (_scenes[path] as PackedScene).instantiate()
	r.position = Vector3(p.x, height_at(p.x, p.y) - sink * s.y, p.y)
	r.rotation.y = yaw
	r.scale = s
	add_child(r)
	var mat := _rock_mat
	if rune:
		mat = _rock_mat.duplicate() as ShaderMaterial
		mat.set_shader_parameter("rune_glow", 2.4)
		mat.set_shader_parameter("snow_amount", 0.35)
	for mi: MeshInstance3D in r.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = mat
	return r


# ================================================================ Orte

## Ankunft: drei Runensteine mit blau leuchtenden Runen (hierhin führt der Frost-Anker)
func _build_arrival() -> void:
	for i in 5:
		var a := TAU * i / 5.0 + 0.3
		var p := START + Vector2.from_angle(a) * 4.6
		if _path_dist(p) < 1.6:
			continue
		var s := rng.randf_range(0.9, 1.15)
		var stone := _rock(p, Vector3(0.55 * s, 2.3 * s, 0.45 * s), a + PI * 0.5, 0.15, true)
		if stone:
			obstacles.append(Vector3(p.x, p.y, 0.6))
			_blockers.append(Vector3(p.x, p.y, 1.5))
	if not backdrop:
		var glow := OmniLight3D.new()
		glow.light_color = Color(0.45, 0.75, 1.0)
		glow.light_energy = 2.2
		glow.omni_range = 9.0
		add_child(glow)
		glow.position = Vector3(START.x, height_at(START.x, START.y) + 1.6, START.y)
	_blockers.append(Vector3(START.x, START.y, 6.0))


## Lager der Späher vor der Palisade: Zelt, Feuerkorb, Holz
func _build_scout_camp() -> void:
	_prop("tent", Vector2(-7.5, 40.5), 120.0, 1.0, 1.3)
	_prop("tent", Vector2(-10.5, 36.5), 75.0, 1.0, 1.3)
	_brazier(Vector2(-4.5, 37.5), 3.0)
	_prop("logs", Vector2(-6.0, 34.8), 20.0)
	_prop("barrel", Vector2(-9.0, 39.0), 0.0, 1.0, 0.45)
	_prop("rack", Vector2(6.5, 42.0), 75.0, 1.0)
	_torch(Vector2(3.0, 44.0))


## Palisade quer über das Tal, Tor am Weg, zwei Wachgerüste
func _build_palisade() -> void:
	var seg := 2.85
	var x := -46.0
	while x < SHORE_X - 1.0:
		var p := Vector2(x, GATE.y + 0.003 * x * x)
		if absf(x - GATE.x) > 3.4:
			# Pfähle stehen tiefer im Boden, damit am Hang keine Lücken entstehen
			var n := _prop("stakes", p, 90.0 + rng.randf_range(-3, 3), 1.0, 0.0, 0.5)
			if n:
				n.scale.y = 1.15
				_boxes.append([Transform3D(Basis(Vector3.UP, PI * 0.5), n.position + Vector3.UP * 1.5), Vector3(0.6, 5.0, seg + 0.1)])
		x += seg
	# Torpfosten mit Bannern, Fackeln
	for s: float in [-1.0, 1.0]:
		_prop("banner", GATE + Vector2(s * 3.6, 0.8), 0.0, 1.0, 0.25)
		_torch(GATE + Vector2(s * 2.6, 2.2), 0.0)
		_prop("platform", GATE + Vector2(s * 7.5, -2.8), 90.0, 1.0, 0.0)
		_boxes.append([Transform3D(Basis.IDENTITY, Vector3(GATE.x + s * 7.5, height_at(GATE.x + s * 7.5, GATE.y - 2.8) + 1.4, GATE.y - 2.8)), Vector3(4.9, 2.8, 3.3)])
		_prop("ladder", GATE + Vector2(s * 4.8, -2.6), 90.0 * s, 1.0)


func _build_village() -> void:
	for h: Array in HOUSES:
		_house(h[0], h[1], h[2])
	# Dorfplatz: Feuerkorb, Karren, Tisch mit Äxten, Fässer, Holz
	_brazier(SQUARE + Vector2(3.8, -2.6), 3.5)
	_prop("cart", SQUARE + Vector2(-5.0, 1.5), 15.0, 1.0, 1.4)
	_prop("table", SQUARE + Vector2(5.6, 2.2), -80.0, 1.0, 0.8)
	_prop("axes", SQUARE + Vector2(6.6, 0.4), -90.0, 1.0)
	for k in 4:
		_prop("barrel", SQUARE + Vector2(-7.4 + k * 0.85, 4.8 + (k % 2) * 0.5), rng.randf() * 360.0, 1.0, 0.45)
	_prop("logs", Vector2(-9.0, 13.5), 80.0, 1.0, 0.8)
	_prop("planks", Vector2(9.5, 18.0), -20.0, 1.0)
	_prop("ladder_long", Vector2(-9.7, 19.0), 90.0, 1.0)
	_prop("banner2", Vector2(-4.0, 12.0), 30.0, 1.0)
	_prop("bucket", SQUARE + Vector2(4.6, -1.0), 0.0)
	_prop("fence", Vector2(-20.0, 30.0), 0.0)
	_prop("fence", Vector2(22.0, 30.0), 0.0)
	_prop("post", Vector2(6.5, 26.0), 0.0)
	_torch(Vector2(-3.5, 15.5))
	_torch(Vector2(6.0, 10.5))
	_torch(Vector2(-9.0, 1.0))
	_torch(Vector2(10.0, 4.0))
	# Schilde lehnen an Fässern und Häusern
	_prop("shield1", Vector2(-9.6, 24.5), 90.0)
	_prop("shield3", Vector2(9.9, 27.0), -90.0)
	_prop("logs", Vector2(-20.0, -3.0), 10.0, 1.0, 0.8)


func _build_harbor() -> void:
	# Langschiff liegt im Wasser, das Ruderboot ist an den Strand gezogen
	var ship := _prop("longship", Vector2(37.0, 0.0), 8.0, 1.0)
	if ship:
		ship.position.y = WATER_Y - 0.55
	var row := _prop("rowboat", Vector2(28.0, -8.5), -25.0, 1.0)
	if row:
		row.position.y = height_at(28.0, -8.5) - 0.2
		row.rotation.z = deg_to_rad(6.0)
	# Steg auf Pfählen
	for k in 3:
		var p := Vector2(29.5 + k * 4.9, 8.5)
		var plat := _prop("platform", p, 90.0, 1.0)
		if plat:
			plat.position.y = WATER_Y - 1.9
	_prop("rack", Vector2(23.0, -6.0), 15.0, 1.0)
	_prop("rack", Vector2(22.0, 14.5), -10.0, 1.0)
	_prop("barrel", BEACH + Vector2(2.5, -3.0), 0.0, 1.0, 0.45)
	_prop("barrel", BEACH + Vector2(3.2, -3.6), 40.0, 1.0, 0.45)
	_prop("planks", BEACH + Vector2(-3.0, -4.0), 60.0)
	_prop("tent", Vector2(21.0, -15.0), -100.0, 1.0, 1.3)
	_brazier(BEACH + Vector2(-2.5, 3.2), 3.0)


## Jarlshalle mit gepflastertem Platz davor: Feuerkörbe am Tor, Banner, Runensteine
func _build_hall() -> void:
	_house("bulding6", HALL, 0.0)
	for s: float in [-1.0, 1.0]:
		_brazier(Vector2(s * 5.2, -11.2), 4.0)
		_prop("banner", Vector2(s * 10.8, -10.0), 0.0, 1.0, 0.25)
	# Runensteine am Rand des Platzes (nicht im Blick der Kampfkamera)
	for i in 7:
		var a := TAU * i / 7.0 - PI * 0.5 + 0.45
		var p := Vector2.from_angle(a) * (arena_radius + 1.6)
		if _path_dist(p) < 2.2 or p.y < -9.0:
			continue
		var s := rng.randf_range(0.8, 1.0)
		if _rock(p, Vector3(0.5 * s, 1.9 * s, 0.42 * s), a + PI * 0.5, 0.15, i % 2 == 0):
			obstacles.append(Vector3(p.x, p.y, 0.55))


func _build_rocks() -> void:
	var made := 0
	var tries := 0
	while made < 55 and tries < 3000:
		tries += 1
		var p := Vector2(rng.randf_range(-95.0, 40.0), rng.randf_range(-95.0, 95.0))
		var r := p.length()
		if r < 18.0 or _path_dist(p) < 4.0 or _sea(p.x, p.y) > 0.3 or not _is_free(p, 3.0):
			continue
		var big := rng.randf() < 0.35
		var s := rng.randf_range(2.2, 4.5) if big else rng.randf_range(0.8, 1.8)
		_rock(p, Vector3(s, s * rng.randf_range(0.6, 1.0), s), rng.randf() * TAU, 0.3)
		obstacles.append(Vector3(p.x, p.y, s * 0.9))
		_blockers.append(Vector3(p.x, p.y, s * 1.1))
		made += 1
	# Felsen am Strand
	for k in 9:
		var p := Vector2(rng.randf_range(24.0, 31.0), rng.randf_range(-40.0, 40.0))
		if absf(p.y - BEACH.y) < 9.0 or not _is_free(p, 1.5):
			continue
		var s := rng.randf_range(0.7, 1.6)
		_rock(p, Vector3(s, s * 0.7, s), rng.randf() * TAU, 0.35)
		obstacles.append(Vector3(p.x, p.y, s * 0.8))


# ================================================================ Wald

func _pine_material(src: Material) -> Material:
	if _pine_mats.has(src):
		return _pine_mats[src]
	var m := src.duplicate() as BaseMaterial3D
	if m != null:
		var leaves := src.resource_name.to_lower().contains("leaf") or src.resource_name.to_lower().contains("pine")
		# dunkles, kaltes Nadelgrün statt Comic-Grün; Rinde grau-braun
		m.albedo_color = Color(0.42, 0.5, 0.46) if leaves else Color(0.55, 0.5, 0.48)
		m.roughness = 0.95
	_pine_mats[src] = m if m != null else src
	return _pine_mats[src]


func _build_forest() -> void:
	var kinds := ["Pine_1", "Pine_2", "Pine_3", "Pine_4", "Pine_5"]
	var placed := 0
	var tries := 0
	var limit := 320 if not backdrop else 220
	while placed < limit and tries < 12000:
		tries += 1
		var p := Vector2(rng.randf_range(-110.0, 34.0), rng.randf_range(-110.0, 110.0))
		var r := p.length()
		var dense := smoothstep(26.0, 44.0, r)
		if r < 34.0 and rng.randf() > 0.08:
			continue
		if rng.randf() > maxf(dense, 0.08) or _path_dist(p) < 4.5 or _sea(p.x, p.y) > 0.15:
			continue
		if not _is_free(p, 2.2) or _culled(p, 4.0):
			continue
		var h := height_at(p.x, p.y)
		if h > 34.0:
			continue   # oben nur Fels und Schnee
		var n: String = kinds[rng.randi() % kinds.size()]
		var path := NATURE + n + ".gltf"
		if not _scenes.has(path):
			_scenes[path] = load(path)
		var t: Node3D = (_scenes[path] as PackedScene).instantiate()
		var s := rng.randf_range(1.1, 1.9)
		t.position = Vector3(p.x, h - 0.3, p.y)
		t.rotation.y = rng.randf() * TAU
		t.scale = Vector3(s, s * rng.randf_range(0.95, 1.25), s)
		add_child(t)
		for mi: MeshInstance3D in t.find_children("*", "MeshInstance3D", true, false):
			for i in mi.mesh.get_surface_count():
				var src := mi.mesh.surface_get_material(i)
				if src:
					mi.set_surface_override_material(i, _pine_material(src))
			mi.material_overlay = _overlay
		obstacles.append(Vector3(p.x, p.y, 0.5 * s))
		_blockers.append(Vector3(p.x, p.y, 1.2 * s))
		placed += 1


func _is_free(p: Vector2, radius: float) -> bool:
	for b in _blockers:
		if Vector2(b.x, b.y).distance_to(p) < radius + b.z:
			return false
	return true


# ================================================================ Schnee

func _build_snowfall() -> void:
	_snow = GPUParticles3D.new()
	_snow.name = "Schneefall"
	_snow.amount = 4000 if not backdrop else 2500
	_snow.lifetime = 9.0
	_snow.preprocess = 9.0
	_snow.local_coords = false
	_snow.visibility_aabb = AABB(Vector3(-30, -40, -30), Vector3(60, 60, 60))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(28.0, 1.0, 28.0)
	pm.direction = Vector3(0.25, -1.0, 0.1)
	pm.spread = 15.0
	pm.initial_velocity_min = 1.0
	pm.initial_velocity_max = 1.8
	pm.gravity = Vector3(0.15, -0.6, 0.05)
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.6
	pm.turbulence_noise_scale = 3.0
	pm.scale_min = 0.5
	pm.scale_max = 1.2
	_snow.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(0.06, 0.06)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_texture = _flame_tex()
	m.albedo_color = Color(0.95, 0.97, 1.0, 0.85)
	quad.material = m
	_snow.draw_pass_1 = quad
	_snow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_snow)
