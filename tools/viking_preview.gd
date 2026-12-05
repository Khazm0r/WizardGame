extends SceneTree
## Vorschaubilder aller Viking-Modelle (prüft, ob die Materialien stimmen).
## godot --path . -s res://tools/viking_preview.gd -- --out=C:/pfad/praefix

var out := "user://viking_preview"


func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	_run.call_deferred()


func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.6, 0.68)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.7, 0.75, 0.85)
	env.environment.ambient_light_energy = 0.6
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 35, 0)
	sun.shadow_enabled = true
	world.add_child(sun)
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.current = true
	var models := ["bulding1", "bulding2", "bulding3", "bulding4", "bulding5", "bulding6", "bulding7", "bulding8", "boat", "tent"]
	for m: String in models:
		var b := VikingKit.building(m)
		world.add_child(b)
		var fp: Rect2 = b.get_meta("footprint")
		var r := maxf(fp.size.x, fp.size.y) * 1.1 + 4.0
		cam.look_at_from_position(Vector3(r * 0.8, r * 0.55, r * 1.1), Vector3(0, b.get_meta("height") * 0.4, 0))
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png("%s_%s.png" % [out, m])
		print(m, " footprint=", fp, " h=", b.get_meta("height"))
		b.free()
	# alle Einzelteile der props-Datei auf einmal
	var p := VikingKit.building("props")
	world.add_child(p)
	cam.look_at_from_position(Vector3(22, 9, 0), Vector3(0, 0.5, 0))
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("%s_props.png" % out)
	for c: Node3D in p.get_children():
		print("prop ", c.name, " at ", c.position.snapped(Vector3.ONE * 0.01))
	quit()
