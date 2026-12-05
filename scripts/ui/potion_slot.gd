class_name PotionSlot
extends Control
## Ein Trank-Platz im Kampf: nur die Flasche mit schwarzem Rand (Bilder von Meshy), kein Hintergrund.
## Klick auf einen vollen Trank (oder Taste F) -> pressed. drink() lässt ihn langsam leerlaufen.

signal pressed

const FULL_PATH := "res://assets/ui/potion_full_ui.png"      # 256 px, verkleinert aus dem Meshy-Bild
const EMPTY_PATH := "res://assets/ui/potion_empty_ui.png"
const OUTLINE_PATH := "res://assets/ui/potion_outline_ui.png"   # vorberechneter Rand (r) und Schein (g)
const SHADER := preload("res://scripts/ui/potion.gdshader")
const SIZE := 84.0

var full := true
var enabled := false
var draining := false
var _bottle: TextureRect
var _mat: ShaderMaterial
var _hover := false
var show_key := false   ## kleine Taste "F" an der Flasche, die als Nächstes getrunken wird


func _init() -> void:
	custom_minimum_size = Vector2(SIZE, SIZE)
	size = Vector2(SIZE, SIZE)
	pivot_offset = size * 0.5
	mouse_filter = Control.MOUSE_FILTER_STOP
	_bottle = TextureRect.new()
	_bottle.texture = load(EMPTY_PATH)
	_bottle.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bottle.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_bottle.position = Vector2.ZERO
	_bottle.size = Vector2(SIZE, SIZE)
	_bottle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter("full_tex", load(FULL_PATH))
	_mat.set_shader_parameter("outline_tex", load(OUTLINE_PATH))
	_bottle.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS   # scharf und ruhig beim Verkleinern
	_bottle.material = _mat
	add_child(_bottle)
	mouse_entered.connect(func() -> void:
		_hover = true
		_update_look())
	mouse_exited.connect(func() -> void:
		_hover = false
		_update_look())


func set_state(is_full: bool, can_use: bool) -> void:
	if draining:
		return
	full = is_full
	enabled = can_use and is_full
	_mat.set_shader_parameter("fill", 1.0 if full else 0.0)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if enabled else Control.CURSOR_ARROW
	_update_look()


func set_key(on: bool) -> void:
	if on != show_key:
		show_key = on
		queue_redraw()


## Trinken: der Spiegel sinkt langsam, die Flüssigkeit schwappt.
func drink(duration := 1.4) -> void:
	draining = true
	full = false
	enabled = false
	_update_look()
	var tw := create_tween().set_parallel()
	tw.tween_method(func(v: float) -> void: _mat.set_shader_parameter("fill", v), 1.0, 0.0, duration) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_method(func(v: float) -> void: _mat.set_shader_parameter("slosh", v), 1.0, 0.0, duration)
	tw.tween_property(self, "scale", Vector2(1.12, 1.12), 0.15)
	tw.chain().tween_property(self, "scale", Vector2.ONE, 0.3)
	await tw.finished
	draining = false
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if enabled and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		pressed.emit()


func _update_look() -> void:
	_mat.set_shader_parameter("dim", 0.0 if (enabled or draining) else (0.55 if full else 0.25))
	var glow := (_hover and enabled) or draining
	_mat.set_shader_parameter("glow_color", Color(0.4, 0.9, 0.5, 0.55 if glow else 0.0))
	var target := Vector2(1.08, 1.08) if _hover and enabled else Vector2.ONE
	if not draining:
		create_tween().tween_property(self, "scale", target, 0.12)
	queue_redraw()


func _draw() -> void:
	if not show_key:
		return
	# Tastenkappe "F" unten rechts an der Flasche
	var r := Rect2(size.x - 24.0, size.y - 24.0, 22.0, 22.0)
	var a := 1.0 if enabled else 0.45
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.1, 0.12, 0.92 * a)
	sb.border_color = Color(GearScreen.GOLD, a)
	sb.set_border_width_all(2)
	sb.border_width_bottom = 3
	sb.set_corner_radius_all(4)
	draw_style_box(sb, r)
	var font := UiFonts.BOLD
	var fs := 15
	var ts := font.get_string_size("F", HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	draw_string(font, Vector2(r.position.x + (r.size.x - ts.x) * 0.5, r.position.y + (r.size.y + fs * 0.7) * 0.5 - 1.0),
		"F", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 0.95, 0.8, a))
