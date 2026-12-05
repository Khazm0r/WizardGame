class_name ShenlanArena
extends Node3D
## Tempel von Shenlan – Bergtempel im Abendlicht (Gebiet 3), gebaut aus dem Ostasien-Kit.
##
##  * Süden: Ankunft unter einem roten Torii (dorthin bringt der goldene Sturm-Anker)
##  * Bambushain mit Bambuszäunen und Laternen – hier wacht der erste Gegner
##  * Bergbach quer durchs Tal, darüber die rote Bogenbrücke
##  * Vorhof mit Teich und Laternenpfählen vor dem Torhaus
##  * Tempelhof hinter der Mauer: Pagode (Westen), Pavillon und Glockengerüst (Osten),
##    gepflasterter Platz mit Räucherbecken vor der Haupthalle (hier wartet der Boss,
##    hier liegt im Kampf der Zauberkreis)
##  * ringsum bewaldete Berge mit Kiefern, Ahorn und Kirschbäumen
##
## Norden ist −Z, Osten +X. Mit backdrop = true dient dieselbe Welt als Kulisse
## der Kampfszene (siehe install_battle_backdrop).

const DIR := "res://ostasien/models/"
const TEX := "res://ostasien/models/textures/"
const GROUND := preload("res://ostasien/shaders/tal_boden.gdshader")
const WATER := preload("res://ostasien/shaders/bach_wasser.gdshader")

const START := Vector2(0.0, 52.5)
const TORII := Vector2(0.0, 48.0)
const BRIDGE := Vector2(0.0, 31.0)       ## Mitte der Brücke über den Bach
const FORECOURT := Vector2(0.0, 23.0)    ## Vorhof vor dem Torhaus
const GATE := Vector2(0.0, 14.5)         ## Torhaus in der Mauer
const HALL := Vector2(0.0, -24.0)        ## Haupthalle (Mitte)
const PAGODA := Vector2(-18.5, -9.0)
const PAVILION := Vector2(17.5, 1.5)
## Tempelhof innerhalb der Mauer: x von −WALL_X bis WALL_X, z von WALL_BACK bis WALL_FRONT
const WALL_X := 26.0
const WALL_FRONT := 14.5
const WALL_BACK := -36.0
const STREAM_Y := -0.95                  ## Wasserspiegel des Bachs

const GN := 261          ## Raster für Abstandsfelder (1 m, −130 … +130)
const GH := 130.0
const GMAX := 14.0

@export var world_seed := 23
@export var arena_radius := 8.5          ## Platz vor der Halle ist bis hier exakt eben (Höhe 0)
@export var terrain_size := 260.0
@export var terrain_resolution := 260
## Kulisse für die Kampfszene: keine Kollision, kein Sichtschutz vor der Kampfkamera.
@export var backdrop := false
## Kampfkamera – der Blick von hier auf die Platzmitte bleibt frei.
@export var view_from := Vector3(7.0, 3.9, 9.8)

## Gelände und Texturen nur einmal berechnen (Welt <-> Kampf wechseln oft).
static var _terrain_cache := {}
static var _tex_cache := {}

var noise := FastNoiseLite.new()
var ridge := FastNoiseLite.new()
var patch := FastNoiseLite.new()
var rng := RandomNumberGenerator.new()
## Runde Hindernisse für die Kollision (x, z, Radius). Die Kit-Modelle bringen
## ihre Kollision selbst mit; hier stehen nur Dinge ohne eigene.
var obstacles: Array[Vector3] = []
var _blockers: Array[Vector3] = []  ## x, z, Radius – hier wächst nichts mehr
var _pads: Array = []               ## [Mitte, Radius, Höhe] – eingeebnete Flächen
var _paths: Array[PackedVector2Array] = []
var _stream: PackedVector2Array
var _pd := PackedFloat32Array()     ## Abstand zum nächsten Weg
var _sd := PackedFloat32Array()     ## Abstand zum Bach
var _cam := Vector2.ZERO
var _scenes := {}
var _petals: GPUParticles3D
var _old_ssaa := Viewport.SCREEN_SPACE_AA_DISABLED


func _ready() -> void:
	rng.seed = world_seed
	noise.seed = world_seed
	noise.frequency = 0.02
	noise.fractal_octaves = 4
	ridge.seed = world_seed + 5
	ridge.frequency = 0.011
	ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	ridge.fractal_octaves = 5
	patch.seed = world_seed + 11
	patch.frequency = 0.08
	_cam = Vector2(view_from.x, view_from.z)
	# Kantenglättung zusätzlich zum MSAA: SMAA glättet auch Laub, Gitter und feine Glanzlichter
	var vp := get_viewport()
	_old_ssaa = vp.screen_space_aa
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA

	if not backdrop:   # eigene Welt: Himmel, Nebel und Licht wie in der Kampfkulisse
		var we := get_parent().get_node_or_null("WorldEnvironment") as WorldEnvironment
		if we != null and we.environment != null:
			tune_environment(we.environment)
		var sun := get_parent().get_node_or_null("Sun") as DirectionalLight3D
		if sun != null:
			tune_sun(sun)

	_build_layout()
	_build_terrain()
	_build_stream()
	_build_arrival()
	_build_grove()
	_build_bridge()
	_build_forecourt()
	_build_walls()
	_build_courtyard()
	_build_hall()
	_build_rocks()
	_build_forest()
	_build_grass()
	_build_petals()


func _exit_tree() -> void:
	get_viewport().screen_space_aa = _old_ssaa   # andere Gebiete und der Hub wie vorher


func _process(_delta: float) -> void:
	# Blütenblätter folgen der Kamera, damit sie überall fallen
	var cam := get_viewport().get_camera_3d()
	if _petals and cam:
		_petals.global_position = cam.global_position + Vector3.UP * 7.0


# ================================================================ Schnittstelle

## 0 = Bambushain, 1 = Vorhof vor dem Torhaus, 2 = vor der Pagode, 3 = Boss vor der Halle
func foe_spot(i: int) -> Vector3:
	var p: Vector2 = [Vector2(0.4, 40.5), FORECOURT + Vector2(-1.0, -0.5), Vector2(-14.5, 2.0), Vector2(0.0, -2.5)][clampi(i, 0, 3)]
	return Vector3(p.x, height_at(p.x, p.y), p.y)


## Punkt, auf den der Gegner schaut: dorthin, wo die Spielfigur herkommt.
func foe_look_at(i: int) -> Vector3:
	var p: Vector2 = [Vector2(0.0, 48.0), FORECOURT + Vector2(0.0, 8.0), Vector2(-6.0, 6.0), Vector2(0.0, 8.0)][clampi(i, 0, 3)]
	return Vector3(p.x, height_at(p.x, p.y), p.y)


## Start unter dem Torii im Süden, Blick nach Norden in den Bambushain.
func player_start() -> Dictionary:
	var d := Vector2(0.0, 40.0) - START
	return {"pos": Vector3(START.x, height_at(START.x, START.y), START.y), "yaw": atan2(d.x, d.y)}


## Laufstrecken für den Test (--worldshot): [Name, Start, Blickrichtung]
func walk_tests() -> Array:
	return [
		["bruecke", Vector3(0.0, 0.0, 38.5), PI],
		["torhaus", Vector3(0.0, 0.0, 21.0), PI],
	]


func map_paths() -> Array[PackedVector2Array]:
	return _paths


## Feste Kamerablicke für die Testbilder (--worldshot): Name -> [von, nach]
func test_views() -> Dictionary:
	return {
		"_arrival": [Vector3(3.0, 2.6, 58.0), Vector3(0.0, 3.0, 44.0)],
		"_grove": [Vector3(-1.5, 2.2, 45.0), Vector3(0.5, 2.0, 34.0)],
		"_bridge": [Vector3(-7.0, 1.2, 27.0), Vector3(0.0, 1.2, 31.0)],
		"_stream": [Vector3(14.0, 1.2, 33.0), Vector3(-2.0, 0.5, 30.0)],
		"_gate": [Vector3(5.0, 3.0, 30.0), Vector3(0.0, 4.0, 14.0)],
		"_court": [Vector3(-6.0, 5.0, 9.0), Vector3(0.0, 5.0, -24.0)],
		"_pagoda": [Vector3(-2.0, 3.0, 6.0), Vector3(-18.0, 9.0, -9.0)],
		"_pavilion": [Vector3(4.0, 3.0, -4.0), Vector3(17.5, 2.5, 1.5)],
		"_nah_laterne": [Vector3(4.2, 2.0, 41.0), Vector3(2.6, 1.4, 38.2)],
		"_nah_bambus": [Vector3(-1.2, 1.7, 43.5), Vector3(-4.5, 2.2, 41.5)],
		"_nah_halle": [Vector3(3.0, 2.4, -4.0), Vector3(0.0, 2.0, -15.5)],
		"_nah_tor": [Vector3(3.5, 1.8, 22.0), Vector3(0.0, 2.6, 18.5)],
		"_over": [Vector3(-30.0, 45.0, 62.0), Vector3(0.0, 0.0, 0.0)],
		"_top": [Vector3(0.0, 120.0, 0.5), Vector3(0.0, 0.0, 0.0)],
	}


## Ersetzt in der Kampfszene die Waldlichtung (NatureArena) durch den Platz vor der Haupthalle.
## Tut nichts, wenn gerade nicht in Shenlan gekämpft wird.
static func install_battle_backdrop(main: Node3D) -> void:
	if Expedition.LEVELS[Expedition.level].get("arena", "") != "ostasien":
		return
	var index := -1
	var old := main.get_node_or_null("NatureArena")
	if old != null:
		index = old.get_index()
		main.remove_child(old)
		old.queue_free()
	var arena := ShenlanArena.new()
	arena.name = "ShenlanArena"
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


## Stimmung: später Nachmittag kurz vor Sonnenuntergang. Warmes Streiflicht,
## violetter Dunst in den Tälern, die Laternen sind schon angezündet.
static func tune_environment(env: Environment) -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.2, 0.27, 0.48)
	sky_mat.sky_horizon_color = Color(0.93, 0.66, 0.55)
	sky_mat.sky_curve = 0.14
	sky_mat.ground_bottom_color = Color(0.18, 0.16, 0.2)
	sky_mat.ground_horizon_color = Color(0.75, 0.55, 0.55)
	sky_mat.sun_angle_max = 18.0
	sky_mat.sun_curve = 0.12
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.7
	env.ambient_light_sky_contribution = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.ssao_enabled = true
	env.ssao_intensity = 1.5
	env.glow_enabled = true
	env.glow_intensity = 0.65
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 1.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.56, 0.52, 0.64)
	env.fog_density = 0.0042
	env.fog_sky_affect = 0.35
	env.fog_aerial_perspective = 0.4
	# indirektes Licht (rote Säulen färben den Boden leicht) und Lichtschleier um Laternen und Sonne
	env.ssil_enabled = true
	env.ssil_intensity = 0.8
	env.ssil_radius = 4.0
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.008
	env.volumetric_fog_albedo = Color(0.92, 0.84, 0.88)
	env.volumetric_fog_anisotropy = 0.55
	env.volumetric_fog_length = 70.0
	env.volumetric_fog_ambient_inject = 0.25
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.05
	env.adjustment_contrast = 1.05


static func tune_sun(sun: DirectionalLight3D) -> void:
	sun.light_color = Color(1.0, 0.74, 0.52)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-20.0, -62.0, 0.0)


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


func _build_layout() -> void:
	_paths = [
		# Hauptweg: Torii -> Bambushain -> Brücke -> Vorhof -> Torhaus -> Platz vor der Halle
		_smooth([Vector2(0.0, 70.0), START, TORII, Vector2(0.6, 41.0), Vector2(0.0, 36.0), BRIDGE,
			Vector2(0.0, 25.5), FORECOURT, GATE, Vector2(0.0, 8.0), Vector2(0.0, -14.0)], 1.0),
		# im Hof: zur Pagode und zum Pavillon
		_smooth([Vector2(-2.0, 3.5), Vector2(-9.0, 2.5), Vector2(-13.5, 1.0), PAGODA + Vector2(0.0, 7.0)], 1.0),
		_smooth([Vector2(2.0, 3.5), Vector2(8.0, 3.0), PAVILION + Vector2(-6.0, 0.0)], 1.0),
		# Pfad am Bach entlang zum Teich im Vorhof
		_smooth([Vector2(2.0, 24.0), Vector2(7.0, 25.5), Vector2(11.0, 27.5)], 1.0),
	]
	# Der Bach fließt von Westen nach Osten quer durchs Tal; an der Brücke läuft er genau ost-west.
	_stream = _smooth([Vector2(-140.0, 44.0), Vector2(-70.0, 40.0), Vector2(-32.0, 34.0), Vector2(-10.0, 31.0),
		BRIDGE, Vector2(10.0, 31.0), Vector2(30.0, 28.5), Vector2(62.0, 24.0), Vector2(140.0, 18.0)], 1.5)
	_pd = _distance_field(_paths, GMAX)
	_sd = _distance_field([_stream], GMAX)
	_pads.append([START, 6.0, _raw_height(START.x, START.y)])
	_pads.append([BRIDGE, 9.5, 0.0])
	_pads.append([FORECOURT + Vector2(4.0, 0.0), 12.0, 0.0])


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


## Wie sehr liegt p im Tempelhof (1 = innen, mit weichem Rand)?
func _in_court(p: Vector2, margin := 3.0) -> float:
	var dx := absf(p.x) - WALL_X
	var dz := maxf(p.y - WALL_FRONT, WALL_BACK - p.y)
	return 1.0 - smoothstep(0.0, margin, maxf(dx, dz))


# ================================================================ Gelände

## Liegen hier Pflaster- oder Wegplatten (siehe _build_courtyard)?
func _paved(p: Vector2) -> bool:
	if absf(p.x) <= 12.6 and p.y >= -14.6 and p.y <= 10.6:
		return true
	if absf(p.x) <= 16.6 and absf(p.y - 2.0) <= 1.6:
		return true
	return absf(p.x) <= 1.6 and p.y >= 9.0 and p.y <= 14.6

## Gelände ohne eingeebnete Flächen
func _raw_height(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var r := p.length()
	var h := noise.get_noise_2d(x, z) * 1.4 * smoothstep(12.0, 30.0, r)
	# Berge ringsum mit Graten; hinter dem Tempel (Norden) steiler und höher
	var north := smoothstep(-20.0, -70.0, z)
	var mount := smoothstep(34.0, 88.0, r) * (6.0 + 34.0 * _n01(ridge, x, z))
	mount += smoothstep(55.0, 115.0, r) * (16.0 + 14.0 * north)
	# Das Tal: der Weg im Süden und der Bach schneiden Täler in die Berge
	mount *= 1.0 - 0.85 * (1.0 - smoothstep(6.0, 18.0, _path_dist(p))) * smoothstep(-10.0, 20.0, z)
	mount *= 1.0 - 0.75 * (1.0 - smoothstep(5.0, 16.0, _stream_dist(p)))
	h += mount
	return h


func height_at(x: float, z: float) -> float:
	var p := Vector2(x, z)
	if p.length() <= arena_radius:
		return 0.0   # der Platz ist exakt eben (Zauberkreis!)
	var h := _raw_height(x, z)
	# Wege sind etwas eingesunken und glatter
	h -= 0.1 * (1.0 - smoothstep(0.8, 2.2, _path_dist(p)))
	for c: Array in _pads:
		var cr: float = c[1]
		var w := 1.0 - smoothstep(cr * 0.6, cr * 1.2, p.distance_to(c[0]))
		if w > 0.0:
			h = lerpf(h, c[2], w)
	# Tempelhof: eben
	h = lerpf(h, 0.0, _in_court(p, 6.0))
	h += patch.get_noise_2d(x * 2.0, z * 2.0) * 0.05
	h = maxf(h, -0.4)   # nur der Bach liegt tiefer
	# Bachbett
	var sd := _stream_dist(p) + noise.get_noise_2d(x * 3.0, z * 3.0) * 0.4
	var bed := 1.0 - smoothstep(1.2, 4.2, sd)
	h = lerpf(h, STREAM_Y - 0.85 - 0.25 * bed, bed)
	return h * smoothstep(arena_radius, arena_radius + 2.5, p.length())


func _terrain_key() -> String:
	return "shenlan_%d_%d_%d" % [world_seed, terrain_resolution, int(terrain_size)]


## Texturen des Kits und Rauschbilder für die Shader (einmal geladen/erzeugt)
func _tex(kind: String) -> Texture2D:
	if _tex_cache.has(kind):
		return _tex_cache[kind]
	var t: Texture2D
	if kind.ends_with(".jpg") or kind.ends_with(".png"):
		t = load(TEX + kind)
	else:
		var n := FastNoiseLite.new()
		n.seed = 57
		n.fractal_octaves = 5
		var nt := NoiseTexture2D.new()
		nt.width = 512
		nt.height = 512
		nt.seamless = true
		nt.generate_mipmaps = true
		match kind:
			"coarse":
				n.frequency = 0.008
				n.fractal_octaves = 3
			"wave":
				n.frequency = 0.04
				n.fractal_octaves = 3
				nt.as_normal_map = true
				nt.bump_strength = 2.5
			"wave2":
				n.seed = 91
				n.frequency = 0.07
				n.fractal_octaves = 2
				nt.as_normal_map = true
				nt.bump_strength = 1.5
		nt.noise = n
		t = nt
	_tex_cache[kind] = t
	return t


func _build_terrain() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = GROUND
	for k: String in ["gras", "erde", "fels"]:
		mat.set_shader_parameter(k + "_alb", _tex(k + "_albedo.jpg"))
		mat.set_shader_parameter(k + "_nrm", _tex(k + "_normal.jpg"))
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
			var court := _in_court(p, 1.0)
			var path := (1.0 - smoothstep(0.9, 2.0, pd)) * (1.0 - court)
			var bank := 1.0 - smoothstep(2.5, 4.8, _stream_dist(p))
			st.set_color(Color(path, bank, court))
			st.set_uv(Vector2(x, z))
			# unter Pflaster und Wegplatten liegt der Boden etwas tiefer (die Fugen sollen nicht grün durchscheinen)
			st.add_vertex(Vector3(x, height_at(x, z) - (0.18 if _paved(p) else 0.0), z))
	for iz in n:
		for ix in n:
			var i := iz * (n + 1) + ix
			st.add_index(i); st.add_index(i + 1); st.add_index(i + n + 1)
			st.add_index(i + 1); st.add_index(i + n + 2); st.add_index(i + n + 1)
	st.generate_normals()
	st.generate_tangents()
	mi.mesh = st.commit()
	_terrain_cache[key] = {"mesh": mi.mesh}


## Boden bekommt Kollision (Gebäude, Bäume, Felsen haben ihre eigene aus dem Kit).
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


func _build_stream() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = WATER
	mat.set_shader_parameter("wave_a", _tex("wave"))
	mat.set_shader_parameter("wave_b", _tex("wave2"))
	var plane := PlaneMesh.new()
	plane.size = Vector2(260.0, 60.0)
	var mi := MeshInstance3D.new()
	mi.name = "Bach"
	mi.mesh = plane
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(0.0, STREAM_Y, 31.0)
	add_child(mi)
	# Steine im Bach und am Ufer
	for k in 40:
		var i := rng.randi_range(0, _stream.size() - 1)
		var c := _stream[i]
		if absf(c.x) > 70.0 or absf(c.x - BRIDGE.x) < 6.5:
			continue
		var p := c + Vector2(rng.randf_range(-3.2, 3.2), rng.randf_range(-3.2, 3.2))
		var kind: String = ["felsen_klein", "fels_flach", "fels_mittel"][rng.randi() % 3]
		var s := rng.randf_range(0.7, 1.3)
		_place(kind, p, rng.randf() * 360.0, s, 0.1)


# ================================================================ Bauen – Helfer

func _culled(p: Vector2, margin := 3.0) -> bool:
	if not backdrop:
		return false
	# In der Kampfkulisse: nichts zwischen Kamera und Platzmitte, nichts hinter der Kamera
	var seg := Geometry2D.get_closest_point_to_segment(p, Vector2.ZERO, _cam * 1.6)
	return p.distance_to(seg) < margin


func _scene(model: String) -> PackedScene:
	if not _scenes.has(model):
		_scenes[model] = load(DIR + model + ".gltf")
	return _scenes[model]


## Ein Modell des Kits auf den Boden stellen. y = feste Höhe (sonst Gelände minus sink).
func _place(model: String, p: Vector2, yaw_deg: float, s := 1.0, sink := 0.0, y := NAN, margin := 2.0) -> Node3D:
	if _culled(p, margin):
		return null
	var n: Node3D = _scene(model).instantiate()
	if backdrop:   # Kulisse: keine Kollision nötig
		for b in n.find_children("*", "StaticBody3D", true, false):
			b.get_parent().remove_child(b)
			b.free()
	_polish(n)
	n.position = Vector3(p.x, (height_at(p.x, p.y) - sink) if is_nan(y) else y, p.y)
	n.rotation.y = deg_to_rad(yaw_deg)
	n.scale = Vector3.ONE * s
	add_child(n)
	return n


## Materialien des Kits aufwerten (einmal je Material, dann wiederverwendet):
## anisotrope Filterung überall, Klarlack auf rotem und schwarzem Lack, glasierte Ziegel,
## warm statt weiß leuchtendes Papier.
static var _mat_cache := {}

func _polish(root: Node) -> void:
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(s) as StandardMaterial3D
			if src == null:
				continue
			if not _mat_cache.has(src):
				_mat_cache[src] = _polished(src)
			mi.set_surface_override_material(s, _mat_cache[src])


## Fototexturen (ambientCG, tools/ostasien_fototexturen.gd): Material -> [Rauheitsbild, UV-Faktor].
## Das Kit legt meist 2 m Fläche auf eine Texturkachel, die Fotos zeigen 0,8 m (Holz) bis 2 m (Putz, Fels);
## der Faktor bringt Maserung, Grashalme und Erdkrumen auf echte Größe.
const PHOTO := {
	"Holz_Rot_Lack": ["holz_rot_rough.jpg", 2.5],
	"Holz_Dunkel": ["holz_dunkel_rough.jpg", 2.5],
	"Holz_Hell": ["holz_hell_rough.jpg", 1.2],
	"Putz": ["putz_rough.jpg", 1.0],
	"Fels": ["fels_rough.jpg", 0.8],
	"Rasen": ["gras_rough.jpg", 2.8],
	"Erde": ["erde_rough.jpg", 2.8],
}

static func _polished(src: StandardMaterial3D) -> StandardMaterial3D:
	var m := src.duplicate() as StandardMaterial3D
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if PHOTO.has(src.resource_name) and src.albedo_texture != null:
		var p: Array = PHOTO[src.resource_name]
		m.roughness_texture = load(TEX + p[0])
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		m.uv1_scale = Vector3(p[1], p[1], 1.0)
	match src.resource_name:
		"Holz_Rot_Lack", "Lack_Schwarz", "Lack_Gruen":
			m.roughness = 1.0 if m.roughness_texture else 0.4
			m.clearcoat_enabled = true
			m.clearcoat = 0.55
			m.clearcoat_roughness = 0.22
		"Dachziegel", "Firstziegel":
			m.roughness = 0.42
			m.clearcoat_enabled = true
			m.clearcoat = 0.3
			m.clearcoat_roughness = 0.35
		"Stein":
			m.roughness = 0.86
		"Putz":
			m.roughness = 0.93
		"Holz_Dunkel", "Holz_Hell":
			m.roughness = 1.0
		"Gold":
			m.metallic = 1.0
			m.roughness = 0.3
		"Papier_Leuchtend":
			m.emission = Color(1.0, 0.8, 0.55)
			m.emission_energy_multiplier = 0.75
		"Papier_Rot_Leuchtend":
			m.emission = Color(1.0, 0.42, 0.24)
			m.emission_energy_multiplier = 1.1
	return m


## Warmes Laternenlicht (ohne Schatten, damit es viele sein dürfen)
func _lamp(pos: Vector3, color := Color(1.0, 0.5, 0.28), energy := 1.6, reach := 7.0, shadow := false) -> void:
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	l.omni_attenuation = 1.3
	l.shadow_enabled = shadow and not backdrop
	add_child(l)
	l.position = pos


func _lantern_post(p: Vector2, yaw := 0.0) -> void:
	var n := _place("laternenpfahl", p, yaw)
	if n == null:
		return
	_lamp(n.position + Vector3.UP * 2.6, Color(1.0, 0.45, 0.25), 1.8, 7.5)
	_blockers.append(Vector3(p.x, p.y, 1.2))


func _stone_lantern(p: Vector2, yaw := 0.0, lit := true) -> void:
	var n := _place("steinlaterne", p, yaw, 1.0, 0.03)
	if n == null:
		return
	if lit:
		_lamp(n.position + Vector3.UP * 1.75, Color(1.0, 0.72, 0.4), 1.0, 4.5)
	_blockers.append(Vector3(p.x, p.y, 1.3))


## Unsichtbare Rampe über Stufen (die Spielfigur steigt keine Stufen): Oberkante läuft
## von a nach b (Weltkoordinaten, gleiche x-Lage), Breite w.
func _ramp(a: Vector3, b: Vector3, w: float) -> void:
	if backdrop:
		return
	if a.z > b.z:
		var t := a
		a = b
		b = t
	var d := b - a
	var z := d.normalized()
	var y := z.cross(Vector3.RIGHT)
	var body := StaticBody3D.new()
	body.name = "Rampe"
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(w, 0.3, d.length())
	cs.shape = box
	body.add_child(cs)
	add_child(body)
	body.transform = Transform3D(Basis(Vector3.RIGHT, y, z), (a + b) * 0.5 - y * 0.15)


func _is_free(p: Vector2, radius: float) -> bool:
	for b in _blockers:
		if Vector2(b.x, b.y).distance_to(p) < radius + b.z:
			return false
	return true


# ================================================================ Orte

## Ankunft unter dem Torii: goldenes Leuchten (hierhin führt der Sturm-Anker), Steinlaternen
func _build_arrival() -> void:
	_place("torii", TORII, 0.0, 1.15, 0.05, NAN, 5.0)
	_blockers.append(Vector3(TORII.x, TORII.y, 5.5))
	for s: float in [-1.0, 1.0]:
		_stone_lantern(TORII + Vector2(s * 3.4, 3.0), 0.0)
	if not backdrop:
		_lamp(Vector3(START.x, height_at(START.x, START.y) + 1.8, START.y), Color(1.0, 0.82, 0.45), 1.6, 8.0)
	_blockers.append(Vector3(START.x, START.y, 5.0))


## Bambushain zu beiden Seiten des Wegs, Bambuszäune am Wegrand, ein Laternenpfahl
func _build_grove() -> void:
	# Zäune entlang des Wegs (Segment 3 m, steht quer zu +X)
	for side: float in [-1.0, 1.0]:
		var z := 45.0
		while z > 35.5:
			var p := Vector2(side * 2.4 + 0.3, z)
			var fence := _place("bambuszaun", p, 90.0 + rng.randf_range(-3, 3), 1.0, 0.1)
			if fence:
				_blockers.append(Vector3(p.x, p.y, 1.0))
			z -= 3.1
	_lantern_post(Vector2(2.9, 43.0), 90.0)
	_lantern_post(Vector2(-2.6, 37.0), -90.0)
	var placed := 0
	var tries := 0
	while placed < (60 if not backdrop else 30) and tries < 2000:
		tries += 1
		var p := Vector2(rng.randf_range(-22.0, 22.0), rng.randf_range(34.5, 50.0))
		if _path_dist(p) < 4.0 or _stream_dist(p) < 5.0 or not _is_free(p, 1.6):
			continue
		var n := _place("bambus", p, rng.randf() * 360.0, rng.randf_range(0.85, 1.25), 0.1)
		if n:
			_blockers.append(Vector3(p.x, p.y, 1.4))
			placed += 1


## Rote Bogenbrücke über den Bach (spannt im Kit entlang X, darum um 90° gedreht)
func _build_bridge() -> void:
	# etwas eingesenkt, damit die Planken an den Enden bündig mit dem Weg sind
	_place("bruecke_holz", BRIDGE, 90.0, 1.0, 0.0, -0.22, 4.0)
	_blockers.append(Vector3(BRIDGE.x, BRIDGE.y, 7.0))
	for s: float in [-1.0, 1.0]:
		_stone_lantern(BRIDGE + Vector2(s * 2.6, 7.2), 0.0)
	# Ahorn am Bach – rote Kronen über dem Wasser
	for p: Vector2 in [Vector2(-8.0, 35.0), Vector2(9.0, 35.5), Vector2(-12.5, 26.5), Vector2(15.0, 33.5), Vector2(-20.0, 37.0)]:
		if _place("ahorn", p, rng.randf() * 360.0, rng.randf_range(1.1, 1.4), 0.1):
			_blockers.append(Vector3(p.x, p.y, 2.5))


## Vorhof vor dem Torhaus: Teich, Laternenpfähle, Bank, Wasserbecken
func _build_forecourt() -> void:
	_lantern_post(FORECOURT + Vector2(-4.0, 1.5), 90.0)
	_lantern_post(FORECOURT + Vector2(4.0, 1.5), -90.0)
	_place("teich", Vector2(11.0, 22.0), 10.0, 1.0, 0.0, 0.0, 5.0)
	_blockers.append(Vector3(11.0, 22.0, 5.0))
	_place("trittsteine", Vector2(5.8, 23.2), 70.0, 1.0, 0.02)
	_place("bank", Vector2(8.0, 18.2), 0.0, 1.0)
	_place("wasserbecken", Vector2(-6.5, 21.0), 80.0, 1.0)
	_blockers.append(Vector3(-6.5, 21.0, 1.5))
	_place("kirschbaum", Vector2(16.0, 18.5), 40.0, 1.25, 0.1)
	_place("kirschbaum", Vector2(-11.0, 20.5), 200.0, 1.15, 0.1)
	_place("busch", Vector2(6.5, 26.5), 0.0, 1.0, 0.1)
	_place("busch", Vector2(-8.5, 25.0), 90.0, 1.1, 0.1)
	for p: Vector2 in [Vector2(16.0, 18.5), Vector2(-11.0, 20.5), Vector2(6.5, 26.5), Vector2(-8.5, 25.0)]:
		_blockers.append(Vector3(p.x, p.y, 2.0))


## Mauer um den Tempelhof (4-m-Segmente), Torhaus in der Mitte der Vorderseite
func _build_walls() -> void:
	if not backdrop:   # in der Kampfkulisse stünde das Torhaus mitten im Kamerabild
		_place("torhaus", GATE, 0.0, 1.0, 0.0, 0.0, 0.0)
		# Rampen über die Stufen vorne und hinten (Sockel 0,5 m hoch), dazwischen ebener Durchgang
		_ramp(Vector3(0.0, -0.06, GATE.y + 4.8), Vector3(0.0, 0.6, GATE.y + 3.0), 3.4)
		_ramp(Vector3(0.0, 0.6, GATE.y + 3.0), Vector3(0.0, 0.6, GATE.y - 3.0), 3.4)
		_ramp(Vector3(0.0, -0.06, GATE.y - 4.8), Vector3(0.0, 0.6, GATE.y - 3.0), 3.4)
	_blockers.append(Vector3(GATE.x, GATE.y, 8.0))
	# Vorderseite links und rechts vom Torhaus
	var x := 9.3
	while x < WALL_X - 1.0:
		for s: float in [-1.0, 1.0]:
			if not (backdrop and s > 0.0 and x < 22.0):
				_place("mauer", Vector2(s * x, WALL_FRONT), 0.0, 1.0, 0.0, 0.0, 0.0)
		x += 4.0
	# Seiten
	var z := WALL_FRONT - 2.0
	while z > WALL_BACK:
		for s: float in [-1.0, 1.0]:
			_place("mauer", Vector2(s * WALL_X, z), 90.0, 1.0, 0.0, 0.0, 0.0)
		z -= 4.0
	# Rückseite
	x = -WALL_X + 2.0
	while x < WALL_X:
		_place("mauer", Vector2(x, WALL_BACK), 0.0, 1.0, 0.0, 0.0, 0.0)
		x += 4.0
	# Seitentore in der Mitte der Seitenmauern (Durchblick ins Tal)
	for s: float in [-1.0, 1.0]:
		_blockers.append(Vector3(s * WALL_X, 0.0, 3.0))


func _build_courtyard() -> void:
	# Gepflasterter Platz mit dem Kampfkreis (Kacheln 4 × 4 m, Oberkante auf Höhe 0)
	for ix in range(-3, 3):
		for iz in range(-4, 3):
			var c := Vector2(ix * 4.0 + 2.0, iz * 4.0 + 2.0)
			_place("pflaster_4x4", c, 0.0, 1.0, 0.0, 0.0, 0.0)
	# Wege zur Pagode und zum Pavillon, und vom Torhaus zum Platz
	for k in 3:
		_place("weg_2x4", Vector2(-14.0 + k * 4.0 + 0.0, 2.0), 90.0, 1.0, 0.0, 0.0)
		_place("weg_2x4", Vector2(14.0 - k * 4.0, 2.0), 90.0, 1.0, 0.0, 0.0)
	_place("weg_2x4", Vector2(0.0, 12.0), 0.0, 1.0, 0.0, 0.0)
	# Pagode im Westen, Pavillon und Glockengerüst im Osten
	_place("pagode", PAGODA, 90.0, 1.0, 0.0, 0.0, 7.0)
	_blockers.append(Vector3(PAGODA.x, PAGODA.y, 7.5))
	_place("pavillon", PAVILION, -90.0, 1.0, 0.0, 0.0, 6.0)
	_blockers.append(Vector3(PAVILION.x, PAVILION.y, 6.0))
	_place("glocke", Vector2(18.0, -15.0), -90.0, 1.0, 0.0, 0.0)
	_blockers.append(Vector3(18.0, -15.0, 4.0))
	# Steinlaternen in Reihen am Platz
	for s: float in [-1.0, 1.0]:
		for z: float in [7.0, -1.0, -9.0]:
			_stone_lantern(Vector2(s * 10.4, z), 0.0)
	# Räucherbecken zwischen Platz und Halle, Opferkasten vor der Treppe
	var rb := _place("raeucherbecken", Vector2(0.0, -11.2), 0.0, 1.15)
	if rb:
		_incense(rb.position + Vector3.UP * 2.0)
	_blockers.append(Vector3(0.0, -11.2, 2.0))
	_place("opferkasten", Vector2(0.0, -14.4), 0.0)
	# Bäume und Büsche im Hof
	for t: Array in [["kirschbaum", Vector2(-20.0, 8.5), 1.3], ["kirschbaum", Vector2(21.0, 9.5), 1.2],
			["kiefer", Vector2(-9.5, -27.0), 1.15], ["kiefer", Vector2(12.0, -27.5), 1.0],
			["ahorn", Vector2(21.0, -25.0), 1.2], ["ahorn", Vector2(-21.5, -26.0), 1.1],
			["kirschbaum", Vector2(-11.5, 11.0), 0.95], ["kirschbaum", Vector2(11.0, 11.5), 1.0]]:
		_place(t[0], t[1], rng.randf() * 360.0, t[2], 0.1)
		_blockers.append(Vector3(t[1].x, t[1].y, 2.5))
	for p: Vector2 in [Vector2(-24.0, -4.0), Vector2(-24.0, -20.0), Vector2(24.0, -6.0), Vector2(24.0, 12.0), Vector2(-24.0, 12.5),
			Vector2(-7.0, -16.0), Vector2(7.0, -16.0), Vector2(-14.0, -30.0), Vector2(14.0, -32.0)]:
		_place("busch", p, rng.randf() * 360.0, rng.randf_range(0.9, 1.2), 0.1)
		_blockers.append(Vector3(p.x, p.y, 1.5))
	_place("bank", Vector2(-6.0, 9.6), 180.0)
	_place("bank", Vector2(6.0, 9.6), 180.0)


## Rauch aus dem Räucherbecken
func _incense(pos: Vector3) -> void:
	var smoke := GPUParticles3D.new()
	smoke.amount = 26
	smoke.lifetime = 5.0
	smoke.preprocess = 5.0
	smoke.local_coords = false
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 8.0
	pm.initial_velocity_min = 0.25
	pm.initial_velocity_max = 0.45
	pm.gravity = Vector3(0.06, 0.05, 0.0)
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.3
	pm.scale_min = 0.6
	pm.scale_max = 1.0
	var curve := CurveTexture.new()
	var c := Curve.new()
	c.add_point(Vector2(0.0, 0.3))
	c.add_point(Vector2(1.0, 1.0))
	curve.curve = c
	pm.scale_curve = curve
	var grad := Gradient.new()
	grad.set_color(0, Color(0.85, 0.82, 0.8, 0.0))
	grad.add_point(0.15, Color(0.85, 0.82, 0.8, 0.22))
	grad.set_color(grad.get_point_count() - 1, Color(0.8, 0.78, 0.8, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	pm.color_ramp = gt
	smoke.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(0.9, 0.9)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _soft_dot()
	quad.material = m
	smoke.draw_pass_1 = quad
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(smoke)
	smoke.position = pos
	_lamp(pos + Vector3.DOWN * 0.5, Color(1.0, 0.55, 0.25), 1.2, 3.5)


static var _dot: Texture2D
func _soft_dot() -> Texture2D:
	if _dot:
		return _dot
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
	_dot = t
	return t


## Haupthalle mit leuchtenden Papierfenstern, Laternen am Eingang
func _build_hall() -> void:
	_place("haupthalle", HALL, 0.0, 1.0, 0.0, 0.0, 10.0)
	_blockers.append(Vector3(HALL.x, HALL.y, 11.0))
	# warmes Licht aus der Halle und an der Treppe
	_lamp(Vector3(-5.0, 3.0, HALL.y + 9.5), Color(1.0, 0.62, 0.35), 2.2, 9.0, true)
	_lamp(Vector3(5.0, 3.0, HALL.y + 9.5), Color(1.0, 0.62, 0.35), 2.2, 9.0)
	_lamp(Vector3(0.0, 8.5, HALL.y + 8.0), Color(1.0, 0.55, 0.32), 1.6, 10.0)
	for s: float in [-1.0, 1.0]:
		_stone_lantern(Vector2(s * 5.2, -15.0), 0.0)


func _build_rocks() -> void:
	var made := 0
	var tries := 0
	while made < 60 and tries < 3000:
		tries += 1
		var p := Vector2(rng.randf_range(-100.0, 100.0), rng.randf_range(-100.0, 100.0))
		if p.length() < 28.0 or _path_dist(p) < 4.0 or _stream_dist(p) < 4.0 or _in_court(p, 4.0) > 0.0:
			continue
		if not _is_free(p, 2.0) or _culled(p, 4.0):
			continue
		var big := rng.randf() < 0.4
		var s := rng.randf_range(2.0, 4.0) if big else rng.randf_range(0.9, 1.6)
		_place("fels_gross" if big else "fels_mittel", p, rng.randf() * 360.0, s, 0.25 * s)
		_blockers.append(Vector3(p.x, p.y, s * 1.3))
		made += 1


## Wälder an den Hängen: unten Ahorn und Kirschen, weiter oben Kiefern
func _build_forest() -> void:
	var placed := 0
	var tries := 0
	var limit := 260 if not backdrop else 180
	while placed < limit and tries < 14000:
		tries += 1
		var p := Vector2(rng.randf_range(-115.0, 115.0), rng.randf_range(-115.0, 115.0))
		var r := p.length()
		if r < 26.0 or _in_court(p, 5.0) > 0.0:
			continue
		if rng.randf() > smoothstep(22.0, 40.0, r) + 0.05 or _path_dist(p) < 5.0 or _stream_dist(p) < 4.5:
			continue
		if not _is_free(p, 2.4) or _culled(p, 5.0):
			continue
		var h := height_at(p.x, p.y)
		if h > 48.0:
			continue   # oben nur Fels
		var kind := "kiefer"
		if h < 14.0:
			var roll := rng.randf()
			kind = "ahorn" if roll < 0.28 else ("kirschbaum" if roll < 0.42 else "kiefer")
		var s := rng.randf_range(1.2, 2.0)
		var t := _place(kind, p, rng.randf() * 360.0, s, 0.15)
		if t:
			t.scale.y *= rng.randf_range(0.95, 1.2)
			_blockers.append(Vector3(p.x, p.y, 1.3 * s))
			placed += 1


## Grasbüschel als MultiMesh (viele, aber nur ein Zeichenaufruf)
func _build_grass() -> void:
	var src: Node3D = _scene("gras").instantiate()
	var mis := src.find_children("*", "MeshInstance3D", true, false)
	if mis.is_empty():
		src.free()
		return
	var mesh := (mis[0] as MeshInstance3D).mesh
	src.free()
	var xforms: Array[Transform3D] = []
	var tries := 0
	var want := 2200 if not backdrop else 1200
	while xforms.size() < want and tries < 20000:
		tries += 1
		var p := Vector2(rng.randf_range(-60.0, 60.0), rng.randf_range(-60.0, 60.0))
		if p.length() < arena_radius + 2.0 or _path_dist(p) < 1.6 or _stream_dist(p) < 2.8:
			continue
		if _in_court(p, 0.5) > 0.0 and absf(p.x) < 12.0 and p.y > -16.0:
			continue   # nicht auf dem gepflasterten Platz
		if _culled(p, 1.5):
			continue
		var s := rng.randf_range(0.7, 1.4)
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.8, 1.3), s))
		xforms.append(Transform3D(b, Vector3(p.x, height_at(p.x, p.y) - 0.05, p.y)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Gras"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var gm := mesh.surface_get_material(0) as StandardMaterial3D
	if gm:
		if not _mat_cache.has(gm):
			_mat_cache[gm] = _polished(gm)
		mmi.material_override = _mat_cache[gm]
	add_child(mmi)


## Kirschblüten, die im Abendwind fallen
func _build_petals() -> void:
	_petals = GPUParticles3D.new()
	_petals.name = "Bluetenblaetter"
	_petals.amount = 260 if not backdrop else 160
	_petals.lifetime = 10.0
	_petals.preprocess = 10.0
	_petals.local_coords = false
	_petals.visibility_aabb = AABB(Vector3(-25, -30, -25), Vector3(50, 40, 50))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(20.0, 2.0, 20.0)
	pm.direction = Vector3(0.6, -1.0, 0.2)
	pm.spread = 25.0
	pm.initial_velocity_min = 0.4
	pm.initial_velocity_max = 0.9
	pm.gravity = Vector3(0.25, -0.35, 0.05)
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 1.2
	pm.turbulence_noise_scale = 4.0
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.angular_velocity_min = -90.0
	pm.angular_velocity_max = 90.0
	pm.scale_min = 0.6
	pm.scale_max = 1.2
	pm.color = Color(1.0, 0.78, 0.86)
	_petals.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(0.09, 0.06)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _soft_dot()
	m.albedo_color = Color(1.0, 0.8, 0.88)
	m.emission_enabled = true
	m.emission = Color(0.35, 0.18, 0.22)
	quad.material = m
	_petals.draw_pass_1 = quad
	_petals.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_petals)
