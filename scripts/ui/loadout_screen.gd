class_name LoadoutScreen
extends CanvasLayer
## Zauberwahl: LOADOUT_SIZE Zauber aus dem Pool der Klasse auswählen.
## Unten links lassen sich die „später erlernbaren“ Doppel-Zauber ansehen (noch nicht wählbar).

signal confirmed(ids: Array)

var _selected: Array = []
var _views := {}    # id -> SpellCardView
var _later_views: Array[SpellCardView] = []
var _count: Label
var _title: Label
var _start: Button
var _later_btn: Button
var _class_title := ""
var _pool_size := 0
var _showing_later := false


func setup(class_title: String, pool: Array, preselected: Array, button_text := "Kampf beginnen", later: Array = []) -> void:
	layer = 5
	_class_title = class_title
	_pool_size = pool.size()
	_selected = preselected.filter(func(id: StringName) -> bool: return id in pool)
	for id: StringName in pool:   # alter Spielstand mit fehlenden Zaubern: mit Standardwahl auffüllen
		if _selected.size() >= SpellLibrary.LOADOUT_SIZE:
			break
		if id not in _selected and _selected.size() < preselected.size():
			_selected.append(id)
	var vp := get_viewport().get_visible_rect().size
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.03, 0.07, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	_title = _label("", 34)
	_title.position = Vector2(0, 46)
	_title.size = Vector2(vp.x, 50)
	add_child(_title)

	for i in pool.size():
		var id: StringName = pool[i]
		var view := SpellCardView.create(SpellLibrary.make_card(id))
		view.always_clickable = true
		add_child(view)
		var pos := _grid_pos(i, pool.size(), vp)
		view.position = pos + Vector2(0, 60)
		view.modulate.a = 0.0
		view.move_home(pos, 0.0, 0.05 + i * 0.05, 0.4, true)
		view.chosen.connect(func(_c: SpellCard) -> void: _toggle(id))
		_views[id] = view
	for i in later.size():   # später erlernbar: grau, nicht wählbar, erst nach Klick sichtbar
		var view := SpellCardView.create(SpellLibrary.make_card(later[i]))
		view.position = _grid_pos(i, later.size(), vp)
		view.visible = false
		view.set_state(false, false)
		add_child(view)
		_later_views.append(view)

	_count = _label("", 22)
	_count.position = Vector2(0, vp.y - 118)
	_count.size = Vector2(vp.x, 30)
	add_child(_count)

	_start = _button(button_text, Vector2(260, 56), 20)
	_start.position = Vector2((vp.x - 260) * 0.5, vp.y - 80)
	_start.pressed.connect(confirm)
	add_child(_start)
	if not later.is_empty():
		_later_btn = _button("", Vector2(300, 44), 15)
		_later_btn.position = Vector2(30, vp.y - 74)
		_later_btn.tooltip_text = "Zauber mit zwei Wirkungen gleichzeitig.\nSie kommen später ins Spiel und sind jetzt noch nicht wählbar."
		_later_btn.pressed.connect(_toggle_later)
		add_child(_later_btn)
	_update()


func _grid_pos(i: int, n: int, vp: Vector2) -> Vector2:
	var per_row := 6 if n > 10 else (5 if n > 8 else 4)
	var gap := Vector2(SpellCardView.W + 34.0, SpellCardView.H + 40.0)
	var rows := ceili(n / float(per_row))
	var in_row := mini(per_row, n - (i / per_row) * per_row)   # letzte Reihe mittig
	var origin := Vector2((vp.x - (in_row - 1) * gap.x - SpellCardView.W) * 0.5,
		(vp.y - (rows - 1) * gap.y - SpellCardView.H) * 0.5 - 6.0)
	return origin + Vector2((i % per_row) * gap.x, (i / per_row) * gap.y)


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


func _toggle_later() -> void:
	_showing_later = not _showing_later
	for v: SpellCardView in _views.values():
		v.visible = not _showing_later
	for v in _later_views:
		v.visible = _showing_later
	_update()


func _update() -> void:
	for id: StringName in _views:
		(_views[id] as SpellCardView).set_state(id in _selected, true)
	var n := _selected.size()
	if _showing_later:
		_title.text = "%s – später erlernbar" % _class_title
		_count.text = "Doppel-Zauber: noch nicht wählbar"
	else:
		_title.text = "%s – wähle %d von %d Zaubern" % [_class_title, SpellLibrary.LOADOUT_SIZE, _pool_size]
		_count.text = "%d / %d gewählt" % [n, SpellLibrary.LOADOUT_SIZE]
	_start.disabled = n != SpellLibrary.LOADOUT_SIZE
	_start.visible = not _showing_later
	if _later_btn:
		_later_btn.text = "←  Zurück zur Wahl" if _showing_later else "Später erlernbar (%d)  →" % _later_views.size()


func _button(text: String, sz: Vector2, font_size: int) -> Button:
	var b := Button.new()
	b.text = text
	b.size = sz
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", UiFonts.title())
	b.add_theme_font_size_override("font_size", font_size)
	var gold := SpellCardView.GOLD
	for state: Array in [["normal", Color(0.12, 0.09, 0.05, 0.95), gold], ["hover", Color(0.25, 0.18, 0.08, 1.0), gold.lightened(0.4)],
			["pressed", Color(0.32, 0.23, 0.1, 1.0), Color.WHITE], ["disabled", Color(0.1, 0.09, 0.08, 0.6), gold.darkened(0.6)]]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = state[1]
		sb.border_color = state[2]
		sb.set_border_width_all(3)
		sb.set_corner_radius_all(12)
		b.add_theme_stylebox_override(state[0], sb)
	return b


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
