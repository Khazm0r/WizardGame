class_name LootPopup
extends CanvasLayer
## Nach einem Sieg: zeigt den gefallenen Gegenstand groß mit Bild und vergleicht ihn
## mit dem, was du an diesem Platz trägst. Anlegen oder in die Tasche stecken.
## Runen (vom Boss): in einen freien Sockel von Stab/Robe einsetzen, sonst auf den
## freien Runenplatz legen – oder einstecken.

signal done

const GOLD := GearScreen.GOLD
const W := 460.0

var item: Dictionary
var _glow: Control
var _t := 0.0
var _rune_target: Dictionary = {}   ## Rune: in diesen Gegenstand würde sie eingesetzt
var _rune_slot := false             ## Rune: kein freier Sockel, aber der Runenplatz ist frei


func setup(dropped: Dictionary) -> void:
	item = dropped
	layer = 6
	var vp := get_viewport().get_visible_rect().size
	var color := Gear.rarity_color(item)

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.015, 0.05, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var panel := PanelContainer.new()
	panel.theme = GearScreen.tooltip_theme()
	var sb :=GearScreen.fancy_style(color.darkened(0.15), true)
	sb.set_content_margin_all(24)
	panel.add_theme_stylebox_override("panel", sb)
	panel.custom_minimum_size = Vector2(W, 0)
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	panel.add_child(col)

	var rune := Gear.is_rune(item)
	_center(col, GearScreen.label("Eine Rune!" if rune else "Beute!", 30, GOLD, true))
	_center(col, GearScreen.ornament_line(260))

	# großes Bild mit pulsierendem Schein in Seltenheitsfarbe
	var art := Control.new()
	art.custom_minimum_size = Vector2(W - 48, 150)
	col.add_child(art)
	_glow = Control.new()
	_glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_glow.draw.connect(func() -> void:
		var c := _glow.size * 0.5
		var pulse := 0.85 + 0.15 * sin(_t * 3.0)
		for i in 6:
			var r := (78.0 - i * 9.0) * pulse
			_glow.draw_circle(c, r, Color(color, 0.06 + i * 0.03)))
	art.add_child(_glow)
	var tile := GearScreen.item_tile(item, "", 128)
	tile.position = Vector2((W - 48 - 128) * 0.5, 11)
	art.add_child(tile)

	_center(col, GearScreen.label(item["name"], 26, color, true))
	_center(col, GearScreen.label("%s  ·  %s" % [Gear.RARITIES[item["rarity"]]["name"], Gear.SLOT_NAMES[item["slot"]]], 15, Color(1, 1, 1, 0.6)))
	for stat: String in Gear.STAT_ORDER:
		if item["stats"].has(stat):
			var sl := GearScreen.stat_label(stat, item["stats"][stat], 21)
			sl.text += "   (%s)" % Gear.pct_label(stat, item["stats"][stat])
			_center(col, sl)

	# Vergleich mit dem, was angelegt ist
	_center(col, GearScreen.ornament_line(260))
	var worn: Dictionary = {} if rune else Gear.equipped[item["slot"]]
	if rune:
		_rune_info(col)
	elif worn.is_empty():
		_center(col, GearScreen.label("Platz frei: %s – dort trägst du noch nichts." % Gear.SLOT_NAMES[item["slot"]], 16, Color(1, 1, 1, 0.7)))
	else:
		_center(col, GearScreen.label("Angelegt: %s  (%s)" % [worn["name"], Gear.stats_line(worn)], 15, Color(1, 1, 1, 0.6)))
		var diff := GearScreen.diff_view(item, worn)
		diff.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		col.add_child(diff)

	var gap := Control.new()
	gap.custom_minimum_size.y = 4
	col.add_child(gap)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	col.add_child(row)
	var take := GearScreen.button("Einsetzen" if rune and not _rune_slot else "Anlegen", true)
	take.custom_minimum_size = Vector2(180, 46)
	if rune and _rune_target.is_empty() and not _rune_slot:
		take.disabled = true
		take.tooltip_text = "Kein freier Sockel und der Runenplatz ist belegt"
	take.pressed.connect(equip)
	row.add_child(take)
	var fits := Gear.can_add(item)
	var keep := GearScreen.button("In die Tasche" if fits else "Liegen lassen", false)
	keep.custom_minimum_size = Vector2(180, 46)
	if not fits:
		keep.tooltip_text = "Tasche ist voll (%d)" % Gear.BAG_SIZE
	keep.pressed.connect(stash)
	row.add_child(keep)

	panel.reset_size()
	panel.position = Vector2((vp.x - W) * 0.5, vp.y * 0.5 - panel.size.y * 0.5 - 20.0)
	panel.pivot_offset = panel.size * 0.5
	panel.scale = Vector2(0.85, 0.85)
	panel.modulate.a = 0.0
	var tw := create_tween().set_parallel()
	tw.tween_property(panel, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(panel, "modulate:a", 1.0, 0.2)


func _process(delta: float) -> void:
	_t += delta
	if _glow:
		_glow.queue_redraw()


func equip() -> void:
	if Gear.is_rune(item):
		if not _rune_target.is_empty():
			Gear.socket_rune(_rune_target, Gear.free_socket(_rune_target), item)
		elif _rune_slot:
			Gear.equip(item)
		_close()
		return
	Gear.equip(item)
	_close()


func stash() -> void:
	Gear.add_to_bag(item)   # bei voller Tasche bleibt es liegen
	_close()


func _close() -> void:
	done.emit()
	queue_free()


## Wohin würde die Rune kommen? Erster freier Sockel an Stab oder Robe, sonst der Runenplatz.
func _rune_info(col: VBoxContainer) -> void:
	for slot: String in Gear.SOCKET_SLOTS:
		var it: Dictionary = Gear.equipped[slot]
		if _rune_target.is_empty() and not it.is_empty() and Gear.free_socket(it) >= 0:
			_rune_target = it
	_rune_slot = _rune_target.is_empty() and Gear.equipped["rune"].is_empty()
	if _rune_slot:
		_center(col, GearScreen.label("Der Runenplatz ist noch frei.", 16, Color(0.45, 0.95, 0.5)))
	elif _rune_target.is_empty():
		_center(col, GearScreen.label("Kein freier Sockel, Runenplatz belegt – in der Tasche
aufheben und später im Ausrüstungsfenster (I) tauschen.", 15, Color(1, 1, 1, 0.65)))
	else:
		_center(col, GearScreen.label("Freier Sockel in: %s" % _rune_target["name"], 16, Color(0.45, 0.95, 0.5)))


func _center(col: VBoxContainer, c: Control) -> void:
	if c is Label:
		(c as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	else:
		c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(c)
