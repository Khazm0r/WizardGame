class_name ClassScreen
extends CanvasLayer
## Klassenwahl gleich nach dem Spielstart (in Aetherhold, mit K jederzeit neu).
## Schritt 1: die 5 Hauptklassen als große Bildkarten (Bilder mit Meshy erzeugt).
## Schritt 2: Klick auf eine Klasse zeigt ihre 3 Spezialisierungen.
## Die Wahl gilt für alle Gebiete.

signal chosen(spec: StringName)

const GOLD := GearScreen.GOLD
const DESIGN := Vector2(1600, 900)
const ART_DIR := "res://assets/ui/class_%s.png"
const CARD := Vector2(262, 452)

var _canvas: Control
var _page: Control
var _cls: Dictionary = {}


func setup() -> void:
	layer = 5
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.theme = GearScreen.tooltip_theme()
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0.025, 0.02, 0.05, 0.86)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	_canvas = Control.new()
	_canvas.size = DESIGN
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_canvas)
	get_viewport().size_changed.connect(_fit)
	_fit()
	_show_classes()
	root.modulate.a = 0.0
	create_tween().tween_property(root, "modulate:a", 1.0, 0.25)


func _fit() -> void:
	var vp := get_viewport().get_visible_rect().size
	var s := minf(vp.x / DESIGN.x, vp.y / DESIGN.y)
	_canvas.scale = Vector2(s, s)
	_canvas.position = (vp - DESIGN * s) * 0.5


func _new_page() -> Control:
	if _page:
		_page.queue_free()
	_page = Control.new()
	_page.size = DESIGN
	_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.add_child(_page)
	return _page


func _header(page: Control, title: String, sub: String) -> void:
	var t := GearScreen.label(title, 42, Color(1.0, 0.94, 0.8), true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.position = Vector2(0, 34)
	t.size = Vector2(DESIGN.x, 54)
	page.add_child(t)
	var line := GearScreen.ornament_line(460)
	line.position = Vector2((DESIGN.x - 460) * 0.5, 92)
	page.add_child(line)
	var s := GearScreen.label(sub, 17, Color(1, 1, 1, 0.6))
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s.position = Vector2(0, 110)
	s.size = Vector2(DESIGN.x, 26)
	page.add_child(s)


# ---------------------------------------------------------------- Schritt 1: Hauptklassen

func _show_classes() -> void:
	var page := _new_page()
	_header(page, "Wähle deine Klasse", "Deine Wahl gilt für alle Gebiete. In Aetherhold kannst du sie mit K ändern.")
	var classes: Array = SpellLibrary.CLASSES
	var gap := 26.0
	var left := (DESIGN.x - classes.size() * CARD.x - (classes.size() - 1) * gap) * 0.5
	for i in classes.size():
		var card := _class_card(classes[i])
		var home := Vector2(left + i * (CARD.x + gap), 178)
		card.position = home + Vector2(0, 40)
		card.modulate.a = 0.0
		page.add_child(card)
		var tw := card.create_tween().set_parallel()
		tw.tween_property(card, "position", home, 0.45).set_delay(0.05 * i) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(card, "modulate:a", 1.0, 0.3).set_delay(0.05 * i)
	var hint := GearScreen.label("Klicke auf eine Klasse, um ihre Spezialisierungen zu sehen", 15, Color(1, 1, 1, 0.45))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.position = Vector2(0, 690)
	hint.size = Vector2(DESIGN.x, 24)
	page.add_child(hint)


## Große Bildkarte einer Klasse: Bild, Name, Kurzbeschreibung, Namen der Spezialisierungen.
func _class_card(cls: Dictionary) -> Control:
	var col: Color = cls["color"]
	var card := PanelContainer.new()
	card.custom_minimum_size = CARD
	card.size = CARD
	card.pivot_offset = CARD * 0.5
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var sb := _card_style(col, false)
	card.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(v)
	v.add_child(_art(cls, Vector2(CARD.x - 16, 336)))
	var name_l := GearScreen.label(cls["name"], 26, col.lightened(0.35), true)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(name_l)
	var desc := GearScreen.label(cls["desc"], 15, Color(1, 1, 1, 0.7))
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size.x = CARD.x - 30
	v.add_child(desc)
	var names: Array = []
	for spec: StringName in cls["specs"]:
		names.append(SpellLibrary.SPECS[spec]["name"])
	var specs := GearScreen.label(" · ".join(names), 13, Color(1, 1, 1, 0.42))
	specs.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	specs.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	specs.custom_minimum_size.x = CARD.x - 30
	v.add_child(specs)

	card.mouse_entered.connect(func() -> void:
		card.add_theme_stylebox_override("panel", _card_style(col, true))
		card.create_tween().tween_property(card, "scale", Vector2(1.04, 1.04), 0.14).set_trans(Tween.TRANS_CUBIC))
	card.mouse_exited.connect(func() -> void:
		card.add_theme_stylebox_override("panel", _card_style(col, false))
		card.create_tween().tween_property(card, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_CUBIC))
	card.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_show_specs(cls))
	return card


func _card_style(col: Color, hover: bool) -> StyleBoxFlat:
	var sb := GearScreen.box_style(Color(0.05, 0.04, 0.08, 0.96), col.lightened(0.25) if hover else col.darkened(0.2), 14, 8, 3 if hover else 2)
	sb.shadow_color = Color(col, 0.55) if hover else Color(0, 0, 0, 0.6)
	sb.shadow_size = 22 if hover else 12
	return sb


## Klassenbild mit abgerundetem Rand (Fallback: Farbverlauf in Klassenfarbe).
func _art(cls: Dictionary, size: Vector2) -> Control:
	var frame := PanelContainer.new()
	frame.custom_minimum_size = size
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var col: Color = cls["color"]
	var sb := GearScreen.box_style(col.darkened(0.7), col.darkened(0.3), 10, 0, 0)
	frame.add_theme_stylebox_override("panel", sb)
	var path := ART_DIR % cls["id"]
	if ResourceLoader.exists(path):
		var tex := TextureRect.new()
		tex.texture = load(path)
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(tex)
	return frame


# ---------------------------------------------------------------- Schritt 2: Spezialisierungen

func _show_specs(cls: Dictionary) -> void:
	_cls = cls
	var col: Color = cls["color"]
	var page := _new_page()
	_header(page, cls["name"], "Wähle deine Spezialisierung  ·  %s" % cls["desc"])

	# links: großes Klassenbild
	var art := _art(cls, Vector2(390, 520))
	art.position = Vector2(150, 170)
	page.add_child(art)
	var glow := PanelContainer.new()
	var gsb := GearScreen.box_style(Color(0, 0, 0, 0), col, 12, 0, 2)
	gsb.shadow_color = Color(col, 0.45)
	gsb.shadow_size = 24
	glow.add_theme_stylebox_override("panel", gsb)
	glow.position = art.position - Vector2(4, 4)
	glow.size = Vector2(398, 528)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(glow)
	page.move_child(glow, art.get_index())

	# rechts: die 3 Spezialisierungen
	var specs: Array = cls["specs"]
	for i in specs.size():
		var panel := _spec_panel(specs[i], col)
		var home := Vector2(600, 175 + i * 182)
		panel.position = home + Vector2(50, 0)
		panel.modulate.a = 0.0
		page.add_child(panel)
		var tw := panel.create_tween().set_parallel()
		tw.tween_property(panel, "position", home, 0.35).set_delay(0.06 * i) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(panel, "modulate:a", 1.0, 0.25).set_delay(0.06 * i)

	var back := GearScreen.button("←  Andere Klasse", false)
	back.custom_minimum_size = Vector2(220, 42)
	back.position = Vector2(150, 716)
	back.pressed.connect(_show_classes)
	page.add_child(back)


func _spec_panel(spec: StringName, col: Color) -> Control:
	var info: Dictionary = SpellLibrary.SPECS[spec]
	var playable := SpellLibrary.is_playable(spec)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(850, 150)
	panel.size = Vector2(850, 150)
	panel.add_theme_stylebox_override("panel", GearScreen.fancy_style(col.darkened(0.15)))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	panel.add_child(row)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	v.add_child(head)
	head.add_child(GearScreen.label(info["name"], 28, col.lightened(0.35), true))
	var school: StringName = info.get("school", &"")
	if school != &"":
		var chip := PanelContainer.new()
		chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		chip.add_theme_stylebox_override("panel", GearScreen.box_style(Schools.color(school).darkened(0.6), Schools.color(school), 8, 6, 1))
		chip.add_child(GearScreen.label("Schule: " + Schools.title(school), 13, Schools.color(school).lightened(0.4)))
		head.add_child(chip)
	if playable:   # Tempo der Klasse: wer schneller ist, ist öfter dran
		head.add_child(speed_chip(SpellLibrary.spec_speed(spec)))
	v.add_child(GearScreen.label(info["tags"], 17, Color(1, 0.96, 0.88, 0.85)))
	if playable:
		var ult := SpellLibrary.make_card(info["ultimate"])
		var pool: Array = info["pool"]
		v.add_child(GearScreen.label("%d Zauber zur Auswahl  ·  Ultimate: %s" % [pool.size(), ult.title], 14, Color(1, 1, 1, 0.5)))
	else:
		v.add_child(GearScreen.label("Noch in Arbeit", 14, Color(1, 1, 1, 0.4)))

	var pick_btn := GearScreen.button("Wählen", true)
	pick_btn.custom_minimum_size = Vector2(150, 48)
	pick_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pick_btn.disabled = not playable
	pick_btn.pressed.connect(pick.bind(spec))
	row.add_child(pick_btn)
	return panel


## Kleines Schild "» Tempo 106": Symbol + Zahl, Farbe je nach schnell/normal/langsam.
static func speed_chip(speed: int) -> Control:
	var col := Color(1.0, 0.86, 0.3) if speed > 100 else (Color(0.6, 0.75, 1.0) if speed < 100 else Color(0.85, 0.85, 0.8))
	var chip := PanelContainer.new()
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chip.add_theme_stylebox_override("panel", GearScreen.box_style(col.darkened(0.65), col, 8, 6, 1))
	chip.tooltip_text = "Tempo %d: so oft bist du dran (100 = normal).\nHöheres Tempo = kürzere Wartezeit nach jedem Zauber.\nAusrüstung mit Geschwindigkeit erhöht es." % speed
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(row)
	var icon := EffectChip.create({"icon": &"again", "text": "", "color": col}, UiFonts.BOLD, 13, 20.0)
	icon.plain = true
	icon.custom_minimum_size = icon.size
	row.add_child(icon)
	var l := GearScreen.label("Tempo %d" % speed, 13, col.lightened(0.4))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(l)
	return chip


func pick(spec: StringName) -> void:
	chosen.emit(spec)
	queue_free()
