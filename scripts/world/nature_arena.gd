class_name NatureArena
extends Node3D
## Duellplatz auf einer Waldlichtung – bewusst komponiert statt zufällig gestreut:
##
##  * Arena: festgetretene Erde, umgeben von einem gleichmäßigen Steinring
##  * Weg: führt von der Arena an einem alten Baum vorbei durch ein Tal in den Wald
##  * Alter Baum: Blickfang auf einem kleinen Hügel hinter der Arena
##  * Wiese: Gras nahe der Arena kurz und spärlich (zertrampelt), nach außen dichter und höher
##  * Blumen/Klee: wachsen in Flecken, nicht einzeln verstreut
##  * Wald: geschlossener Rand um die Lichtung; Laubbäume unten, Kiefern auf den Hügeln
##  * Farne, Pilze, große Pflanzen: nur im Schatten an Baumstämmen
##  * Felsen: wenige Felsgruppen mit Büschen, keine Einzelsteine überall
##  * Übungsecke: Bank, Übungspuppe, Waffenständer, Fass und Kiste am Arenarand
##
## Alles ist über "world_seed" reproduzierbar.

const NATURE := "res://Game/Stylized Nature MegaKit[Standard]/glTF/"
const PROPS := "res://Game/Fantasy Props MegaKit[Standard]/Exports/glTF/"
const VILLAGE := "res://Game/Medieval Village MegaKit[Standard]/Medieval Village MegaKit[Standard]/glTF/"

@export var world_seed := 7
@export var arena_radius := 6.0          ## flacher Erdplatz (Zauberkreis liegt darin)
@export var meadow_radius := 16.0        ## bis hier offene Wiese, dahinter Wald
@export var terrain_size := 180.0
@export var terrain_resolution := 180
@export var hill_height := 9.0
## Kameraposition – der Blick von hier auf die Arena bleibt frei.
@export var view_from := Vector3(8.8, 3.3, 6.6)
## Richtung (Grad, 0 = +X, 90 = +Z), in die der Weg die Arena verlässt.
@export var path_angle_deg := 180.0
## Standort des alten Baums (Blickfang).
@export var landmark_pos := Vector2(-12.5, -11.0)

var noise := FastNoiseLite.new()
var patch := FastNoiseLite.new()
var rng := RandomNumberGenerator.new()
var _scenes := {}
var _batches := {}                 # Name -> Array[Transform3D] für MultiMesh
var _blockers: Array[Vector3] = [] # x, z, Radius großer Objekte
var _trunks: Array[Vector2] = []
var _path_dir := Vector2.LEFT
var _away := Vector2.LEFT
var _cam := Vector2.ZERO


func _ready() -> void:
	rng.seed = world_seed
	noise.seed = world_seed
	noise.frequency = 0.02
	noise.fractal_octaves = 3
	patch.seed = world_seed + 11
	patch.frequency = 0.09
	_path_dir = Vector2.from_angle(deg_to_rad(path_angle_deg))
	_cam = Vector2(view_from.x, view_from.z)
	_away = -_cam.normalized()

	_build_terrain()
	_build_arena_ring()
	_build_path()
	_build_landmark()
	_build_training_corner()
	_build_rock_groups()
	_build_forest()
	_build_meadow()
	_flush_batches()


# ================================================================ Gelände

func _n01(n: FastNoiseLite, x: float, z: float) -> float:
	return n.get_noise_2d(x, z) * 0.5 + 0.5


func _path_offset(along: float) -> float:
	return sin(maxf(along - arena_radius, 0.0) * 0.1) * 3.5


## Abstand zur Wegmitte (INF, wenn der Punkt nicht am Weg liegt).
func _path_dist(p: Vector2) -> float:
	var along := p.dot(_path_dir)
	if along < arena_radius - 1.5:
		return INF
	return absf(p.dot(_path_dir.orthogonal()) - _path_offset(along))


func _path_mask(p: Vector2, width: float) -> float:
	return 1.0 - smoothstep(width * 0.6, width, _path_dist(p))


func _path_point(along: float, side := 0.0) -> Vector2:
	return _path_dir * along + _path_dir.orthogonal() * (_path_offset(along) + side)


func height_at(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var r := p.length()
	# Hügel nur hinter der Lichtung (von der Kamera aus gesehen) – vorne bleibt es offen
	var back := smoothstep(-0.5, 0.6, p.normalized().dot(_away)) if r > 0.01 else 0.0
	var rise := smoothstep(meadow_radius + 2.0, meadow_radius + 32.0, r)
	var hills := rise * (1.5 + hill_height * _n01(noise, x, z)) * lerpf(0.2, 1.0, back)
	hills *= 1.0 - 0.9 * _path_mask(p, 7.0)  # der Weg verläuft durch ein Tal
	var mound := 1.6 * exp(-p.distance_squared_to(landmark_pos) / 50.0)
	var bumps := patch.get_noise_2d(x, z) * 0.12 * smoothstep(arena_radius, arena_radius + 4.0, r)
	# Der Erdplatz bleibt exakt eben (Höhe 0), sonst schneidet z. B. der Hügel des
	# alten Baums in den flach aufgelegten Zauberkreis.
	var flat := smoothstep(arena_radius + 0.2, arena_radius + 3.5, r)
	return (hills + mound + bumps) * flat


func _dirt_at(p: Vector2) -> float:
	var edge := p.length() + patch.get_noise_2d(p.x * 2.0, p.y * 2.0) * 0.5
	var arena := 1.0 - smoothstep(arena_radius - 0.8, arena_radius + 0.9, edge)
	return maxf(arena, _path_mask(p, 1.9))


func _forest_at(p: Vector2) -> float:
	return smoothstep(meadow_radius - 1.0, meadow_radius + 7.0, p.length()) * (1.0 - _path_mask(p, 4.0))


func _color_at(p: Vector2) -> Color:
	var n := _n01(patch, p.x, p.y)
	var meadow := Color(0.36, 0.6, 0.2).lerp(Color(0.55, 0.7, 0.25), n)
	var forest_floor := Color(0.2, 0.37, 0.16).lerp(Color(0.27, 0.4, 0.17), n)
	var dirt := Color(0.6, 0.48, 0.33).lerp(Color(0.5, 0.41, 0.29), n)
	var c := meadow.lerp(forest_floor, _forest_at(p) * 0.8)
	return c.lerp(dirt, _dirt_at(p) * 0.9)


func _build_terrain() -> void:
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
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 1.0
	var mi := MeshInstance3D.new()
	mi.name = "Terrain"
	mi.mesh = st.commit()
	mi.material_override = mat
	add_child(mi)


# ================================================================ Arena, Weg, Blickfang

## Gleichmäßiger Steinring – wirkt gesetzt, nicht zufällig. Lücke am Wegeingang.
func _build_arena_ring() -> void:
	var count := 14
	for i in count:
		var p := Vector2.from_angle(TAU * i / count + 0.22) * (arena_radius + 0.9)
		if _path_dist(p) < 2.2 or _in_view(p, 1.2):
			continue
		_place(NATURE, "Rock_Medium_%d" % (i % 3 + 1), p, 0.3, rng.randf() * TAU, -0.12)


func _build_path() -> void:
	var stones := ["RockPath_Round_Small_1", "RockPath_Round_Small_2", "RockPath_Round_Small_3",
		"RockPath_Round_Thin", "RockPath_Round_Wide"]
	var pebbles := ["Pebble_Round_1", "Pebble_Round_2", "Pebble_Round_3", "Pebble_Round_4"]
	var along := arena_radius - 0.2
	while along < 70.0:
		var p := _path_point(along, rng.randf_range(-0.3, 0.3))
		_place(NATURE, stones[rng.randi() % stones.size()], p, rng.randf_range(0.75, 0.9), rng.randf() * TAU, -0.04)
		# Kiesel am Wegrand
		for s: float in [-1.0, 1.0]:
			if rng.randf() < 0.6:
				_queue(pebbles[rng.randi() % pebbles.size()], _path_point(along + rng.randf(), s * rng.randf_range(1.0, 1.5)), rng.randf_range(0.8, 1.3))
		along += rng.randf_range(1.35, 1.75)

	# Holzzaun fasst den Weg am Eingang zur Arena ein
	var fence_rot := -_path_dir.angle()
	for s: float in [-1.0, 1.0]:
		for k in 3:
			var a := arena_radius + 2.2 + k * 2.05
			var fp := _path_point(a, s * 2.1)
			_place(VILLAGE, "Prop_WoodenFence_Single", fp, 1.0, fence_rot, 0.0)
			_blockers.append(Vector3(fp.x, fp.y, 1.2))


func _build_landmark() -> void:
	_place(NATURE, "TwistedTree_1", landmark_pos, 0.8, 0.6, -0.3)
	_blockers.append(Vector3(landmark_pos.x, landmark_pos.y, 5.0))
	_trunks.append(landmark_pos)
	# Blumen und Pilze am Fuß des alten Baums
	_flower_patch(landmark_pos + Vector2(3.2, 2.2), "Flower_3_Group", 22, 1.6)
	_flower_patch(landmark_pos + Vector2(-1.0, 4.0), "Flower_4_Group", 18, 1.4)
	for i in 7:
		_queue("Mushroom_Common", landmark_pos + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(1.6, 2.6), rng.randf_range(0.8, 1.3))


## Übungsecke hinter der Arena: Bank mit Blick auf den Kreis, Puppe, Waffenständer.
func _build_training_corner() -> void:
	var side := _path_dir.orthogonal()
	if side.dot(_away) < 0.0:
		side = -side
	# seitlich hinter der Arena, auf der vom Weg abgewandten Seite
	var center := (side * 0.85 - _path_dir * 0.5).normalized() * (arena_radius + 3.0)
	var face := func(n: Node3D) -> void:
		n.look_at(Vector3(0, n.position.y, 0), Vector3.UP, true)
	var tangent := center.normalized().orthogonal()
	face.call(_place(PROPS, "Bench", center, 1.0, 0.0))
	face.call(_place(PROPS, "Dummy", center + tangent * 3.4 - center.normalized() * 0.6, 1.0, 0.0))
	face.call(_place(PROPS, "WeaponStand", center - tangent * 3.0 + center.normalized() * 0.3, 1.0, 0.0))
	_place(PROPS, "Barrel", center - tangent * 4.4 + center.normalized() * 0.5, 1.0, 0.4)
	_place(PROPS, "Crate_Wooden", center - tangent * 4.6 + center.normalized() * 1.7, 0.8, 0.3)
	_blockers.append(Vector3(center.x, center.y, 5.5))


## Wenige Felsgruppen: ein großer Fels, kleinere daneben, Büsche und Pflanzen drumherum.
func _build_rock_groups() -> void:
	var tries := 0
	var made := 0
	while made < 4 and tries < 200:
		tries += 1
		var c := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(meadow_radius - 4.0, meadow_radius + 6.0)
		if not _is_free(c, 6.0) or _in_view(c, 7.0) or _path_dist(c) < 6.0:
			continue
		made += 1
		_blockers.append(Vector3(c.x, c.y, 4.5))
		_place(NATURE, "Rock_Medium_%d" % (made % 3 + 1), c, rng.randf_range(1.5, 2.1), rng.randf() * TAU, -0.2)
		for i in 3:
			var q := c + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(2.6, 3.8)
			_place(NATURE, "Rock_Medium_%d" % (rng.randi() % 3 + 1), q, rng.randf_range(0.45, 0.9), rng.randf() * TAU, -0.15)
		for i in 3:
			var q := c + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(3.0, 4.6)
			_place(NATURE, "Bush_Common" if i else "Bush_Common_Flowers", q, rng.randf_range(0.6, 0.9), rng.randf() * TAU, -0.1)
		for i in 8:
			var q := c + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(2.2, 4.2)
			_queue(["Plant_1", "Plant_7_Big"][i % 2], q, rng.randf_range(0.6, 0.9))


# ================================================================ Wald

func _build_forest() -> void:
	var common := ["CommonTree_1", "CommonTree_2", "CommonTree_3", "CommonTree_4", "CommonTree_5"]
	var pines := ["Pine_1", "Pine_2", "Pine_3", "Pine_4", "Pine_5"]
	var placed := 0
	var tries := 0
	while placed < 420 and tries < 14000:
		tries += 1
		var r := sqrt(rng.randf_range(pow(meadow_radius - 1.0, 2), pow(62.0, 2)))
		var p := Vector2.from_angle(rng.randf() * TAU) * r
		if rng.randf() > _forest_at(p) or _path_dist(p) < 3.5:
			continue
		if _in_view(p, 6.0) or p.distance_to(_cam) < 11.0 or not _is_free(p, 2.6):
			continue
		var h := height_at(p.x, p.y)
		# Kiefern stehen auf den Hügeln, Laubbäume unten am Wiesenrand
		var pine_chance := smoothstep(2.0, 5.5, h)
		var names := pines if rng.randf() < pine_chance else common
		_place(NATURE, names[rng.randi() % names.size()], p, rng.randf_range(0.9, 1.35), rng.randf() * TAU, -0.2)
		_blockers.append(Vector3(p.x, p.y, 1.0))
		_trunks.append(p)
		placed += 1

	# Unterholz: Farne, große Pflanzen, Pilze und Büsche nur bei Bäumen
	for t in _trunks:
		if t.length() > 40.0:
			continue
		var roll := rng.randf()
		var q := t + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(1.4, 2.4)
		if _path_dist(q) < 2.0 or q.length() < meadow_radius - 3.0:
			continue
		if roll < 0.3:
			_place(NATURE, "Fern_1", q, rng.randf_range(0.17, 0.24), rng.randf() * TAU, -0.1)
		elif roll < 0.45:
			_place(NATURE, "Plant_1_Big", q, rng.randf_range(0.35, 0.5), rng.randf() * TAU, 0.0)
		elif roll < 0.7:
			_place(NATURE, "Bush_Common", q, rng.randf_range(0.6, 1.0), rng.randf() * TAU, -0.1)
		elif roll < 0.85:
			for i in rng.randi_range(2, 4):
				_queue("Mushroom_Common", t + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.6, 1.1), rng.randf_range(0.8, 1.4))


# ================================================================ Wiese

func _build_meadow() -> void:
	var short_grass := ["Grass_Common_Short", "Grass_Wispy_Short"]
	var tall_grass := ["Grass_Common_Tall", "Grass_Wispy_Tall"]
	for i in 26000:
		var r := sqrt(rng.randf_range(pow(arena_radius, 2), pow(58.0, 2)))
		var p := Vector2.from_angle(rng.randf() * TAU) * r
		var density := (1.0 - smoothstep(0.15, 0.5, _dirt_at(p)))
		density *= lerpf(0.15, 1.0, smoothstep(arena_radius + 0.5, meadow_radius - 2.0, r))  # zertrampelt nahe der Arena
		density *= lerpf(0.3, 1.0, smoothstep(0.3, 0.6, _n01(patch, p.x + 40.0, p.y)))        # fleckig
		density *= lerpf(1.0, 0.45, _forest_at(p))                                           # im Waldschatten weniger
		if rng.randf() > density or p.distance_to(_cam) < 3.5:
			continue
		var far := smoothstep(arena_radius + 2.0, meadow_radius + 4.0, r)
		var names := tall_grass if rng.randf() < far * 0.8 else short_grass
		_queue(names[rng.randi() % 2], p, lerpf(0.26, 0.6, far) * rng.randf_range(0.85, 1.2))

	# Blumen- und Kleeflecken auf der offenen Wiese
	var kinds := ["Flower_3_Group", "Flower_4_Group", "Flower_3_Single", "Flower_4_Single"]
	var made := 0
	var tries := 0
	while made < 12 and tries < 400:
		tries += 1
		var c := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(arena_radius + 3.0, meadow_radius + 2.0)
		if _path_dist(c) < 3.0 or not _is_free(c, 2.5):
			continue
		if made < 8:
			_flower_patch(c, kinds[made % kinds.size()], rng.randi_range(14, 24), rng.randf_range(1.2, 2.0))
		else:
			for i in 26:
				_queue(["Clover_1", "Clover_2"][i % 2], c + _gauss2(1.6), rng.randf_range(0.3, 0.45))
		made += 1


func _flower_patch(center: Vector2, kind: String, count: int, radius: float) -> void:
	for i in count:
		var q := center + _gauss2(radius)
		if _dirt_at(q) < 0.3:
			_queue(kind, q, rng.randf_range(0.3, 0.45))
	for i in count / 3:
		_queue("Petal_%d" % (rng.randi() % 3 + 1), center + _gauss2(radius * 1.2), rng.randf_range(0.5, 0.8))


# ================================================================ Helfer

func _gauss2(sigma: float) -> Vector2:
	return Vector2(rng.randfn(0.0, sigma), rng.randfn(0.0, sigma))


## Liegt p im Sichtkorridor zwischen Kamera und Arena?
func _in_view(p: Vector2, margin: float) -> bool:
	var seg := Geometry2D.get_closest_point_to_segment(p, Vector2.ZERO, _cam * 1.5)
	return p.distance_to(seg) < margin


func _is_free(p: Vector2, radius: float) -> bool:
	for b in _blockers:
		if Vector2(b.x, b.y).distance_to(p) < radius + b.z:
			return false
	return true


func _scene(dir: String, n: String) -> PackedScene:
	var key := dir + n
	if not _scenes.has(key):
		_scenes[key] = load(dir + n + ".gltf")
	return _scenes[key]


func _place(dir: String, n: String, p: Vector2, s: float, rot: float, sink := 0.0) -> Node3D:
	var inst: Node3D = _scene(dir, n).instantiate()
	inst.position = Vector3(p.x, height_at(p.x, p.y) + sink * s, p.y)
	inst.rotation.y = rot
	inst.scale = Vector3.ONE * s
	add_child(inst)
	return inst


## Merkt eine kleine Pflanze/einen Kiesel für gebündeltes Rendern vor.
func _queue(n: String, p: Vector2, s: float) -> void:
	if not _batches.has(n):
		_batches[n] = []
	var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s)
	_batches[n].append(Transform3D(b, Vector3(p.x, height_at(p.x, p.y) - 0.02, p.y)))


func _flush_batches() -> void:
	for n: String in _batches:
		var transforms: Array = _batches[n]
		var src: Node3D = _scene(NATURE, n).instantiate()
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
			mm.instance_count = transforms.size()
			for i in transforms.size():
				mm.set_instance_transform(i, transforms[i] * local)
			var mmi := MultiMeshInstance3D.new()
			mmi.name = n
			mmi.multimesh = mm
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mmi)
		src.free()
