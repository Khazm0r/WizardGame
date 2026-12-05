extends SceneTree
## Rendert die Kampfporträts der Shenlan-Gegner (360 × 480) nach assets/portraits/.
## godot --path . --resolution 360x480 -s res://tools/ostasien_portraits.gd

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.08, 0.05, 0.09)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.6, 0.5, 0.6)
	e.ambient_light_energy = 0.35
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.glow_enabled = true
	env.environment = e
	world.add_child(env)
	# warmes Abendlicht von vorne, Laternenrot von der Seite, goldene Gewitterkante von hinten
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-22, 25, 0)
	key.light_color = Color(1.0, 0.9, 0.8)
	key.light_energy = 0.9
	world.add_child(key)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(-1.2, 1.4, 0.9)
	lamp.light_color = Color(1.0, 0.35, 0.22)
	lamp.light_energy = 1.3
	lamp.omni_range = 4.0
	world.add_child(lamp)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-10, 160, 0)
	rim.light_color = Color(1.0, 0.85, 0.45)
	rim.light_energy = 1.4
	world.add_child(rim)
	var cam := Camera3D.new()
	cam.fov = 32.0
	world.add_child(cam)
	cam.current = true
	# Hintergrund: Abendhimmel mit Laternen-Bokeh
	var bg := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(6, 8)
	bg.mesh = quad
	var sm := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """shader_type spatial; render_mode unshaded;
float h(vec2 p){ return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment(){
	vec2 uv = UV;
	vec3 c = mix(vec3(0.2, 0.09, 0.11), vec3(0.03, 0.025, 0.07), uv.y);
	vec2 g = uv * vec2(7.0, 9.0);
	vec2 id = floor(g);
	float r = h(id);
	vec2 o = vec2(h(id + 3.1), h(id + 7.7)) * 0.6 + 0.2;
	float b = step(0.72, r) * (1.0 - smoothstep(0.08, 0.22, length(fract(g) - o)));
	ALBEDO = c + vec3(1.0, 0.45, 0.25) * b * 0.3 * (1.0 - uv.y * 0.5);
}"""
	sm.shader = sh
	bg.material_override = sm
	bg.position = Vector3(0, 1.4, -2.5)
	world.add_child(bg)

	for info: Dictionary in Expedition.ENEMIES_SHENLAN:
		var look: Dictionary = info["look"]
		var ch := ModularCharacter.new()
		ch.body = look["body"]
		ch.outfit = look["outfit"]
		ch.hair = look["hair"]
		ch.tint = look.get("tint", Color(1, 1, 1, 0))
		ch.start_animation = "Idle_Loop"
		world.add_child(ch)
		var head := 1.58 if look["body"] == "Male" else 1.5
		cam.look_at_from_position(Vector3(0.3, head + 0.02, 1.85), Vector3(0, head - 0.12, 0))
		for i in 30:
			await process_frame
		await RenderingServer.frame_post_draw
		var path := "res://assets/portraits/%s.png" % info["portrait"]
		root.get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(path))
		print("Porträt: ", path)
		ch.free()
	quit()
