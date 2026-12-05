extends SceneTree
## Listet Meshes, Materialnamen und Größen der Viking-FBX-Modelle (nur zur Analyse).

func _init() -> void:
	for f in DirAccess.get_files_at("res://viking/models"):
		if not f.ends_with(".fbx"):
			continue
		var ps: PackedScene = load("res://viking/models/" + f)
		var root: Node3D = ps.instantiate()
		print("== ", f)
		_dump(root, root, "  ")
		root.free()
	quit()


func _dump(root: Node3D, n: Node, ind: String) -> void:
	for c in n.get_children():
		if c is MeshInstance3D:
			var mi := c as MeshInstance3D
			var aabb := _global_aabb(root, mi)
			var mats := []
			for i in mi.mesh.get_surface_count():
				var m := mi.mesh.surface_get_material(i)
				mats.append(m.resource_name if m else "<null>")
				if m is BaseMaterial3D and (m as BaseMaterial3D).albedo_texture:
					mats.append("tex:" + (m as BaseMaterial3D).albedo_texture.resource_path)
			print(ind, mi.name, " pos=", aabb.position.snapped(Vector3.ONE * 0.01), " size=", aabb.size.snapped(Vector3.ONE * 0.01), " mats=", mats)
		elif c is Node3D:
			var t := (c as Node3D).transform
			print(ind, c.name, " [", c.get_class(), "] scale=", t.basis.get_scale().snapped(Vector3.ONE * 0.001), " pos=", t.origin.snapped(Vector3.ONE * 0.01))
		_dump(root, c, ind + "  ")


func _global_aabb(root: Node3D, mi: MeshInstance3D) -> AABB:
	var xf := Transform3D.IDENTITY
	var node: Node = mi
	while node and node != root:
		xf = (node as Node3D).transform * xf
		node = node.get_parent()
	return xf * mi.mesh.get_aabb()
