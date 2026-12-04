extends CanvasLayer
## Aetherwake-Ladebildschirm.
## Wird vom Autoload SceneLoader erzeugt – nicht direkt instanzieren.
## Texte, Farben und Zeiten kannst du hier oben anpassen.

signal finished(success: bool)

# ---------------------------------------------------------------- Anpassbar --

## Tipps, die rotieren. cls: 0 = Pyromancer, 1 = Chronomancer, 2 = Necromancer, -1 = allgemein
## (Platzhalter-Lore – ersetzt sie durch eure echten Tipps.)
const TIPS := [
	{"cls": 0, "text": "Wer zögert, verbrennt. Wer angreift, brennt heller."},
	{"cls": 1, "text": "Manchmal ist die beste Runde die, die zweimal passiert."},
	{"cls": 2, "text": "Jeder gefallene Feind ist ein Verbündeter, der es noch nicht weiß."},
	{"cls": -1, "text": "Jede Klasse ist übermächtig – nur eben auf ihre eigene Art."},
	{"cls": -1, "text": "Der Aether erinnert sich an jeden Zauber, den du je gewirkt hast."},
]
const CLASS_NAMES := ["Pyromancer", "Chronomancer", "Necromancer"]
const CLASS_COLORS := [Color(1.0, 0.50, 0.24), Color(1.0, 0.82, 0.42), Color(0.45, 1.0, 0.62)]
const GENERAL_TIP_TITLE := "Weisheit des Aethers"

## Statuszeilen – wechseln mit dem Fortschritt
const STATUS_LINES := [
	"Aether wird gebündelt",
	"Runen werden kalibriert",
	"Zeitlinien werden synchronisiert",
	"Glut wird entfacht",
	"Seelen werden gezählt",
	"Die Welt erwacht",
]

const TITLE := "AETHERWAKE"
const TIP_INTERVAL := 5.0  # Sekunden pro Tipp
const FADE_TIME := 0.45    # Ein-/Ausblenden

## Layout (Anteil der Bildschirmhöhe) – Shader nutzt dieselben Werte
const CIRCLE_Y := 0.36
const TITLE_Y := 0.665

# -------------------------------------------------------------------------- #

const MagicCircle := preload("magic_circle.gd")
const AetherBar := preload("aether_bar.gd")
const BG_SHADER := preload("aether_background.gdshader")

## Wie lange der Balken mindestens braucht. Wird vom SceneLoader gesetzt.
var min_duration := 2.0

var _path := ""
var _shown := 0.0
var _real := 0.0
var _done := false
var _tip_index := 0
var _tip_timer := 0.0

var _root: Control
var _bg: ColorRect
var _particles: CPUParticles2D
var _circle: MagicCircle
var _title: Label
var _title_font: FontVariation
var _status: Label
var _status_font: FontVariation
var _bar: AetherBar
var _tip_head: Label
var _tip_head_font: FontVariation
var _tip_text: Label


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	get_viewport().size_changed.connect(_layout)
	_layout()
	_set_progress(0.0)
	_show_tip(randi() % TIPS.size(), false)
	_root.modulate.a = 0.0
	create_tween().tween_property(_root, "modulate:a", 1.0, FADE_TIME)


## Startet das Laden im Hintergrund-Thread.
func start(path: String) -> void:
	_path = path
	var err := ResourceLoader.load_threaded_request(path, "", true)
	if err != OK:
		_fail("Konnte Ladevorgang nicht starten (%s): %s" % [error_string(err), path])


func _process(delta: float) -> void:
	_tip_timer += delta
	if _tip_timer >= TIP_INTERVAL:
		_tip_timer = 0.0
		_show_tip((_tip_index + 1) % TIPS.size(), true)

	if _path.is_empty() or _done:
		return

	var prog := []
	var status := ResourceLoader.load_threaded_get_status(_path, prog)
	match status:
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			if prog.size() > 0:
				_real = float(prog[0])
		ResourceLoader.THREAD_LOAD_LOADED:
			_real = 1.0
		_:
			_fail("Szene konnte nicht geladen werden: %s" % _path)
			return

	# Geglättet und nie schneller als min_duration -> kein Aufflackern
	_shown = move_toward(_shown, _real, delta / maxf(min_duration, 0.01))
	_set_progress(_shown)

	if status == ResourceLoader.THREAD_LOAD_LOADED and _shown >= 1.0:
		_finish()


func _set_progress(p: float) -> void:
	_circle.progress = p
	_bar.progress = p
	var i := mini(int(p * STATUS_LINES.size()), STATUS_LINES.size() - 1)
	_status.text = "%s   ·   %d %%" % [STATUS_LINES[i], roundi(p * 100.0)]


func _finish() -> void:
	_done = true
	var packed := ResourceLoader.load_threaded_get(_path) as PackedScene
	if packed == null:
		_fail("Geladene Datei ist keine Szene: %s" % _path)
		return
	# Magiekreis blitzt auf, dann Szenenwechsel und Ausblenden
	var flash := create_tween()
	flash.tween_property(_circle, "flare", 1.0, 0.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await flash.finished
	get_tree().change_scene_to_packed(packed)
	var out := create_tween()
	out.tween_property(_root, "modulate:a", 0.0, FADE_TIME)
	await out.finished
	finished.emit(true)
	queue_free()


func _fail(msg: String) -> void:
	_done = true
	push_error("[Aetherwake] " + msg)
	_status.text = "Der Aether ist gestört – Szene nicht gefunden"
	_status.add_theme_color_override("font_color", Color(1.0, 0.5, 0.5))
	await get_tree().create_timer(2.5).timeout
	var out := create_tween()
	out.tween_property(_root, "modulate:a", 0.0, FADE_TIME)
	await out.finished
	finished.emit(false)
	queue_free()


# ---------------------------------------------------------------- Tipps ---- #

func _show_tip(i: int, animate: bool) -> void:
	_tip_index = i
	if not animate:
		_apply_tip()
		return
	var tw := create_tween()
	tw.tween_property(_tip_head, "modulate:a", 0.0, 0.3)
	tw.parallel().tween_property(_tip_text, "modulate:a", 0.0, 0.3)
	tw.tween_callback(_apply_tip)
	tw.tween_property(_tip_head, "modulate:a", 1.0, 0.4)
	tw.parallel().tween_property(_tip_text, "modulate:a", 1.0, 0.4)


func _apply_tip() -> void:
	var tip: Dictionary = TIPS[_tip_index]
	var cls: int = tip["cls"]
	_tip_text.text = tip["text"]
	if cls >= 0:
		_tip_head.text = CLASS_NAMES[cls]
		_tip_head.add_theme_color_override("font_color", CLASS_COLORS[cls])
	else:
		_tip_head.text = GENERAL_TIP_TITLE
		_tip_head.add_theme_color_override("font_color", Color(0.62, 0.78, 1.0))
	_circle.highlight = cls


# ---------------------------------------------------------------- Aufbau --- #

func _build() -> void:
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP  # blockiert Klicks aufs Spiel darunter
	add_child(_root)

	_bg = ColorRect.new()
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg_mat := ShaderMaterial.new()
	bg_mat.shader = BG_SHADER
	bg_mat.set_shader_parameter("circle_center", Vector2(0.5, CIRCLE_Y))
	bg_mat.set_shader_parameter("title_y", TITLE_Y)
	_bg.material = bg_mat
	_root.add_child(_bg)

	_particles = _make_particles()
	_root.add_child(_particles)

	_circle = MagicCircle.new()
	_root.add_child(_circle)

	var cinzel := _font("Cinzel-SemiBold.woff2", false)
	var cormorant := _font("CormorantGaramond-MediumItalic.woff2", true)

	_title_font = _spaced(cinzel)
	_title = _make_label(_title_font, Color(0.93, 0.96, 1.0))
	_title.text = TITLE

	_status_font = _spaced(cinzel)
	_status = _make_label(_status_font, Color(0.60, 0.80, 0.95, 0.85))

	_bar = AetherBar.new()
	_root.add_child(_bar)

	_tip_head_font = _spaced(cinzel)
	_tip_head = _make_label(_tip_head_font, Color.WHITE)

	_tip_text = _make_label(cormorant, Color(0.82, 0.86, 0.96, 0.92))
	_tip_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _layout() -> void:
	var s := _root.get_viewport_rect().size
	var u := minf(s.y / 1080.0, s.x / 1200.0)  # Skalierung relativ zu 1080p

	(_bg.material as ShaderMaterial).set_shader_parameter("aspect", Vector2(s.x / s.y, 1.0))

	var d := minf(s.y * 0.46, s.x * 0.85)
	_circle.size = Vector2(d, d)
	_circle.position = Vector2(s.x * 0.5, s.y * CIRCLE_Y) - _circle.size * 0.5

	_title.add_theme_font_size_override("font_size", roundi(84 * u))
	_title_font.spacing_glyph = roundi(18 * u)
	_place(_title, s, s.y * TITLE_Y, 120 * u, s.x)

	_status.add_theme_font_size_override("font_size", roundi(17 * u))
	_status_font.spacing_glyph = roundi(3 * u)
	_place(_status, s, s.y * 0.745, 30 * u, s.x)

	var bar_w := minf(s.x * 0.42, 760 * u)
	_bar.size = Vector2(bar_w, 4 * u)
	_bar.position = Vector2((s.x - bar_w) * 0.5, s.y * 0.785 - 2 * u)

	_tip_head.add_theme_font_size_override("font_size", roundi(16 * u))
	_tip_head_font.spacing_glyph = roundi(5 * u)
	_place(_tip_head, s, s.y * 0.855, 28 * u, s.x)

	_tip_text.add_theme_font_size_override("font_size", roundi(30 * u))
	_place(_tip_text, s, s.y * 0.905, 80 * u, minf(s.x * 0.7, 1100 * u))

	_particles.position = Vector2(s.x * 0.5, s.y + 20 * u)
	_particles.emission_rect_extents = Vector2(s.x * 0.5, 10 * u)
	_particles.initial_velocity_min = 40.0 * u
	_particles.initial_velocity_max = 110.0 * u
	_particles.gravity = Vector2(0, -6.0 * u)
	_particles.scale_amount_min = 0.2 * u
	_particles.scale_amount_max = 0.75 * u


# ---------------------------------------------------------------- Helfer --- #

func _place(l: Label, s: Vector2, center_y: float, h: float, w: float) -> void:
	l.size = Vector2(w, h)
	l.position = Vector2((s.x - w) * 0.5, center_y - h * 0.5)


func _make_label(font: Font, color: Color) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", font)
	l.add_theme_color_override("font_color", color)
	_root.add_child(l)
	return l


func _spaced(base: Font) -> FontVariation:
	var fv := FontVariation.new()
	fv.base_font = base
	return fv


## Lädt eine Schrift aus ./fonts – fehlt sie, wird eine Systemschrift genutzt.
func _font(file: String, italic: bool) -> Font:
	var dir: String = (get_script() as Script).resource_path.get_base_dir()
	var path := dir.path_join("fonts").path_join(file)
	if ResourceLoader.exists(path):
		return load(path) as Font
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["Cinzel", "Trajan Pro", "Georgia", "Times New Roman", "serif"])
	sf.font_italic = italic
	return sf


func _make_particles() -> CPUParticles2D:
	var pt := CPUParticles2D.new()
	pt.amount = 90
	pt.lifetime = 9.0
	pt.preprocess = 9.0
	pt.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	pt.direction = Vector2(0, -1)
	pt.spread = 14.0

	var dot := Gradient.new()
	dot.offsets = PackedFloat32Array([0.0, 0.2, 1.0])
	dot.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.45), Color(1, 1, 1, 0)])
	var tex := GradientTexture2D.new()
	tex.gradient = dot
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 48
	tex.height = 48
	pt.texture = tex

	# Ein- und Ausblenden über die Lebenszeit
	var life := Gradient.new()
	life.offsets = PackedFloat32Array([0.0, 0.15, 0.6, 1.0])
	life.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0)])
	pt.color_ramp = life

	# Farbmischung: Cyan, Violett, ab und zu Gold
	var hue := Gradient.new()
	hue.offsets = PackedFloat32Array([0.0, 0.55, 0.9, 1.0])
	hue.colors = PackedColorArray([Color(0.45, 0.88, 1.0), Color(0.62, 0.50, 1.0), Color(0.62, 0.50, 1.0), Color(1.0, 0.82, 0.42)])
	pt.color_initial_ramp = hue

	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	pt.material = mat
	return pt
