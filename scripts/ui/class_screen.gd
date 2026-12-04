class_name ClassScreen
extends CanvasLayer
## Vor dem Kampf: Klasse und Spezialisierung wählen.
## Spielbar ist nur, was in SpellLibrary.SPECS einen Zauber-Pool hat.

signal chosen(spec: StringName)


func setup() -> void:
	layer = 5
	var vp := get_viewport().get_visible_rect().size
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.03, 0.07, 0.8)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var title := _label("Wähle deine Klasse", 34, Color.WHITE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.position = Vector2(0, 40)
	title.size = Vector2(vp.x, 50)
	add_child(title)

	var box_w := 600.0
	var box_h := 222.0
	var gap := 20.0
	var left := (vp.x - box_w * 2.0 - gap) * 0.5
	var top := 110.0
	var classes: Array = SpellLibrary.CLASSES
	for i in classes.size():
		var last_alone := i == classes.size() - 1 and i % 2 == 0
		var rect := Rect2(left + (i % 2) * (box_w + gap), top + (i / 2) * (box_h + gap),
			box_w * 2.0 + gap if last_alone else box_w, 134.0 if last_alone else box_h)
		_make_box(classes[i], rect, last_alone)


func _make_box(cls: Dictionary, rect: Rect2, wide: bool) -> void:
	var col: Color = cls["color"]
	var panel := PanelContainer.new()
	panel.position = rect.position
	panel.custom_minimum_size = rect.size
	panel.size = rect.size
	panel.add_theme_stylebox_override("panel", _flat(Color(0.09, 0.09, 0.13, 0.94), col.darkened(0.25), 14, 2, 16))
	add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	panel.add_child(v)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	v.add_child(head)
	var dot := Panel.new()
	dot.custom_minimum_size = Vector2(14, 14)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.add_theme_stylebox_override("panel", _flat(col, col, 7, 0, 0))
	head.add_child(dot)
	head.add_child(_label(cls["name"], 24, Color.WHITE))
	v.add_child(_label(cls["desc"], 15, Color(1, 1, 1, 0.6)))

	var list: BoxContainer = HBoxContainer.new() if wide else VBoxContainer.new()
	list.add_theme_constant_override("separation", 12 if wide else 4)
	v.add_child(list)
	for spec: StringName in cls["specs"]:
		var info: Dictionary = SpellLibrary.SPECS[spec]
		var playable := SpellLibrary.is_playable(spec)
		var btn := Button.new()
		btn.text = "%s   –   %s%s" % [info["name"], info["tags"], "      ·  spielbar" if playable else ""]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.focus_mode = Control.FOCUS_NONE
		btn.disabled = not playable
		btn.custom_minimum_size = Vector2(0, 34)
		if wide:
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.add_theme_font_size_override("font_size", 17)
		btn.add_theme_color_override("font_color", Color(1.0, 0.97, 0.88))
		btn.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.42))
		btn.add_theme_stylebox_override("normal", _flat(col.darkened(0.6), col, 8, 2, 8))
		btn.add_theme_stylebox_override("hover", _flat(col.darkened(0.35), col.lightened(0.4), 8, 2, 8))
		btn.add_theme_stylebox_override("pressed", _flat(col.darkened(0.2), Color.WHITE, 8, 2, 8))
		btn.add_theme_stylebox_override("disabled", _flat(Color(1, 1, 1, 0.03), Color(1, 1, 1, 0.08), 8, 1, 8))
		btn.pressed.connect(pick.bind(spec))
		list.add_child(btn)


func pick(spec: StringName) -> void:
	chosen.emit(spec)
	queue_free()


func _flat(bg: Color, border: Color, radius: int, border_width: int, margin: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_width)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(margin)
	return sb


func _label(text: String, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	if font_size >= 22:
		l.add_theme_font_override("font", UiFonts.title())
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l
