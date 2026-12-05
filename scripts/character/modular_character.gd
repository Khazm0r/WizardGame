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
## Statt der Quaternius-Teile ein fertiges Modell (z. B. von Meshy). Hat es kein Skelett,
## werden die Animationen im Code nachgestellt (Atmen, Ausholen, Rückstoß, Umfallen).
@export var model_path := ""
## Farbvariante der Textur bei Monster-Modellen (1–3; 0 = wie im Modell)
@export var skin := 0
## Farbschleier über der ganzen Figur (z. B. Raureif bei den Nordleuten des Frostjarls); a = Stärke, 0 = aus
@export var tint := Color(1, 1, 1, 0)

## Höhe der Figur in Metern bei Monster-Modellen (0 = menschengroß, Quaternius-Teile)
var figure_height := 0.0

var skeleton: Skeleton3D
var anim_player: AnimationPlayer

signal _move_done
var _model: Node3D          ## nur bei model_path: das Modell
var _rest := Transform3D()  ## Grundhaltung des Modells
var _idle := false
var _t := 0.0
var _move: Tween


func _ready() -> void:
	build()


func build() -> void:
	for c in get_children():
		c.queue_free()
	skeleton = null
	anim_player = null
	_model = null
	_driver = null
	figure_height = 0.0
	if model_path != "":
		_build_model()
		return

	# 1) + 2) Rig mit den Animationen aus UAL1 und UAL2
	_make_rig()

	# 3) Körper (nur Kopf, wenn ein Outfit drüber kommt), Outfit, Frisur
	var has_outfit := outfit != "None"
	_attach(BODY_DIR + "Superhero_%s_FullBody.gltf" % body, has_outfit)
	if has_outfit:
		_attach(OUTFIT_DIR + "%s_%s.gltf" % [body, outfit])
	if hair != "None":
		_attach(HAIR_DIR + hair + ".gltf")
	_apply_tint()

	play(start_animation)


## Farbschleier (tint) als Overlay über alle Meshes: am Rand stärker, leicht leuchtend.
func _apply_tint() -> void:
	if tint.a <= 0.0:
		return
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/character_tint.gdshader")
	mat.set_shader_parameter("tint", tint)
	for mi: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		mi.material_overlay = mat


## Rig der Animationsbibliothek (Skelett + AnimationPlayer) als Kind "Rig" anlegen.
func _make_rig() -> void:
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


## Spielt eine Animation. Godot entfernt beim Import die Endung "_Loop"
## (und schaltet dafür Wiederholung ein) — beide Schreibweisen funktionieren hier.
func play(anim_name: String, blend := 0.2) -> void:
	if _model:
		_proc_play(anim_name)
		return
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
	if _model:
		if _move and _move.is_running():
			await _move_done
		return
	await anim_player.animation_finished


# ---------------------------------------------------------------- Modell ohne Skelett

func _build_model() -> void:
	var ps := load(model_path) as PackedScene
	if ps == null:
		push_warning("Modell nicht gefunden: %s" % model_path)
		return
	var model: Node3D = ps.instantiate()
	model.name = "Model"
	add_child(model)
	if _is_monster(model):
		_build_monster(model)
		return
	_model = model
	# Füße auf den Boden: das Modell ist um seine Mitte herum gebaut
	var box := AABB()
	var first := true
	for mi: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		var t := Transform3D()
		var n: Node = mi
		while n != _model:
			t = (n as Node3D).transform * t
			n = n.get_parent()
		var b := t * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_model.position.y = -box.position.y
	_rest = _model.transform
	_setup_arms()
	set_process(true)
	play(start_animation)


func _process(delta: float) -> void:
	if not _model:
		return
	_pose_arms(delta)
	if not _idle:
		return
	# Atmen und leichtes Schweben in der Grundhaltung
	_t += delta
	var breathe := sin(_t * 1.6)
	_model.transform = _rest
	_model.position.y += 0.03 * (0.5 + 0.5 * breathe)
	_model.rotation.y += 0.03 * sin(_t * 0.7)
	_model.scale = _rest.basis.get_scale() * Vector3(1.0 - 0.008 * breathe, 1.0 + 0.012 * breathe, 1.0 - 0.008 * breathe)


## Die Animationsnamen der Quaternius-Bibliothek als einfache Bewegungen nachstellen.
## Das Modell blickt entlang +Z (nach vorn = zum Gegner).
func _proc_play(anim_name: String) -> void:
	var n := anim_name.to_lower()
	if n.begins_with("idle"):
		_arm_pose = "idle"
		if _move:
			_move.kill()
		var back := create_tween()
		back.tween_property(_model, "transform", _rest, 0.25).set_trans(Tween.TRANS_SINE)
		back.finished.connect(func() -> void: _idle = true)
		return
	_idle = false
	if _move:
		_move.kill()
	_move = create_tween()
	_arm_pose = "enter" if n.contains("enter") else ("shoot" if n.contains("shoot") else ("hit" if n.contains("hit") else ("death" if n.contains("death") else "idle")))
	var fwd := _rest.basis.z.normalized()
	var r := _rest
	var pose := func(lean: float, push: float, lift := 0.0, sq := 1.0) -> Transform3D:
		var t := r
		t.basis = Basis(_rest.basis.x.normalized(), lean) * t.basis
		t.basis = t.basis.scaled(Vector3(1.0 / sqrt(sq), sq, 1.0 / sqrt(sq)))
		t.origin += fwd * push + Vector3.UP * lift
		return t
	match true:
		_ when n.contains("enter"):     # ausholen: zurücklehnen, größer werden
			_move.tween_property(_model, "transform", pose.call(-0.18, -0.15, 0.08, 1.06), 0.45) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_ when n.contains("shoot"):     # wirken: nach vorn stoßen und zurück
			_move.tween_property(_model, "transform", pose.call(0.22, 0.35, 0.0, 0.96), 0.12) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			_move.tween_property(_model, "transform", pose.call(-0.05, 0.0, 0.03, 1.02), 0.3) \
				.set_trans(Tween.TRANS_SINE)
		_ when n.contains("exit"):
			_move.tween_property(_model, "transform", _rest, 0.35).set_trans(Tween.TRANS_SINE)
		_ when n.contains("hit"):       # Rückstoß mit kurzem Zucken
			_move.tween_property(_model, "transform", pose.call(-0.25, -0.3, 0.0, 0.94), 0.08) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			_move.tween_property(_model, "transform", _rest, 0.45) \
				.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		_ when n.contains("death"):     # nach hinten umkippen und einsinken
			_move.tween_property(_model, "transform", pose.call(-0.35, -0.2, 0.1, 1.0), 0.25) \
				.set_trans(Tween.TRANS_SINE)
			var down := pose.call(-1.45, -0.6, 0.0, 0.85) as Transform3D
			_move.tween_property(_model, "transform", down, 0.7) \
				.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		_:
			_move.tween_property(_model, "transform", pose.call(0.1, 0.1), 0.2)
			_move.tween_property(_model, "transform", _rest, 0.3)
	_move.finished.connect(func() -> void: _move_done.emit())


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


# ---------------------------------------------------------------- Monster (Bestiary-Paket)
# Imp, Puglin & Co. haben dieselben Knochennamen wie die Animationsbibliothek (ohne kleinen
# Finger und Endknochen), aber andere Proportionen und eine andere Grundhaltung (bucklig,
# kurze Beine). Ihre Meshes passen deshalb nicht direkt ans Bibliotheks-Skelett. Stattdessen
# läuft das Bibliotheks-Rig unsichtbar mit ("Treiber"), und jede Pose wird Knochen für Knochen
# auf das Monster-Skelett übertragen: Drehung relativ zur Grundhaltung, im Raum des Skeletts.
# So gelten alle Animationen (play/play_once, Überblenden) unverändert auch für Monster.

var _driver: Skeleton3D          ## Skelett der Animationsbibliothek (unsichtbar)
var _rt_map: Array = []          ## je Monster-Knochen: [Knochen, Treiber-Knochen oder -1, Elternknochen]
var _rt_src_inv: Array = []      ## je Eintrag: Inverse der Grundhaltung (global) des Treiber-Knochens
var _rt_dst_rest: Array = []     ## je Eintrag: Grundhaltung (global) des Monster-Knochens
var _rt_global: Array = []       ## je Monster-Knochen: zuletzt berechnete globale Pose
var _rt_pelvis := -1             ## Hüftknochen des Monsters (trägt die Bewegung im Raum)
var _rt_ratio := 1.0             ## Hüfthöhe Monster / Hüfthöhe Bibliothek
var _rt_feet: Array = []         ## [Monster-Knochen, Treiber-Knochen] der Füße und Ballen


## Rechnet eine Höhe, die für eine menschengroße Figur gedacht ist (Brust 1.2, über dem
## Kopf 2.0 …), auf diese Figur um. Menschen (Quaternius-Teile) bleiben unverändert.
func fit_height(h: float) -> float:
	if figure_height <= 0.0:
		return h
	return h * clampf(figure_height * scale.y / 1.83, 0.55, 1.8)


func _is_monster(model: Node) -> bool:
	var found := model.find_children("*", "Skeleton3D", true, false)
	if found.is_empty():
		return false
	var sk: Skeleton3D = found[0]
	return sk.find_bone("pelvis") >= 0 and sk.find_bone("upperarm_l") >= 0 and sk.find_bone("thigh_l") >= 0


func _build_monster(model: Node3D) -> void:
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		figure_height = maxf(figure_height, mi.get_aabb().end.y)
	_apply_skin(model)
	_make_rig()
	_driver = skeleton
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0]

	_rt_map = []
	_rt_src_inv = []
	_rt_dst_rest = []
	_rt_global = []
	_rt_feet = []
	_rt_pelvis = skeleton.find_bone("pelvis")
	for b in skeleton.get_bone_count():
		var src := _driver.find_bone(skeleton.get_bone_name(b))
		_rt_map.append([b, src, skeleton.get_bone_parent(b)])
		_rt_src_inv.append(_driver.get_bone_global_rest(src).basis.orthonormalized().inverse() if src >= 0 else Basis())
		_rt_dst_rest.append(skeleton.get_bone_global_rest(b))
		_rt_global.append(skeleton.get_bone_global_rest(b))
	var src_pelvis := _driver.find_bone("pelvis")
	var src_h := _driver.get_bone_global_rest(src_pelvis).origin.y
	_rt_ratio = skeleton.get_bone_global_rest(_rt_pelvis).origin.y / src_h if src_h > 0.01 else 1.0
	for bone_name: String in ["foot_l", "foot_r", "ball_l", "ball_r"]:
		var fb := skeleton.find_bone(bone_name)
		var sb := _driver.find_bone(bone_name)
		if fb >= 0 and sb >= 0:
			_rt_feet.append([fb, sb])
	anim_player.mixer_applied.connect(_retarget)
	play(start_animation)
	anim_player.advance(0.0)   # sofort in der richtigen Pose stehen, nicht einen Frame in T-Pose


## Farbvariante: T_<Monster>_BaseColor_<skin>.png aus dem Textures-Ordner des Pakets
## (Leuchten, Normal- und ORM-Textur bleiben die des Modells).
func _apply_skin(model: Node3D) -> void:
	if skin <= 0:
		return
	var kit := model_path.get_base_dir().get_base_dir().get_base_dir()
	var tex_path := "%s/Textures/T_%s_BaseColor_%d.png" % [kit, model_path.get_file().get_basename(), skin]
	if not ResourceLoader.exists(tex_path):
		push_warning("Farbvariante nicht gefunden: %s" % tex_path)
		return
	var tex: Texture2D = load(tex_path)
	var copies := {}
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(s) as BaseMaterial3D
			if mat == null:
				continue
			if not copies.has(mat):
				var copy := mat.duplicate() as BaseMaterial3D
				copy.albedo_texture = tex
				copies[mat] = copy
			mi.set_surface_override_material(s, copies[mat])


## Pose des Treibers auf das Monster übertragen (nach jedem Animationsschritt).
func _retarget() -> void:
	if _driver == null or skeleton == null:
		return
	for i in _rt_map.size():
		var e: Array = _rt_map[i]
		var b: int = e[0]
		var src: int = e[1]
		var parent: int = e[2]
		var pg: Transform3D = _rt_global[parent] if parent >= 0 else Transform3D()
		var rest_local := skeleton.get_bone_rest(b)
		var g := pg * rest_local
		if src >= 0:
			var sg := _driver.get_bone_global_pose(src)
			# Drehung gegenüber der Grundhaltung, im Skelett-Raum
			g.basis = sg.basis.orthonormalized() * (_rt_src_inv[i] as Basis) * (_rt_dst_rest[i] as Transform3D).basis
			if b == _rt_pelvis:
				# Hüfte: Bewegung im Raum, auf die Beinlänge des Monsters umgerechnet
				var src_rest := _driver.get_bone_global_rest(src).origin
				g.origin = (_rt_dst_rest[i] as Transform3D).origin + (sg.origin - src_rest) * _rt_ratio
				skeleton.set_bone_pose_position(b, pg.affine_inverse() * g.origin)
			skeleton.set_bone_pose_rotation(b, (pg.basis.inverse() * g.basis).get_rotation_quaternion())
		_rt_global[b] = g
	_ground_feet()


## Füße auf den Boden: die Beine des Monsters sind anders gebaut, darum die Hüfte so
## nachführen, dass der tiefste Fußknochen so hoch steht wie beim Treiber (umgerechnet).
func _ground_feet() -> void:
	if _rt_feet.is_empty() or _rt_pelvis < 0:
		return
	var low := INF
	var want := INF
	for f: Array in _rt_feet:
		var rest_y: float = (_rt_dst_rest[f[0]] as Transform3D).origin.y
		low = minf(low, (_rt_global[f[0]] as Transform3D).origin.y - rest_y)
		want = minf(want, (_driver.get_bone_global_pose(f[1]).origin.y - _driver.get_bone_global_rest(f[1]).origin.y) * _rt_ratio)
	var shift := want - low
	if absf(shift) < 0.0005:
		return
	var parent := skeleton.get_bone_parent(_rt_pelvis)
	var pg: Transform3D = _rt_global[parent] if parent >= 0 else Transform3D()
	var g: Transform3D = _rt_global[_rt_pelvis]
	g.origin.y += shift
	skeleton.set_bone_pose_position(_rt_pelvis, pg.affine_inverse() * g.origin)


# ---------------------------------------------------------------- Armhaltung (Modell mit Skelett)

## Richtungen der Arme je Haltung, im Raum der Figur (+X = ihre linke Seite, +Z = vorn).
## [Oberarm, Unterarm] des linken Arms; der rechte ist gespiegelt.
const ARM_POSES := {
	"idle": [Vector3(0.3, -0.95, 0.0), Vector3(0.18, -0.9, 0.4)],
	"enter": [Vector3(0.75, 0.55, -0.2), Vector3(0.35, 0.9, 0.2)],
	"shoot": [Vector3(0.3, 0.1, 0.95), Vector3(0.05, 0.2, 1.0)],
	"hit": [Vector3(0.85, -0.3, -0.4), Vector3(0.7, -0.6, 0.2)],
	"death": [Vector3(0.8, -0.5, 0.1), Vector3(0.8, -0.5, 0.2)],
}
var _arm_pose := "idle"
var _arm_bones: Array = []     ## [[Knochen, Kind, Seite(+1 links, -1 rechts), Teil(0 Ober-, 1 Unterarm)], ...]
var _arm_dirs: Array = []      ## aktuelle Richtung je Eintrag


func _setup_arms() -> void:
	_arm_bones = []
	_arm_dirs = []
	var found := _model.find_children("*", "Skeleton3D", true, false)
	if found.is_empty():
		return
	skeleton = found[0]
	for row: Array in [["LeftArm", "LeftForeArm", 1.0, 0], ["LeftForeArm", "LeftHand", 1.0, 1],
			["RightArm", "RightForeArm", -1.0, 0], ["RightForeArm", "RightHand", -1.0, 1]]:
		var b := skeleton.find_bone(row[0])
		var c := skeleton.find_bone(row[1])
		if b < 0 or c < 0:
			_arm_bones = []
			return
		_arm_bones.append([b, c, row[2], row[3]])
		var d: Vector3 = ARM_POSES["idle"][row[3]]
		_arm_dirs.append(Vector3(d.x * row[2], d.y, d.z).normalized())


func _pose_arms(delta: float) -> void:
	if _arm_bones.is_empty():
		return
	# Figur-Raum -> Skelett-Raum
	var to_sk := (global_transform.basis.orthonormalized().inverse() * skeleton.global_transform.basis.orthonormalized()).inverse()
	var sway := 0.04 * sin(_t * 1.3) if _idle else 0.0
	for i in _arm_bones.size():
		var e: Array = _arm_bones[i]
		var d: Vector3 = ARM_POSES[_arm_pose][e[3]]
		var target := Vector3(d.x * e[2], d.y, d.z + sway).normalized()
		_arm_dirs[i] = (_arm_dirs[i] as Vector3).slerp(target, clampf(delta * 9.0, 0.0, 1.0)).normalized()
		var bone: int = e[0]
		var parent := skeleton.get_bone_parent(bone)
		var pg := skeleton.get_bone_global_pose(parent).basis.orthonormalized() if parent >= 0 else Basis()
		var rest_g := pg * skeleton.get_bone_rest(bone).basis.orthonormalized()
		var cur := (rest_g * skeleton.get_bone_rest(e[1]).origin).normalized()
		var want := (to_sk * (_arm_dirs[i] as Vector3)).normalized()
		var g := Basis(Quaternion(cur, want)) * rest_g
		skeleton.set_bone_pose_rotation(bone, (pg.inverse() * g).get_rotation_quaternion())
