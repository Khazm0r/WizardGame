class_name GearScreen
extends CanvasLayer
## Ausrüstung (Taste I in der Kampfwelt): oben die 3 angelegten Gegenstände,
## darunter die Tasche. "Anlegen" tauscht mit dem, was gerade angelegt ist.
## I oder Esc schließt.

signal closed

const GOLD := Color(0.93, 0.74, 0.32)
const W := 760.0

var _slots: VBoxContainer
var _totals: Label
var _bag_title: Label
var _bag: VBoxContainer
var _scroll: ScrollContainer   ## Tasche scrollt, wenn sie voll ist


func _ready() -> void:
	layer = 6
	var vp := get_viewport().get_visible_rect().size
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.03, 0.07, 0.75)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", box_style(Color(0.07, 0.06, 0.1, 0.97), GOLD, 14, 22))
	panel.custom_minimum_size = Vector2(W, 0)
	panel.position = Vector2((vp.x - W) * 0.5, 40)
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	panel.add_child(col)

	var title := label("Ausrüstung", 32, Color.WHITE, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	_totals = label("", 19, GOLD)
	_totals.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_totals)

	_slots = VBoxContainer.new()
	_slots.add_theme_constant_override("separation", 6)
	col.add_child(_slots)

	col.add_child(HSeparator.new())
	_bag_title = label("", 20, Color(1, 1, 1, 0.8), true)
	col.add_child(_bag_title)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(_scroll)
	_bag = VBoxContainer.new()
	_bag.add_theme_constant_override("separation", 4)
	_bag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_bag)

	var hint := label("I / Esc – schließen", 15, Color(1, 1, 1, 0.5))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(hint)
	_refresh()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo \
			and event.keycode in [KEY_I, KEY_ESCAPE]:
		get_viewport().set_input_as_handled()
		close()


func close() -> void:
	closed.emit()
	queue_free()


func _refresh() -> void:
	_totals.text = "Gesamt:  +%d %% Schaden   ·   +%d Leben   ·   %d %% Schutz" % [
		Gear.total("schaden"), Gear.total("leben"), Gear.total("schutz")]
	for c in _slots.get_children():
		c.queue_free()
	for slot: String in Gear.SLOTS:
		_slots.add_child(_row(Gear.equipped[slot], Gear.SLOT_NAMES[slot], false))
	for c in _bag.get_children():
		c.queue_free()
	_bag_title.text = "Tasche  (%d / %d)" % [Gear.bag.size(), Gear.BAG_SIZE]
	if Gear.bag.is_empty():
		_bag.add_child(label("Leer – besiege Gegner, dann lassen sie manchmal etwas fallen.", 16, Color(1, 1, 1, 0.5)))
	for item: Dictionary in Gear.bag:
		_bag.add_child(_row(item, Gear.SLOT_NAMES[item["slot"]], true))
	_scroll.custom_minimum_size.y = clampf(Gear.bag.size() * 52.0, 30.0, 420.0)


## Eine Zeile: Platz · Name (Farbe = Seltenheit) · Werte [· Anlegen · Wegwerfen]
func _row(item: Dictionary, slot_name: String, in_bag: bool) -> Control:
	var panel := PanelContainer.new()
	var accent := Color(1, 1, 1, 0.15) if item.is_empty() else Gear.rarity_color(item).darkened(0.2)
	panel.add_theme_stylebox_override("panel", box_style(Color(0.11, 0.1, 0.14, 0.95), accent, 8, 8, 2 if not in_bag else 1))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	panel.add_child(row)

	var slot_l := label(slot_name, 15, Color(1, 1, 1, 0.55))
	slot_l.custom_minimum_size = Vector2(70, 0)
	row.add_child(slot_l)
	var name_l := label("leer" if item.is_empty() else item["name"], 18,
		Color(1, 1, 1, 0.35) if item.is_empty() else Gear.rarity_color(item), true)
	name_l.custom_minimum_size = Vector2(230, 0)
	row.add_child(name_l)
	var stats := label("" if item.is_empty() else Gear.stats_line(item), 16, Color(1, 0.97, 0.9))
	stats.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(stats)

	if in_bag:
		var equipped: Dictionary = Gear.equipped[item["slot"]]
		var take := button("Anlegen", true)
		take.tooltip_text = "Statt:  %s\n%s" % [equipped.get("name", "nichts"), Gear.stats_line(equipped)] if not equipped.is_empty() else "Platz ist frei"
		take.pressed.connect(func() -> void:
			Gear.equip(item)
			_refresh())
		row.add_child(take)
		var drop := button("✕", false)
		drop.tooltip_text = "Wegwerfen"
		drop.custom_minimum_size = Vector2(38, 32)
		drop.pressed.connect(func() -> void:
			Gear.discard(item)
			_refresh())
		row.add_child(drop)
	return panel


# ---------------------------------------------------------------- Bausteine (auch für LootPopup)

static func box_style(bg: Color, border: Color, radius: int, margin: int, border_w := 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(margin)
	return sb


static func label(text: String, size: int, color: Color, title := false) -> Label:
	var l := Label.new()
	l.text = text
	if title:
		l.add_theme_font_override("font", UiFonts.title())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 5)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


## Knopf im Gold-Stil des Spiels (main = hervorgehoben).
static func button(text: String, main: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(110, 32)
	b.add_theme_font_size_override("font_size", 16)
	var edge := GOLD if main else Color(1, 1, 1, 0.35)
	for state: Array in [["normal", Color(0.12, 0.09, 0.05, 0.95), edge], ["hover", Color(0.25, 0.18, 0.08, 1.0), edge.lightened(0.4)],
			["pressed", Color(0.32, 0.23, 0.1, 1.0), Color.WHITE], ["disabled", Color(0.1, 0.09, 0.08, 0.6), edge.darkened(0.6)]]:
		b.add_theme_stylebox_override(state[0], box_style(state[1], state[2], 8, 4))
	return b
