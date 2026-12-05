class_name GameSettings
## Einstellungen des Spiels (Pausemenü -> Einstellungen), gespeichert in user://einstellungen.cfg.

const PATH := "user://einstellungen.cfg"
const FPS_CHOICES := [60, 120, 0]   ## 0 = unbegrenzt (mit VSync: Bildwiederholrate des Monitors)

static var volume := 0.8          ## Gesamtlautstärke 0..1
static var fullscreen := false
static var vsync := true
static var mouse_sens := 1.0      ## Faktor auf die Mausempfindlichkeit der Kamera (0.3..2.5)
static var max_fps := 0           ## Bildratenbegrenzung: 60, 120 oder 0 (unbegrenzt)
static var motion_blur := false   ## zeitliche Glättung (TAA + Nebel-Reprojektion) – verschmiert Bewegungen
static var bloom := true          ## Leuchten/Glow der WorldEnvironments
static var _loaded := false


static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	volume = float(cfg.get_value("audio", "volume", volume))
	fullscreen = bool(cfg.get_value("video", "fullscreen", fullscreen))
	vsync = bool(cfg.get_value("video", "vsync", vsync))
	max_fps = int(cfg.get_value("video", "max_fps", max_fps))
	if not FPS_CHOICES.has(max_fps):
		max_fps = 0
	motion_blur = bool(cfg.get_value("video", "motion_blur", motion_blur))
	bloom = bool(cfg.get_value("video", "bloom", bloom))
	mouse_sens = float(cfg.get_value("steuerung", "mouse_sens", mouse_sens))


static func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "volume", volume)
	cfg.set_value("video", "fullscreen", fullscreen)
	cfg.set_value("video", "vsync", vsync)
	cfg.set_value("video", "max_fps", max_fps)
	cfg.set_value("video", "motion_blur", motion_blur)
	cfg.set_value("video", "bloom", bloom)
	cfg.set_value("steuerung", "mouse_sens", mouse_sens)
	cfg.save(PATH)


static func apply() -> void:
	ensure_loaded()
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.0001)))
	AudioServer.set_bus_mute(0, volume <= 0.001)
	var want := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != want:
		DisplayServer.window_set_mode(want)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	# Mit VSync deckelt zusätzlich der Monitor; die Grenze greift, wenn sie darunter liegt.
	Engine.max_fps = max_fps
	var tree := Engine.get_main_loop() as SceneTree
	if tree:
		tree.root.use_taa = motion_blur
		for n in tree.root.find_children("*", "WorldEnvironment", true, false):
			apply_to_node(n)


## Grafik-Einstellungen auf einen (neu hinzugekommenen) Knoten anwenden.
## Das Pausemenü ruft das für jeden Knoten auf, der in den Baum kommt – so gilt es auch nach Szenenwechseln.
static func apply_to_node(node: Node) -> void:
	if node is WorldEnvironment:
		_apply_env((node as WorldEnvironment).environment)
	elif node is Camera3D:
		_apply_env((node as Camera3D).environment)


static func _apply_env(env: Environment) -> void:
	if env == null:
		return
	# Glow nur dort schalten, wo die Szene ihn ursprünglich an hatte.
	if not env.has_meta(&"_orig_glow"):
		env.set_meta(&"_orig_glow", env.glow_enabled)
	env.glow_enabled = bool(env.get_meta(&"_orig_glow")) and bloom
	# Zeitliche Reprojektion des Volumennebels zieht bei Kameradrehungen Schlieren nach.
	env.volumetric_fog_temporal_reprojection_enabled = motion_blur
