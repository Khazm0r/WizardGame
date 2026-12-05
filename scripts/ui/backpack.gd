class_name Backpack
extends CanvasLayer
## Rucksack (Taste B): kleines Fenster unten rechts, die Welt bleibt sichtbar und man
## kann weiterlaufen. 24 Plätze (6 × 4), gleiche Gegenstände stapeln sich bis 99×.
## Klick: Details unten im Fenster · Doppelklick: anlegen (Runen: in freien Sockel,
## sonst auf den Runenplatz).
## B oder Esc schließt.

signal closed

const GOLD := GearScreen.GOLD
const DESIGN := Vector2(1600, 900)   ## Maße gelten für 1600×900 und werden mitskaliert
const COLS := 6
const TILE := 52
const GAP := 6
const MARGIN := Vector2(22, 22)      ## Abstand zum Bildschirmrand
const DETAIL_H := 86.0

var _holder: Control
var _panel: PanelContainer
var _title: Label
var _grid: GridContainer
var _detail: VBoxContainer
var _selected: Dictionary = {}
var _closing := false


func _ready() -> void:
	layer = 6
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE   # Klicks daneben gehen an die Welt
	root.theme = GearScreen.tooltip_theme()
	add_child(root)
	_holder = Control.new()
	_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_holder)

	_panel = PanelContainer.new()
	var sb := GearScreen.fancy_style(GOLD.darkened(0.25))
	sb.set_content_margin_all(14)
	_panel.add_theme_stylebox_override("panel", sb)
	_holder.add_child(_panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	_panel.add_child(col)

	_title = GearScreen.label("", 22, Color(1.0, 0.94, 0.8), true)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_title)
	var line := GearScreen.ornament_line(COLS * (TILE + GAP) - GAP)
	col.add_child(line)

	_grid = GridContainer.new()
	_grid.columns = COLS
	_grid.add_theme_constant_override("h_separation", GAP)
	_grid.add_theme_constant_override("v_separation", GAP)
	col.add_child(_grid)

	col.add_child(GearScreen.ornament_line(COLS * (TILE + GAP) - GAP))
	_detail = VBoxContainer.new()
	_detail.add_theme_constant_override("separation", 3)
	_detail.custom_minimum_size = Vector2(COLS * (TILE + GAP) - GAP, DETAIL_H)
	col.add_child(_detail)

	_refresh()
	get_viewport().size_changed.connect(_place)
	_place()
	# von unten rechts hereingleiten
	var final_pos := _holder.position
	_holder.position = final_pos + Vector2(60, 40) * _holder.scale
	_holder.modulate.a = 0.0
	var tw := create_tween().set_parallel()
	tw.tween_property(_holder, "position", final_pos, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_holder, "modulate:a", 1.0, 0.18)


func _input(event: InputEvent) -> void:
	if _closing:
		return
	if event is InputEventKey and event.pressed and not event.echo \
			and event.keycode in [KEY_B, KEY_ESCAPE]:
		get_viewport().set_input_as_handled()
		close()


func close() -> void:
	if _closing:
		return
	_closing = true
	closed.emit()
	var tw := create_tween().set_parallel()
	tw.tween_property(_holder, "position", _holder.position + Vector2(60, 40) * _holder.scale, 0.16) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(_holder, "modulate:a", 0.0, 0.16)
	tw.chain().tween_callback(queue_free)


## Unten rechts andocken, mit dem Fenster skalieren.
func _place() -> void:
	if _closing:
		return
	var vp := get_viewport().get_visible_rect().size
	var s := minf(vp.x / DESIGN.x, vp.y / DESIGN.y)
	_panel.reset_size()
	_holder.scale = Vector2(s, s)
	_holder.position = vp - (_panel.size + MARGIN) * s


# ---------------------------------------------------------------- Inhalt

func _refresh() -> void:
	if not _selected.is_empty() and not Gear.in_bag(_selected):
		_selected = {}
	_title.text = "Rucksack  (%d / %d)" % [Gear.bag.size(), Gear.BAG_SIZE]
	for c in _grid.get_children():
		c.queue_free()
	for i in Gear.BAG_SIZE:
		var item: Dictionary = Gear.bag[i] if i < Gear.bag.size() else {}
		var tile := GearScreen.item_tile(item, "", TILE, is_same(item, _selected) and not item.is_empty())
		if not item.is_empty():
			tile.tooltip_text = GearScreen.item_tooltip(item)
			tile.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			tile.gui_input.connect(_on_item_input.bind(item))
		_grid.add_child(tile)
	_fill_detail()


func _fill_detail() -> void:
	for c in _detail.get_children():
		c.queue_free()
	if _selected.is_empty():
		var l := GearScreen.label("Klick: Details  ·  Doppelklick: anlegen\nB / Esc: schließen", 14, Color(1, 1, 1, 0.45))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_detail.add_child(l)
		return
	var item := _selected
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	var n := GearScreen.label(item["name"], 18, Gear.rarity_color(item), true)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	n.clip_text = true
	head.add_child(n)
	var kind := "%s · %s" % [Gear.RARITIES[item["rarity"]]["name"], Gear.SLOT_NAMES[item["slot"]]]
	if Gear.count(item) > 1:
		kind += "  ×%d" % Gear.count(item)
	head.add_child(GearScreen.label(kind, 13, Color(1, 1, 1, 0.55)))
	_detail.add_child(head)
	var st := GearScreen.label(Gear.stats_line(item), 14, Color(1, 0.97, 0.9, 0.85))
	st.mouse_filter = Control.MOUSE_FILTER_PASS
	st.clip_text = true
	st.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	st.tooltip_text = GearScreen.item_tooltip(item)
	_detail.add_child(st)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_detail.add_child(row)
	if Gear.is_rune(item):
		var target := _rune_target()
		var put := _small_button("Einsetzen", true)
		if target.is_empty():
			put.disabled = true
			put.tooltip_text = "Kein freier Sockel an Stab oder Robe"
		else:
			put.tooltip_text = "In %s einsetzen" % target["name"]
			put.pressed.connect(func() -> void:
				Gear.socket_rune(target, Gear.free_socket(target), item)
				_refresh())
		row.add_child(put)
		var worn_rune: Dictionary = Gear.equipped["rune"]
		var wear := _small_button("Anlegen", target.is_empty())
		if not Gear.room_to_swap(item, worn_rune):
			wear.disabled = true
			wear.tooltip_text = "Rucksack ist voll – kein Platz für %s" % worn_rune["name"]
		elif worn_rune.is_empty():
			wear.tooltip_text = "Auf den Runenplatz legen"
		else:
			wear.tooltip_text = "Runenplatz: tauscht gegen %s (%s)" % [worn_rune["name"], Gear.stats_line(worn_rune)]
		wear.pressed.connect(func() -> void:
			Gear.equip(item)
			_refresh())
		row.add_child(wear)
	else:
		var take := _small_button("Anlegen", true)
		var worn: Dictionary = Gear.equipped[item["slot"]]
		if not Gear.room_to_swap(item, worn):
			take.disabled = true
			take.tooltip_text = "Rucksack ist voll – kein Platz für %s" % worn["name"]
		elif not worn.is_empty():
			take.tooltip_text = "Tauscht gegen %s (%s)" % [worn["name"], Gear.stats_line(worn)]
		take.pressed.connect(func() -> void:
			Gear.equip(item)
			_refresh())
		row.add_child(take)
	var drop := _small_button("Wegwerfen", false)
	drop.pressed.connect(func() -> void:
		Gear.discard(item)
		_refresh())
	row.add_child(drop)
	if Gear.count(item) > 1:
		var all := _small_button("Alle (%d)" % Gear.count(item), false)
		all.tooltip_text = "Den ganzen Stapel wegwerfen"
		all.pressed.connect(func() -> void:
			Gear.discard(item, true)
			_refresh())
		row.add_child(all)


func _small_button(text: String, main: bool) -> Button:
	var b := GearScreen.button(text, main)
	b.custom_minimum_size = Vector2(0, 30)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 14)
	return b


## Erster freier Sockel an Stab oder Robe (der Gegenstand, nicht der Index).
func _rune_target() -> Dictionary:
	for slot: String in Gear.SOCKET_SLOTS:
		var it: Dictionary = Gear.equipped[slot]
		if not it.is_empty() and Gear.free_socket(it) >= 0:
			return it
	return {}


func _on_item_input(event: InputEvent, item: Dictionary) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if event.double_click:
		if Gear.is_rune(item):
			var target := _rune_target()
			if not target.is_empty():
				Gear.socket_rune(target, Gear.free_socket(target), item)
			else:
				Gear.equip(item)   # kein freier Sockel: auf den Runenplatz (tauscht)
		else:
			Gear.equip(item)
	else:
		_selected = item
	_refresh.call_deferred()
