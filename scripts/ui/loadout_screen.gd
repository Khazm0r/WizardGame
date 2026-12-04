class_name LoadoutScreen
extends CanvasLayer
## Vor dem Kampf: 6 von 8 Zaubern der Klasse auswählen.

signal confirmed(ids: Array)

var _selected: Array = []
var _views := {}    # id -> SpellCardView
var _count: Label
var _start: Button


func setup(class_title: String, pool: Array, preselected: Array) -> void:
	layer = 5
	_selected = preselected.duplicate()
	var vp := get_viewport().get_visible_rect().size
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.03, 0.07, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var title := _label("%s – wähle %d von %d Zaubern" % [class_title, SpellLibrary.LOADOUT_SIZE, pool.size()], 34)
	title.position = Vector2(0, 46)
	title.size = Vector2(vp.x, 50)
	add_child(title)

	var per_row := 5 if pool.size() > 8 else 4
	var gap := Vector2(SpellCardView.W + 34.0, SpellCardView.H + 40.0)
	var rows := ceili(pool.size() / float(per_row))
	var origin := Vector2((vp.x - (per_row - 1) * gap.x - SpellCardView.W) * 0.5,
		(vp.y - (rows - 1) * gap.y - SpellCardView.H) * 0.5 - 6.0)
	for i in pool.size():
		var id: StringName = pool[i]
		var view := SpellCardView.create(SpellLibrary.make_card(id))
		view.always_clickable = true
		add_child(view)
		var pos := origin + Vector2((i % per_row) * gap.x, (i / per_row) * gap.y)
		view.position = pos + Vector2(0, 60)
		view.modulate.a = 0.0
		view.move_home(pos, 0.0, 0.05 + i * 0.05, 0.4, true)
		view.chosen.connect(func(_c: SpellCard) -> void: _toggle(id))
		_views[id] = view

	_count = _label("", 22)
	_count.position = Vector2(0, vp.y - 118)
	_count.size = Vector2(vp.x, 30)
	add_child(_count)

	_start = Button.new()
	_start.text = "Kampf beginnen"
	_start.size = Vector2(260, 56)
	_start.position = Vector2((vp.x - 260) * 0.5, vp.y - 80)
	_start.focus_mode = Control.FOCUS_NONE
	_start.add_theme_font_override("font", UiFonts.title())
	_start.add_theme_font_size_override("font_size", 20)
	var gold := SpellCardView.GOLD
	for state: Array in [["normal", Color(0.12, 0.09, 0.05, 0.95), gold], ["hover", Color(0.25, 0.18, 0.08, 1.0), gold.lightened(0.4)],
			["pressed", Color(0.32, 0.23, 0.1, 1.0), Color.WHITE], ["disabled", Color(0.1, 0.09, 0.08, 0.6), gold.darkened(0.6)]]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = state[1]
		sb.border_color = state[2]
		sb.set_border_width_all(3)
		sb.set_corner_radius_all(12)
		_start.add_theme_stylebox_override(state[0], sb)
	_start.pressed.connect(confirm)
	add_child(_start)
	_update()


func confirm() -> void:
	if _selected.size() != SpellLibrary.LOADOUT_SIZE:
		return
	confirmed.emit(_selected)
	queue_free()


func _toggle(id: StringName) -> void:
	if id in _selected:
		_selected.erase(id)
	elif _selected.size() < SpellLibrary.LOADOUT_SIZE:
		_selected.append(id)
	_update()


func _update() -> void:
	for id: StringName in _views:
		(_views[id] as SpellCardView).set_state(id in _selected, true)
	var n := _selected.size()
	_count.text = "%d / %d gewählt" % [n, SpellLibrary.LOADOUT_SIZE]
	_start.disabled = n != SpellLibrary.LOADOUT_SIZE


func _label(text: String, font_size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if font_size >= 22:
		l.add_theme_font_override("font", UiFonts.title())
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_constant_override("outline_size", 8)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	return l
