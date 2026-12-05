extends SceneTree
## Gibt Größe (AABB) und Knoten der Ostasien-Modelle aus.
## godot --headless --path . -s res://tools/ostasien_dump.gd [-- --tree=torhaus]

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var tree := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--tree="):
			tree = arg.trim_prefix("--tree=")
	for f in DirAccess.get_files_at("res://ostasien/models"):
		if not f.ends_with(".gltf"):
			continue
		if tree != "" and f.get_basename() != tree:
			continue
		var n: Node3D = (load("res://ostasien/models/" + f) as PackedScene).instantiate()
		root.add_child(n)
		if tree != "":
			for c in n.find_children("*", "", true, false):
				var info := ""
				if c is MeshInstance3D:
					var b := (c as MeshInstance3D).global_transform * (c as MeshInstance3D).get_aabb()
					info = "aabb %s %s" % [b.position.snapped(Vector3.ONE * 0.01), b.size.snapped(Vector3.ONE * 0.01)]
				print(n.get_path_to(c), " ", c.get_class(), " ", info)
			n.free()
			continue
		var box := AABB()
		var first := true
		var names := []
		for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			var b := mi.global_transform * mi.get_aabb()
			box = b if first else box.merge(b)
			first = false
			names.append(mi.name)
		var bodies := n.find_children("*", "StaticBody3D", true, false).size()
		print("%-16s pos=%s size=%s bodies=%d %s" % [f.get_basename(), box.position.snapped(Vector3.ONE * 0.01), box.size.snapped(Vector3.ONE * 0.01), bodies, names])
		n.free()
	quit()
