class_name ModularCharacter
extends Node3D
## Baut eine Figur aus den Quaternius-Teilen zusammen:
## Skelett + Animationen (Universal Animation Library 1 + 2)
## + Kopf der Basisfigur + Outfit + Frisur.
## Alle Teile nutzen dasselbe 65-Knochen-Skelett, deshalb werden ihre Meshes
## einfach an das Skelett der Animationsbibliothek gehängt.

const GAME := "res://Game/"
const BASE_DIR := GAME + "Universal Base Characters[Standard]/Universal Base Characters[Standard]/"
const BODY_DIR := BASE_DIR + "Base Characters/Godot - UE/"
const HAIR_DIR := BASE_DIR + "Hairstyles/Rigged to Head Bone/glTF (Godot -Unreal)/"
const OUTFIT_DIR := GAME + "Modular Character Outfits - Fantasy[Standard]/Modular Character Outfits - Fantasy[Standard]/Exports/glTF (Godot-Unreal)/Outfits/"
const UAL1 := GAME + "Universal Animation Library[Standard]/Universal Animation Library[Standard]/Unreal-Godot/UAL1_Standard.glb"
const UAL2 := GAME + "Universal Animation Library 2[Standard]/Universal Animation Library 2[Standard]/Unreal-Godot/UAL2_Standard.glb"

## Knochen, deren Teilbaum zum Kopf gehört (für das Wegschneiden des Körpers).
const HEAD_BONES := ["Head", "neck_01"]

@export_enum("Male", "Female") var body := "Male"
@export_enum("Ranger", "Peasant", "None") var outfit := "Ranger"
@export_enum("Hair_SimpleParted", "Hair_Long", "Hair_Buns", "Hair_Buzzed", "Hair_BuzzedFemale", "Hair_Beard", "None") var hair := "Hair_SimpleParted"
@export var start_animation := "Idle_Loop"

var skeleton: Skeleton3D
var anim_player: AnimationPlayer


func _ready() -> void:
	build()


func build() -> void:
	for c in get_children():
		c.queue_free()

	# 1) Rig + Animationen aus UAL1
	var rig: Node3D = (load(UAL1) as PackedScene).instantiate()
	rig.name = "Rig"
	add_child(rig)
	skeleton = rig.find_children("*", "Skeleton3D", true, false)[0]
	anim_player = rig.find_children("*", "AnimationPlayer", true, false)[0]
	for mi in skeleton.find_children("*", "MeshInstance3D", false, false):
		mi.queue_free()  # Mannequin-Mesh wird nicht gebraucht

	# 2) Animationen aus UAL2 in dieselbe Bibliothek übernehmen
	var lib := anim_player.get_animation_library(&"")
	var ual2: Node = (load(UAL2) as PackedScene).instantiate()
	var p2: AnimationPlayer = ual2.find_children("*", "AnimationPlayer", true, false)[0]
	for lib_name in p2.get_animation_library_list():
		var lib2 := p2.get_animation_library(lib_name)
		for anim_name in lib2.get_animation_list():
			if not lib.has_animation(anim_name):
				lib.add_animation(anim_name, lib2.get_animation(anim_name))
	ual2.free()

	# 3) Körper (nur Kopf, wenn ein Outfit drüber kommt), Outfit, Frisur
	var has_outfit := outfit != "None"
	_attach(BODY_DIR + "Superhero_%s_FullBody.gltf" % body, has_outfit)
	if has_outfit:
		_attach(OUTFIT_DIR + "%s_%s.gltf" % [body, outfit])
	if hair != "None":
		_attach(HAIR_DIR + hair + ".gltf")

	play(start_animation)


## Spielt eine Animation. Godot entfernt beim Import die Endung "_Loop"
## (und schaltet dafür Wiederholung ein) — beide Schreibweisen funktionieren hier.
func play(anim_name: String, blend := 0.2) -> void:
	var resolved := _resolve(anim_name)
	if resolved != "":
		anim_player.play(resolved, blend)
	else:
		push_warning("Animation nicht gefunden: %s" % anim_name)


func _resolve(anim_name: String) -> String:
	if not anim_player:
		return ""
	for candidate in [anim_name, anim_name.trim_suffix("_Loop"), anim_name + "_Loop"]:
		if anim_player.has_animation(candidate):
			return candidate
	return ""


## Spielt eine Animation einmal ab und wartet, bis sie fertig ist.
func play_once(anim_name: String, blend := 0.15) -> void:
	play(anim_name, blend)
	await anim_player.animation_finished


func get_animation_names() -> PackedStringArray:
	return anim_player.get_animation_list() if anim_player else PackedStringArray()


func _attach(path: String, head_only := false) -> void:
	var part: Node = (load(path) as PackedScene).instantiate()
	for mi: MeshInstance3D in part.find_children("*", "MeshInstance3D", true, false):
		mi.get_parent().remove_child(mi)
		mi.owner = null
		skeleton.add_child(mi)
		mi.skeleton = NodePath("..")
		if head_only and mi.name.to_lower().begins_with("superhero"):
			mi.mesh = _make_head_only(mi)
	part.free()


func _is_head_bone(bone: int) -> bool:
	while bone >= 0:
		if skeleton.get_bone_name(bone) in HEAD_BONES:
			return true
		bone = skeleton.get_bone_parent(bone)
	return false


## Schneidet aus dem Ganzkörper-Mesh alles weg, was nicht an Kopf/Hals hängt.
## (In der Gratisversion sind Kopf und Körper ein einziges Mesh.)
func _make_head_only(mi: MeshInstance3D) -> ArrayMesh:
	var src := mi.mesh
	var skin := mi.skin
	var head_binds := {}
	for b in skin.get_bind_count():
		var bname := skin.get_bind_name(b)
		var bone := skeleton.find_bone(bname) if bname != &"" else skin.get_bind_bone(b)
		if _is_head_bone(bone):
			head_binds[b] = true

	var out := ArrayMesh.new()
	for s in src.get_surface_count():
		var arr := src.surface_get_arrays(s)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		var vcount := verts.size()
		var stride := bones.size() / vcount
		var is_head := PackedByteArray()
		is_head.resize(vcount)
		for v in vcount:
			var w := 0.0
			for k in stride:
				if head_binds.has(bones[v * stride + k]):
					w += weights[v * stride + k]
			is_head[v] = 1 if w > 0.5 else 0
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var keep := PackedInt32Array()
		for t in range(0, idx.size(), 3):
			if is_head[idx[t]] and is_head[idx[t + 1]] and is_head[idx[t + 2]]:
				keep.append_array([idx[t], idx[t + 1], idx[t + 2]])
		if keep.is_empty():
			continue
		arr[Mesh.ARRAY_INDEX] = keep
		for c in [Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3]:
			arr[c] = null  # Zusatzkanäle werden nicht gebraucht und brechen sonst den Neuaufbau
		var flags := Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if stride == 8 else 0
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, flags)
		var mat := mi.get_surface_override_material(s)
		out.surface_set_material(out.get_surface_count() - 1, mat if mat else src.surface_get_material(s))
	return out
