class_name StatBar
extends Control
## Leiste für Leben oder Haltung: abgerundet, mit Glanz, Teilstrichen,
## einer nachlaufenden hellen Spur bei Verlust und kurzem Aufblitzen.

var max_value := 100.0
var fill := Color(0.85, 0.2, 0.2)
var segments := 4
var pulsing := false:        ## leuchtet pulsierend (z. B. Haltung fast voll)
	set(v):
		pulsing = v
		set_process(v)
		queue_redraw()

var _target := 0.0
var _shown := 0.0:
	set(v):
		_shown = v
		queue_redraw()
var _lag := 0.0:
	set(v):
		_lag = v
		queue_redraw()
var _flash := 0.0:
	set(v):
		_flash = v
		queue_redraw()
var _label: Label
var _tw: Tween
var _label_tw: Tween
var _hover := false
var _pinned := false


func setup(max_v: float, value: float, color: Color, segs: int, font_size: int) -> void:
	max_value = max_v
	fill = color
	segments = segs
	_target = value
	_shown = value
	_lag = value
	mouse_filter = Control.MOUSE_FILTER_PASS   # für das Einblenden der Zahlen beim Drüberfahren
	mouse_entered.connect(func() -> void:
		_hover = true
		_show_label())
	mouse_exited.connect(func() -> void:
		_hover = false
		_show_label())
	set_process(false)
	_label = Label.new()
	_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.add_theme_font_override("font", UiFonts.title())
	_label.add_theme_font_size_override("font_size", font_size)
	_label.add_theme_constant_override("outline_size", 4 if font_size >= 15 else 2)
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.modulate.a = 0.0
	add_child(_label)


func _show_label() -> void:
	var a := 1.0 if (_hover or _pinned) else 0.0
	if is_equal_approx(_label.modulate.a, a):
		return
	if _label_tw:
		_label_tw.kill()
	_label_tw = create_tween()
	_label_tw.tween_property(_label, "modulate:a", a, 0.15)


## pinned = Text immer zeigen (z. B. "Haltung gebrochen!"); sonst erscheinen die Zahlen
## nur, solange die Maus über der Leiste ist.
func set_value(value: float, text: String, pinned := false) -> void:
	_label.text = text
	_pinned = pinned
	_show_label()
	if is_equal_approx(value, _target):
		return
	var loss := value < _target
	_target = value
	if _tw:
		_tw.kill()
	_tw = create_tween().set_parallel()
	_tw.tween_property(self, "_shown", value, 0.25).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	if loss:
		_tw.tween_property(self, "_lag", value, 0.55).set_delay(0.4)
	else:
		_lag = value
	_flash = 1.0
	_tw.tween_property(self, "_flash", 0.0, 0.45)


func _process(_delta: float) -> void:
	queue_redraw()


func _box(color: Color, radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing_size = 1.0
	return sb


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var radius := int(size.y * 0.5)
	draw_style_box(_box(Color(0.03, 0.03, 0.05, 0.95), radius), r)
	var inner := r.grow(-3.0)
	draw_style_box(_box(fill.darkened(0.78), radius), inner)
	var w_lag := inner.size.x * clampf(_lag / max_value, 0.0, 1.0)
	var w_fill := inner.size.x * clampf(_shown / max_value, 0.0, 1.0)
	if w_lag > w_fill + 0.5:
		draw_style_box(_box(Color(1.0, 0.95, 0.8, 0.9), radius), Rect2(inner.position, Vector2(w_lag, inner.size.y)))
	if w_fill > 1.0:
		var fr := Rect2(inner.position, Vector2(w_fill, inner.size.y))
		draw_style_box(_box(fill, radius), fr)
		# Glanz oben, Schatten unten
		draw_style_box(_box(Color(1, 1, 1, 0.22), radius), Rect2(fr.position + Vector2(2, 1), Vector2(maxf(fr.size.x - 4.0, 0.0), fr.size.y * 0.42)))
		draw_rect(Rect2(fr.position + Vector2(radius * 0.5, fr.size.y * 0.72), Vector2(maxf(fr.size.x - radius, 0.0), fr.size.y * 0.28)), Color(0, 0, 0, 0.16))
	for i in range(1, segments):
		var x := inner.position.x + inner.size.x * i / segments
		draw_line(Vector2(x, inner.position.y + 1), Vector2(x, inner.end.y - 1), Color(0, 0, 0, 0.4), 2.0)
	if _flash > 0.01:
		draw_style_box(_box(Color(1, 1, 1, _flash * 0.4), radius), inner)
	# Rahmen
	var rim := StyleBoxFlat.new()
	rim.draw_center = false
	rim.set_border_width_all(2)
	rim.set_corner_radius_all(radius)
	rim.border_color = Color(0.93, 0.74, 0.32).lerp(fill, 0.25)
	if pulsing:
		var t := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.008)
		rim.border_color = rim.border_color.lerp(Color.WHITE, t * 0.8)
		rim.shadow_color = Color(fill.r, fill.g, fill.b, 0.5 * t)
		rim.shadow_size = 8
	draw_style_box(rim, r)
