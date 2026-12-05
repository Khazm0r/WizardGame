class_name VikingKit
## Baukasten aus dem "Viking building KitBash"-Paket (FBX + Substance-PBR-Texturen).
##
## Die FBX-Dateien bringen keine brauchbaren Materialien mit (sie verweisen auf
## Texturdateien neben dem Modell, die es so nicht gibt). Darum werden die Materialien
## hier von Hand gebaut: BaseColor, Normal, Roughness und Metallic je Materialname.
##
## Jede Datei ist eine kleine Szene (Gebäude + Fässer, Schilde … davor), weit weg vom
## Ursprung. building() verschiebt sie so, dass die Mitte des Hauses auf (0, 0, 0) steht;
## die Vorderseite (Tür, Deko) zeigt dann nach +Z.
## piece() holt einzelne Teile (z. B. ein Schild, ein Fass) aus einer Datei.

const MODELS := "res://viking/models/"
const TEX := "res://viking/textures/"

## Materialname in der FBX (normalisiert) -> Textur-Präfix
const MAT_MAP := {
	"BOATBASE": "boat/BOAT_BASE",
	"BOATOTHER": "boat/BOAT_OTHER",
	"BULDING1BASE": "bulding1/BULDING_1BASE",
	"BULDING1OTHER": "bulding1/BULDING_1_OTHER",
	"BULDING2BASE": "bulding2/BULDING_2_BASE.001",
	"BULDING2OTHER": "bulding2/BULDING_2_OTHER",
	"BULDING2ROOF": "bulding2/BULDING_2_ROOF",
	"BULDING3BASE": "bulding3/BULDING_3_BASE",
	"BULDING3ROOF": "bulding3/BULDING_3ROOF.001",
	"BULDING4BASE": "bulding4/BULDING_4_BASE",
	"BULDING4ROOF": "bulding4/BULDING_4_ROOF",
	"BULDING5BASE": "bulding5/BULDING_5_BASE",
	"BULDING5OTHER": "bulding5/BULDING_5_OTHER",
	"BULDING6BASE": "bulding6/BULDING_6_BASE",
	"BULDING6ROOF": "bulding6/BULDING_6_ROOF",
	"BULDING7BASE": "bulding7/BULDING_7_BASE",
	"BULDING7ROOF": "bulding7/BULDING_7_ROOF.001",
	"BULDING8BASE": "bulding8/bulding_8_base",
	"BULDING8ROOF": "bulding8/bulding_8_roof",
	"PROPS": "props/DefaultMaterial",
	"SHILD1": "shild/shild1",
	"SHILD2": "shild/shild2",
	"SHILD3": "shild/shild3",
	"SHILD4": "shild/shild4",
	"TENT": "tent/tent",
}

## Ausnahmen je Mesh: In bulding3 heißen Wand und Dach beide "…ROOF"; die Wand
## (Cylinder_011) bekommt die BASE-Textur.
const MESH_MAT := {
	"bulding3/Cylinder_011": "BULDING3BASE",
}

static var _mats := {}
static var _scenes := {}
## Für Kollision/Platzierung: Grundfläche je Gebäude (lokal, nach dem Verschieben)
static var _footprints := {}


static func _norm(n: String) -> String:
	var s := n.to_upper().replace(" ", "")
	for suffix in [".001", ".002", ".003"]:
		s = s.trim_suffix(suffix)
	return s


static func material(key: String) -> Material:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.resource_name = key
	if MAT_MAP.has(key):
		var p: String = TEX + MAT_MAP[key]
		m.albedo_texture = load(p + "_BaseColor.png")
		m.normal_enabled = true
		m.normal_texture = load(p + "_Normal.png")
		m.normal_scale = 1.0
		m.roughness_texture = load(p + "_Roughness.png")
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		m.roughness = 1.0
		m.metallic_texture = load(p + "_Metallic.png")
		m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		m.metallic = 1.0
		m.metallic_specular = 0.4
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m.cull_mode = BaseMaterial3D.CULL_DISABLED   # Zeltplanen, Segel, Banner sind einseitig
	else:
		push_warning("VikingKit: kein Material für " + key)
		m.albedo_color = Color(0.5, 0.45, 0.4)
	_mats[key] = m
	return m


static func _scene(model: String) -> PackedScene:
	if not _scenes.has(model):
		var path := MODELS + model + ".fbx"
		# gekauftes Paket liegt nicht im Repo: ohne Modelle bleibt Hrimfjord leer statt abzustürzen
		_scenes[model] = load(path) if ResourceLoader.exists(path) else null
	return _scenes[model]


## Alle Meshes einer Datei mit Transformation relativ zur Datei-Wurzel.
static func _meshes(model: String) -> Array:
	var scene := _scene(model)
	if scene == null:
		return []
	var root: Node3D = scene.instantiate()
	var out := []
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var xf := Transform3D.IDENTITY
		var node: Node = mi
		while node and node != root:
			xf = (node as Node3D).transform * xf
			node = node.get_parent()
		out.append({"name": String(mi.name), "mesh": mi.mesh, "xf": xf})
	root.free()
	return out


static func _make_mi(model: String, entry: Dictionary, offset: Transform3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = entry["name"]
	var mesh: Mesh = entry["mesh"]
	mi.mesh = mesh
	mi.transform = offset * (entry["xf"] as Transform3D)
	var forced: String = MESH_MAT.get(model + "/" + entry["name"], "")
	for i in mesh.get_surface_count():
		var src := mesh.surface_get_material(i)
		var key := forced if forced != "" else _norm(src.resource_name if src else "")
		mi.set_surface_override_material(i, material(key))
	return mi


## Ein ganzes Gebäude (mit seiner Deko). Ursprung = Mitte des Hauses am Boden.
## Gibt zusätzlich Metadaten "footprint" (Rect2, lokale Grundfläche des Hauses) mit.
static func building(model: String) -> Node3D:
	var meshes := _meshes(model)
	# das Haus = das größte Mesh mit Gebäude-/Boot-/Zeltmaterial
	var main := AABB()
	var best := 0.0
	for e: Dictionary in meshes:
		var box: AABB = (e["xf"] as Transform3D) * (e["mesh"] as Mesh).get_aabb()
		if box.get_volume() > best:
			best = box.get_volume()
			main = box
	var center := main.get_center()
	var offset := Transform3D(Basis.IDENTITY, Vector3(-center.x, -main.position.y, -center.z))
	var root := Node3D.new()
	root.name = model
	for e: Dictionary in meshes:
		root.add_child(_make_mi(model, e, offset))
	root.set_meta("footprint", Rect2(Vector2(main.position.x - center.x, main.position.z - center.z), Vector2(main.size.x, main.size.z)))
	root.set_meta("height", main.size.y)
	return root


## Einzelne Teile einer Datei als eigenes Objekt (Ursprung = Mitte der Teile am Boden).
static func piece(model: String, names: Array) -> Node3D:
	var picked := []
	var box := AABB()
	var first := true
	for e: Dictionary in _meshes(model):
		if e["name"] in names:
			picked.append(e)
			var b: AABB = (e["xf"] as Transform3D) * (e["mesh"] as Mesh).get_aabb()
			box = b if first else box.merge(b)
			first = false
	var c := box.get_center()
	var offset := Transform3D(Basis.IDENTITY, Vector3(-c.x, -box.position.y, -c.z))
	var root := Node3D.new()
	root.name = model + "_" + str(names[0])
	for e: Dictionary in picked:
		root.add_child(_make_mi(model, e, offset))
	root.set_meta("size", box.size)
	return root
