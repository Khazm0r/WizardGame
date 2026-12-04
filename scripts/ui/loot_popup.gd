class_name LootPopup
extends CanvasLayer
## Nach einem Sieg: zeigt den gefallenen Gegenstand und vergleicht ihn mit dem,
## was du an diesem Platz trägst. Anlegen oder in die Tasche stecken.

signal done

const GOLD := GearScreen.GOLD
const W := 520.0

var item: Dictionary


func setup(dropped: Dictionary) -> void:
	item = dropped
	layer = 6
	var vp := get_viewport().get_visible_rect().size
	var color := Gear.rarity_color(item)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", GearScreen.box_style(Color(0.07, 0.06, 0.1, 0.97), color, 14, 22, 3))
	panel.custom_minimum_size = Vector2(W, 0)
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	panel.add_child(col)

	_center(col, GearScreen.label("Beute!", 30, GOLD, true))
	_center(col, GearScreen.label(item["name"], 26, color, true))
	_center(col, GearScreen.label("%s  ·  %s" % [Gear.RARITIES[item["rarity"]]["name"], Gear.SLOT_NAMES[item["slot"]]], 16, Color(1, 1, 1, 0.6)))
	for stat: String in Gear.STAT_ORDER:
		if item["stats"].has(stat):
			_center(col, GearScreen.label(Gear.stat_text(stat, item["stats"][stat]), 22, Gear.STAT_COLORS[stat]))

	# Vergleich mit dem, was angelegt ist
	col.add_child(HSeparator.new())
	var worn: Dictionary = Gear.equipped[item["slot"]]
	if worn.is_empty():
		_center(col, GearScreen.label("Dein %s-Platz ist noch frei." % Gear.SLOT_NAMES[item["slot"]], 17, Color(1, 1, 1, 0.7)))
	else:
		_center(col, GearScreen.label("Angelegt: %s  (%s)" % [worn["name"], Gear.stats_line(worn)], 16, Color(1, 1, 1, 0.6)))
		_center(col, _diff_row(worn))

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	col.add_child(row)
	var take := GearScreen.button("Anlegen", true)
	take.custom_minimum_size = Vector2(170, 44)
	take.pressed.connect(equip)
	row.add_child(take)
	var keep := GearScreen.button("In die Tasche" if not Gear.bag_full() else "Liegen lassen", false)
	keep.custom_minimum_size = Vector2(170, 44)
	if Gear.bag_full():
		keep.tooltip_text = "Tasche ist voll (%d)" % Gear.BAG_SIZE
	keep.pressed.connect(stash)
	row.add_child(keep)

	panel.reset_size()
	panel.position = Vector2((vp.x - W) * 0.5, vp.y * 0.5 - panel.size.y * 0.5 - 40.0)
	panel.pivot_offset = panel.size * 0.5
	panel.scale = Vector2(0.85, 0.85)
	panel.modulate.a = 0.0
	var tw := create_tween().set_parallel()
	tw.tween_property(panel, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(panel, "modulate:a", 1.0, 0.2)


func equip() -> void:
	Gear.equip(item)
	_close()


func stash() -> void:
	Gear.add_to_bag(item)   # bei voller Tasche bleibt es liegen
	_close()


func _close() -> void:
	done.emit()
	queue_free()


## ▲ / ▼ je Wert gegenüber dem angelegten Gegenstand.
func _diff_row(worn: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	for stat: String in Gear.STAT_ORDER:
		var d := int(item["stats"].get(stat, 0)) - int(worn["stats"].get(stat, 0))
		if d == 0:
			continue
		var text := ("▲ " if d > 0 else "▼ ") + Gear.stat_text(stat, absi(d)).trim_prefix("+")
		row.add_child(GearScreen.label(text, 18, Color(0.45, 0.95, 0.5) if d > 0 else Color(1.0, 0.45, 0.4)))
	if row.get_child_count() == 0:
		row.add_child(GearScreen.label("gleich stark", 17, Color(1, 1, 1, 0.6)))
	return row


func _center(col: VBoxContainer, l: Control) -> void:
	if l is Label:
		(l as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(l)
