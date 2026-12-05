class_name StatsScreen
extends CanvasLayer
## Übersicht (Taste Tab): deine Klasse, alle Werte mit Prozent und Obergrenze,
## angelegte Ausrüstung und der Fortschritt der Expedition. Tab oder Esc schließt.

signal closed

const GOLD := GearScreen.GOLD
const DESIGN := Vector2(1600, 900)
## Wo im Hub das Shard-Tor zum Gebiet steht (Index wie Expedition.LEVELS, vom Startpunkt aus gesehen)
const GATE_SIDES := ["violetter Shard-Anker (Totenmark)", "grüner Shard-Anker (Hain)", "blauer Shard-Anker (Frost)"]
## Farbe je Gebiet (wie die Tore im Hub)
const LEVEL_COLORS := [Color(0.72, 0.5, 1.0), Color(0.25, 1.0, 0.62), Color(0.56, 0.89, 1.0)]

var _canvas: Control
var _root: Control


func _ready() -> void:
	layer = 6
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.theme = GearScreen.tooltip_theme()
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.015, 0.05, 0.78)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	_canvas = Control.new()
	_canvas.size = DESIGN
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_canvas)
	get_viewport().size_changed.connect(_fit)
	_fit()

	var title := GearScreen.label("Übersicht", 40, Color(1.0, 0.94, 0.8), true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.position = Vector2(0, 26)
	title.size = Vector2(DESIGN.x, 52)
	_canvas.add_child(title)
	var line := GearScreen.ornament_line(420)
	line.position = Vector2((DESIGN.x - 420) * 0.5, 80)
	_canvas.add_child(line)

	_build_hero(Rect2(110, 120, 380, 660))
	_build_stats(Rect2(520, 120, 600, 395))
	_build_gear(Rect2(520, 530, 600, 250))
	_build_expedition(Rect2(1150, 120, 340, 660))

	var hint := GearScreen.label("Maus über einen Wert: Details  ·  I: Ausrüstung  ·  Tab / Esc: schließen", 15, Color(1, 1, 1, 0.5))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.position = Vector2(0, 812)
	hint.size = Vector2(DESIGN.x, 24)
	_canvas.add_child(hint)

	_root.modulate.a = 0.0
	create_tween().tween_property(_root, "modulate:a", 1.0, 0.16)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo \
			and event.keycode in [KEY_TAB, KEY_ESCAPE]:
		get_viewport().set_input_as_handled()
		close()


func close() -> void:
	closed.emit()
	queue_free()


func _fit() -> void:
	var vp := get_viewport().get_visible_rect().size
	var s := minf(vp.x / DESIGN.x, vp.y / DESIGN.y)
	_canvas.scale = Vector2(s, s)
	_canvas.position = (vp - DESIGN * s) * 0.5


func _panel(rect: Rect2, accent: Color, title: String) -> VBoxContainer:
	var p := PanelContainer.new()
	p.position = rect.position
	p.custom_minimum_size = rect.size
	p.size = rect.size
	p.add_theme_stylebox_override("panel", GearScreen.fancy_style(accent))
	_canvas.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	if title != "":
		var t := GearScreen.label(title, 22, GOLD, true)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(t)
		var l := GearScreen.ornament_line(rect.size.x - 60)
		l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(l)
	return v


# ---------------------------------------------------------------- Klasse

func _build_hero(rect: Rect2) -> void:
	var spec := Expedition.spec
	var cls: Dictionary = {}
	for c: Dictionary in SpellLibrary.CLASSES:
		if spec in c["specs"]:
			cls = c
	var accent: Color = cls.get("color", GOLD.darkened(0.25))
	var v := _panel(rect, accent.darkened(0.15), "")
	var art := PanelContainer.new()
	art.custom_minimum_size = Vector2(rect.size.x - 32, 430)
	art.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	art.add_theme_stylebox_override("panel", GearScreen.box_style(Color(0.06, 0.05, 0.09), accent.darkened(0.3), 10, 0, 0))
	v.add_child(art)
	if not cls.is_empty() and ResourceLoader.exists(ClassScreen.ART_DIR % cls["id"]):
		var tex := TextureRect.new()
		tex.texture = load(ClassScreen.ART_DIR % cls["id"])
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.add_child(tex)
	else:
		var none := GearScreen.label("?", 120, Color(1, 1, 1, 0.12), true)
		none.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		art.add_child(none)
	if cls.is_empty():
		_center(v, GearScreen.label("Keine Klasse gewählt", 26, Color(1, 1, 1, 0.7), true))
		var t := GearScreen.label("Die Klasse wählst du in Aetherhold mit K.", 15, Color(1, 1, 1, 0.5))
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_center(v, t)
		return
	var info: Dictionary = SpellLibrary.SPECS[spec]
	_center(v, GearScreen.label(info["name"], 32, accent.lightened(0.35), true))
	_center(v, GearScreen.label("%s  ·  %s" % [cls["name"], info["tags"]], 16, Color(1, 1, 1, 0.7)))
	var school: StringName = info.get("school", &"")
	if school != &"":
		_center(v, GearScreen.label("Schule: " + Schools.title(school), 15, Schools.color(school).lightened(0.3)))
	var chip := ClassScreen.speed_chip(Gear.tempo(spec))
	chip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(chip)
	_center(v, GearScreen.label("%d Zauber dabei · Ultimate: %s" % [Expedition.loadout.size(),
		SpellLibrary.make_card(info["ultimate"]).title], 14, Color(1, 1, 1, 0.5)))


# ---------------------------------------------------------------- Werte

func _build_stats(rect: Rect2) -> void:
	var v := _panel(rect, GOLD.darkened(0.25), "Werte")
	v.add_theme_constant_override("separation", 12)
	var hp := Gear.total("leben")
	_stat(v, "leben", "%d" % (Gear.BASE_HP + hp), "Leben",
		"Grundleben %d  +%d durch Ausrüstung" % [Gear.BASE_HP, hp], clampf(hp / 100.0, 0.0, 1.0))
	for stat: String in ["schaden", "schutz", "geschwindigkeit"]:
		var flat := Gear.total(stat)
		var cap: float = Gear.CURVE[stat][0]
		var p := Gear.pct(stat, flat)
		var sub := "%d Punkte  ·  höchstens %d %%" % [flat, roundi(cap * 100.0)]
		if stat == "geschwindigkeit" and Expedition.spec != &"":
			sub += "  ·  Tempo %d → %d" % [SpellLibrary.spec_speed(Expedition.spec), Gear.tempo(Expedition.spec)]
		_stat(v, stat, Gear.pct_label(stat, flat), Gear.STAT_NAMES[stat], sub, p / cap)


## Eine Zeile: Farbpunkt, Name, großer Wert, Balken (Anteil an der Obergrenze), Unterzeile.
func _stat(v: VBoxContainer, stat: String, value: String, name: String, sub: String, fill: float) -> void:
	var col: Color = Gear.STAT_COLORS[stat]
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	box.mouse_default_cursor_shape = Control.CURSOR_HELP
	box.tooltip_text = Gear.pct_tooltip(stat, Gear.total(stat))
	v.add_child(box)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(row)
	var n := GearScreen.label(name, 20, Color(1, 1, 1, 0.85), true)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(n)
	row.add_child(GearScreen.label(value, 26, col, true))
	var bar := Control.new()
	bar.custom_minimum_size = Vector2(0, 10)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shown := [0.0]
	bar.draw.connect(func() -> void:
		var r := Rect2(Vector2.ZERO, bar.size)
		bar.draw_rect(r, Color(1, 1, 1, 0.07))
		var w: float = r.size.x * float(shown[0])
		if w > 1.0:
			bar.draw_rect(Rect2(0, 0, w, r.size.y), col.darkened(0.15))
			bar.draw_rect(Rect2(0, 0, w, r.size.y * 0.4), Color(col.lightened(0.4), 0.5))
		# Viertel-Markierungen
		for k in range(1, 4):
			var x := r.size.x * k / 4.0
			bar.draw_line(Vector2(x, 0), Vector2(x, r.size.y), Color(0, 0, 0, 0.5), 1.0))
	box.add_child(bar)
	var tw := bar.create_tween()
	tw.tween_method(func(f: float) -> void:
		shown[0] = f
		bar.queue_redraw(), 0.0, clampf(fill, 0.0, 1.0), 0.6).set_delay(0.1).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	box.add_child(GearScreen.label(sub, 13, Color(1, 1, 1, 0.45)))


# ---------------------------------------------------------------- Ausrüstung

## Alle Plätze in Reihen zu 4: Bild, darunter Name (leer: Platzname). Maus drüber: Details.
func _build_gear(rect: Rect2) -> void:
	var v := _panel(rect, GOLD.darkened(0.25), "Ausrüstung")
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 8)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(grid)
	for slot: String in Gear.SLOTS:
		var item: Dictionary = Gear.equipped[slot]
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 2)
		col.custom_minimum_size.x = 128
		grid.add_child(col)
		var tile := GearScreen.item_tile(item, slot, 50)
		tile.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		tile.tooltip_text = GearScreen.item_tooltip(item) if not item.is_empty() else "%s: leer" % Gear.slot_title(slot)
		col.add_child(tile)
		var n := GearScreen.label(Gear.slot_title(slot) if item.is_empty() else item["name"], 13,
			Color(1, 1, 1, 0.35) if item.is_empty() else Gear.rarity_color(item))
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		n.clip_text = true
		n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		n.custom_minimum_size.x = 128
		col.add_child(n)


# ---------------------------------------------------------------- Expedition

func _build_expedition(rect: Rect2) -> void:
	if not Expedition.active:
		_build_levels(rect)
		return
	var tint: Color = LEVEL_COLORS[mini(Expedition.level, LEVEL_COLORS.size() - 1)]
	var v := _panel(rect, tint.darkened(0.35), "Expedition")
	var area := GearScreen.label(Expedition.level_name(), 21, tint.lerp(Color(1.0, 0.96, 0.85), 0.6), true)
	area.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	area.custom_minimum_size.x = rect.size.x - 40
	_center(v, area)
	var beaten := Expedition.BOSS - Expedition.guards_left()
	_center(v, GearScreen.label("Wächter besiegt", 16, Color(1, 1, 1, 0.6)))
	_center(v, GearScreen.label("%d / %d" % [beaten, Expedition.BOSS], 44, Color(1.0, 0.9, 0.7), true))
	var gap := Control.new()
	gap.custom_minimum_size.y = 6
	v.add_child(gap)
	for i in Expedition.ENEMIES.size():
		var info: Dictionary = Expedition.ENEMIES[i]
		var done: bool = i < Expedition.defeated.size() and Expedition.defeated[i]
		var boss := Expedition.is_boss(i)
		var row := PanelContainer.new()
		var accent := Color(0.8, 0.45, 1.0) if boss else Color(1.0, 0.45, 0.4)
		if done:
			accent = Color(0.45, 0.9, 0.5)
		row.add_theme_stylebox_override("panel", GearScreen.box_style(Color(0.08, 0.07, 0.12, 0.9), Color(accent, 0.6), 8, 10, 1))
		v.add_child(row)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		row.add_child(h)
		h.add_child(GearScreen.label("✓" if done else ("♛" if boss else "⚔"), 20, accent, true))
		var n := GearScreen.label(("Boss: " if boss else "") + str(info["name"]), 17,
			Color(1, 1, 1, 0.45) if done else Color(1, 0.96, 0.88))
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		n.clip_text = true
		n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		h.add_child(n)
		var state := "besiegt" if done else ("wartet" if boss and Expedition.guards_left() > 0 else "offen")
		h.add_child(GearScreen.label(state, 14, Color(accent, 0.85)))
	var boss_name := str(Expedition.ENEMIES[Expedition.BOSS]["name"])
	var note := GearScreen.label("Besiege die drei Wächter dieses Gebiets – dann stellt sich der Boss: %s. Er lässt immer eine Rune fallen." % boss_name, 14, Color(1, 1, 1, 0.5))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.x = rect.size.x - 40
	v.add_child(note)


## Im Hub (keine Expedition unterwegs): alle Gebiete mit ihrem Tor, den Wächtern und dem Boss.
func _build_levels(rect: Rect2) -> void:
	var v := _panel(rect, Color(0.55, 0.8, 1.0).darkened(0.35), "Gebiete")
	var intro := GearScreen.label("Gerade keine Expedition. Jeder offene Shard-Anker in Aetherhold führt in ein anderes Gebiet:", 15, Color(1, 1, 1, 0.6))
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.custom_minimum_size.x = rect.size.x - 40
	v.add_child(intro)
	for i in Expedition.LEVELS.size():
		var lvl: Dictionary = Expedition.LEVELS[i]
		var tint: Color = LEVEL_COLORS[mini(i, LEVEL_COLORS.size() - 1)]
		var open := ResourceLoader.exists(str(lvl["world"]))
		var box := PanelContainer.new()
		box.add_theme_stylebox_override("panel", GearScreen.box_style(Color(0.08, 0.07, 0.12, 0.9), Color(tint, 0.6), 8, 10, 1))
		v.add_child(box)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 3)
		box.add_child(col)
		var side: String = GATE_SIDES[i] if i < GATE_SIDES.size() else "Shard-Tor"
		col.add_child(GearScreen.label(side + ("" if open else "  ·  noch versiegelt"), 13, Color(tint.lightened(0.2), 0.85)))
		var n := GearScreen.label(str(lvl["name"]), 19, tint.lerp(Color(1.0, 0.96, 0.85), 0.6), true)
		n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		n.custom_minimum_size.x = rect.size.x - 64
		col.add_child(n)
		var enemies: Array = lvl["enemies"]
		for k in enemies.size():
			var boss := Expedition.is_boss(k)
			col.add_child(GearScreen.label(("♛  Boss: " if boss else "⚔  ") + str(enemies[k]["name"]), 15,
				Color(0.85, 0.6, 1.0) if boss else Color(1, 0.96, 0.88, 0.8)))
	var note := GearScreen.label("In jedem Gebiet warten drei Wächter und ein Boss. Der Boss lässt immer eine Rune fallen.", 14, Color(1, 1, 1, 0.5))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.x = rect.size.x - 40
	v.add_child(note)


func _center(v: VBoxContainer, l: Label) -> void:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
