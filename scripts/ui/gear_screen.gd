class_name GearScreen
extends CanvasLayer
## Ausrüstung (Taste I): in der Mitte deine Figur (mit der Maus drehbar), drumherum
## 8 Plätze wie bei einer Anziehpuppe – links Hut, Robe, Hose, Schuhe, rechts Stab,
## Ring, Amulett und der Runenplatz. Ganz rechts deine Werte, unten die Tasche.
## Gegenstand anklicken = Details, Doppelklick = anlegen.
## Stab und Robe haben Runensockel: Rune wählen, dann auf einen Sockel klicken.
## Eine Rune kann außerdem direkt auf den Runenplatz gelegt werden.
## Werte sind flache Punkte – mit der Maus drüber zeigt der Tooltip die Prozent.
## I oder Esc schließt.

signal closed

const GOLD := Color(0.93, 0.74, 0.32)
const INK := Color(0.055, 0.045, 0.085, 0.94)
const DESIGN := Vector2(1600, 900)     ## Layout ist dafür entworfen und wird auf das Fenster skaliert
## Bilder – zur Laufzeit geladen. Stab/Robe/Amulett/Ring/Rune gemalt (Meshy),
## Hut/Hose/Schuhe aus 3D-Modellen gerendert (Quaternius-Kleidung, Hut selbst gebaut).
const BG_PATH := "res://assets/ui/gear_background.png"
const ICON_PATHS := {
	"hut": "res://assets/ui/icon_hut.png",
	"hose": "res://assets/ui/icon_hose.png",
	"schuhe": "res://assets/ui/icon_schuhe.png",
	"stab": "res://assets/ui/icon_stab.png",
	"robe": "res://assets/ui/icon_robe.png",
	"amulett": "res://assets/ui/icon_amulett.png",
	"ring": "res://assets/ui/icon_ring.png",
	"rune": "res://assets/ui/rune.png",
}
const BASE_HP := Gear.BASE_HP
const BAG_COLS := 12
const BAG_TILE := 58
## Platz-Karten: links und rechts der Figur je 4 untereinander
const CARD_SIZE := Vector2(300, 122)
const CARD_TOP := 100.0
const CARD_STEP := 130.0
const CARD_X_LEFT := 285.0
const CARD_X_RIGHT := 1012.0
const CARD_TILE := 70
const LEFT_SLOTS := ["hut", "robe", "hose", "schuhe"]
const RIGHT_SLOTS := ["stab", "ring", "amulett", "rune"]

var _canvas: Control
var _slot_cards := {}             ## slot -> PanelContainer (wird bei _refresh neu gefüllt)
var _stats_box: VBoxContainer
var _detail: VBoxContainer
var _bag_title: Label
var _bag_grid: GridContainer
var _selected: Dictionary = {}    ## angeklickter Gegenstand
var _figure_pivot: Node3D
var _figure_view: TextureRect
var _figure_vp: SubViewport
var _figure_cam: Camera3D
var _root: Control
var _bg: TextureRect
var _dragging := false

## Mitte des Siegels im Hintergrundbild (Anteil von Breite/Höhe)
const SEAL_UV := Vector2(0.5015, 0.634)
const FIGURE_SIZE := Vector2(430, 516)
const REF_SCALE := 900.0 / 768.0   ## Hintergrund-Skalierung bei 1600×900


func _ready() -> void:
	layer = 6
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.theme = tooltip_theme()
	add_child(root)
	_root = root

	var bg := TextureRect.new()
	_bg = bg
	bg.texture = load(BG_PATH)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	root.add_child(bg)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.015, 0.05, 0.35)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(shade)

	_canvas = Control.new()
	_canvas.size = DESIGN
	root.add_child(_canvas)
	get_viewport().size_changed.connect(_fit)
	_fit()

	_build_header()
	_build_figure()
	_fit()
	for i in LEFT_SLOTS.size():
		_slot_cards[LEFT_SLOTS[i]] = _slot_card(Vector2(CARD_X_LEFT, CARD_TOP + i * CARD_STEP))
	for i in RIGHT_SLOTS.size():
		_slot_cards[RIGHT_SLOTS[i]] = _slot_card(Vector2(CARD_X_RIGHT, CARD_TOP + i * CARD_STEP))
	_build_stats()
	_build_bag()

	var hint := label("Klick: Details  ·  Doppelklick: anlegen  ·  Rune: in einen Sockel oder auf den Runenplatz  ·  Maus über Werte: Prozent  ·  Figur drehen: ziehen  ·  I / Esc: schließen", 15, Color(1, 1, 1, 0.5))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.position = Vector2(0, 858)
	hint.size = Vector2(DESIGN.x, 24)
	_canvas.add_child(hint)

	_refresh()
	root.modulate.a = 0.0
	create_tween().tween_property(root, "modulate:a", 1.0, 0.18)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo \
			and event.keycode in [KEY_I, KEY_ESCAPE]:
		get_viewport().set_input_as_handled()
		close()


func _process(delta: float) -> void:
	if _figure_pivot and not _dragging:
		_figure_pivot.rotation.y = lerp_angle(_figure_pivot.rotation.y, 0.0, 1.5 * delta)


func close() -> void:
	closed.emit()
	queue_free()


## Layout (1600×900) mittig ins Fenster einpassen, Figur aufs Siegel stellen.
func _fit() -> void:
	var vp := get_viewport().get_visible_rect().size
	var s := minf(vp.x / DESIGN.x, vp.y / DESIGN.y)
	_canvas.scale = Vector2(s, s)
	_canvas.position = (vp - DESIGN * s) * 0.5
	if _figure_view == null:
		return
	# Hintergrund ist "cover" skaliert: wo liegt das Siegel auf dem Bildschirm?
	var img := Vector2(_bg.texture.get_size())
	var k := maxf(vp.x / img.x, vp.y / img.y)
	var seal := (vp - img * k) * 0.5 + SEAL_UV * img * k
	var size := FIGURE_SIZE * (k / REF_SCALE)
	# Fußpunkt der Figur (Ursprung) liegt bei diesem Anteil des Bilds
	var feet := _figure_cam.unproject_position(Vector3.ZERO) / Vector2(_figure_vp.size)
	_figure_view.size = size
	_figure_view.position = seal - feet * size
	# in echter Fensterauflösung rendern, damit die Figur scharf bleibt
	var px := get_viewport().get_screen_transform().get_scale().y
	_figure_vp.size = Vector2i((size * maxf(px, 1.0)).round())


# ---------------------------------------------------------------- Aufbau

func _build_header() -> void:
	var title := label("Ausrüstung", 40, Color(1.0, 0.94, 0.8), true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.position = Vector2(0, 22)
	title.size = Vector2(DESIGN.x, 50)
	_canvas.add_child(title)
	var line := ornament_line(420)
	line.position = Vector2((DESIGN.x - 420) * 0.5, 76)
	_canvas.add_child(line)


## Die eigene Spielfigur in einem eigenen kleinen 3D-Raum. Sie wird in voller
## Bildschirmauflösung gerendert (scharf) und so platziert, dass sie mitten auf dem
## Siegel des Hintergrundbilds steht – egal welches Seitenverhältnis das Fenster hat.
func _build_figure() -> void:
	_figure_view = TextureRect.new()
	_figure_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_figure_view.stretch_mode = TextureRect.STRETCH_SCALE
	_figure_view.mouse_filter = Control.MOUSE_FILTER_STOP
	_figure_view.gui_input.connect(_on_figure_input)
	_root.add_child(_figure_view)
	_root.move_child(_figure_view, 2)   # über dem Hintergrund, unter allen Feldern
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.size = Vector2i(500, 600)
	add_child(vp)
	_figure_vp = vp
	_figure_view.texture = vp.get_texture()

	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.55, 0.55, 0.75)
	env.environment.ambient_light_energy = 0.7
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	vp.add_child(env)
	var key := DirectionalLight3D.new()
	key.light_color = Color(1.0, 0.9, 0.72)
	key.light_energy = 1.5
	key.rotation_degrees = Vector3(-35, 25, 0)
	vp.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.light_color = Color(0.5, 0.7, 1.0)
	rim.light_energy = 1.6
	rim.rotation_degrees = Vector3(-15, 160, 0)
	vp.add_child(rim)

	var cam := Camera3D.new()
	cam.fov = 30.0
	cam.position = Vector3(0, 1.05, 4.3)
	vp.add_child(cam)
	cam.look_at(Vector3(0, 0.88, 0))
	_figure_cam = cam

	_figure_pivot = Node3D.new()
	vp.add_child(_figure_pivot)
	var fig := ModularCharacter.new()
	var look := _player_look()
	fig.body = look[0]
	fig.outfit = look[1]
	fig.hair = look[2]
	fig.start_animation = "Idle_Loop"
	_figure_pivot.add_child(fig)


## Aussehen der Spielfigur aus der aktuellen Szene übernehmen (sonst Standard).
func _player_look() -> Array:
	var scene := get_tree().current_scene
	if scene:
		var fig := scene.get_node_or_null("Spielfigur/Body/Figur") as ModularCharacter
		if fig:
			return [fig.body, fig.outfit, fig.hair]
	return ["Male", "Ranger", "Hair_SimpleParted"]


func _on_figure_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
	elif event is InputEventMouseMotion and _dragging:
		_figure_pivot.rotation.y += event.relative.x * 0.012


func _slot_card(pos: Vector2) -> PanelContainer:
	var card := PanelContainer.new()
	card.position = pos
	card.custom_minimum_size = CARD_SIZE
	card.size = CARD_SIZE
	_canvas.add_child(card)
	return card


func _build_stats() -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", fancy_style(GOLD.darkened(0.25)))
	panel.position = Vector2(1320, 110)
	panel.custom_minimum_size = Vector2(260, 560)
	_canvas.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	panel.add_child(col)
	var t := label("Werte", 24, GOLD, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(t)
	col.add_child(ornament_line(210))
	_stats_box = VBoxContainer.new()
	_stats_box.add_theme_constant_override("separation", 6)
	col.add_child(_stats_box)
	var spacer := Control.new()
	spacer.custom_minimum_size.y = 6
	col.add_child(spacer)
	col.add_child(ornament_line(210))
	_detail = VBoxContainer.new()
	_detail.add_theme_constant_override("separation", 6)
	col.add_child(_detail)


func _build_bag() -> void:
	_bag_title = label("", 20, Color(1.0, 0.94, 0.8), true)
	_bag_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bag_title.position = Vector2(0, 640)
	_bag_title.size = Vector2(DESIGN.x, 30)
	_canvas.add_child(_bag_title)
	# 24 Plätze in 2 Reihen zu 12
	_bag_grid = GridContainer.new()
	_bag_grid.columns = BAG_COLS
	_bag_grid.add_theme_constant_override("h_separation", 6)
	_bag_grid.add_theme_constant_override("v_separation", 6)
	_bag_grid.position = Vector2((DESIGN.x - (BAG_COLS * (BAG_TILE + 6) - 6)) * 0.5, 674)
	_canvas.add_child(_bag_grid)


# ---------------------------------------------------------------- Inhalt

func _refresh() -> void:
	for slot: String in Gear.SLOTS:
		_fill_slot(_slot_cards[slot], slot)
	_fill_stats()
	_fill_detail()

	_bag_title.text = "Rucksack  (%d / %d)" % [Gear.bag.size(), Gear.BAG_SIZE]
	for c in _bag_grid.get_children():
		c.queue_free()
	for i in Gear.BAG_SIZE:
		var item: Dictionary = Gear.bag[i] if i < Gear.bag.size() else {}
		var tile := item_tile(item, "", BAG_TILE, is_same(item, _selected) and not item.is_empty())
		if not item.is_empty():
			tile.tooltip_text = item_tooltip(item)
			tile.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			tile.gui_input.connect(_on_item_input.bind(item))
		_bag_grid.add_child(tile)


## Eine Platz-Karte: links das Bild (darunter ggf. Runensockel), rechts Platzname,
## Gegenstandsname und Werte (jeder Wert in seiner Farbe).
func _fill_slot(card: PanelContainer, slot: String) -> void:
	var item: Dictionary = Gear.equipped[slot]
	var accent := Color(1, 1, 1, 0.18) if item.is_empty() else Gear.rarity_color(item)
	var sb := fancy_style(accent.darkened(0.1), is_same(item, _selected) and not item.is_empty())
	sb.set_content_margin_all(10)
	card.add_theme_stylebox_override("panel", sb)
	for c in card.get_children():
		c.queue_free()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(row)
	var left := VBoxContainer.new()
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	left.add_theme_constant_override("separation", 4)
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(left)
	var tile := item_tile(item, slot, CARD_TILE)
	tile.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	left.add_child(tile)
	# Runensockel (Stab und Robe) klein unter dem Bild
	if not item.is_empty() and Gear.sockets(item) > 0:
		var sockets := HBoxContainer.new()
		sockets.alignment = BoxContainer.ALIGNMENT_CENTER
		sockets.add_theme_constant_override("separation", 6)
		left.add_child(sockets)
		var runes: Array = item["runes"]
		for i in runes.size():
			sockets.add_child(_socket(item, i))

	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 2)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(col)
	col.add_child(label(Gear.slot_title(slot).to_upper(), 13, Color(1, 1, 1, 0.5), true))
	var name_l := label("leer" if item.is_empty() else item["name"], 18,
		Color(1, 1, 1, 0.35) if item.is_empty() else Gear.rarity_color(item), true)
	name_l.clip_text = true
	name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_l.custom_minimum_size.x = 60
	col.add_child(name_l)
	if item.is_empty():
		var hint: String = "Rune hierher legen" if slot == "rune" else "Hauptwert: " + Gear.STAT_NAMES[Gear.MAIN_STAT[slot]]
		col.add_child(label(hint, 13, Color(1, 1, 1, 0.3)))
	else:
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 10)
		flow.add_theme_constant_override("v_separation", 0)
		flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(flow)
		var st := Gear.item_stats(item)
		for stat: String in Gear.STAT_ORDER:
			if st.has(stat):
				var l := label(Gear.stat_text(stat, int(st[stat])), 14, Gear.STAT_COLORS[stat])
				flow.add_child(l)
		card.tooltip_text = item_tooltip(item)
	if not item.is_empty():
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		if not card.gui_input.is_connected(_on_slot_input):
			card.gui_input.connect(_on_slot_input.bind(slot))
	else:
		card.tooltip_text = ""
		card.mouse_default_cursor_shape = Control.CURSOR_ARROW


func _fill_stats() -> void:
	for c in _stats_box.get_children():
		c.queue_free()
	if Expedition.spec != &"" and SpellLibrary.SPECS.has(Expedition.spec):
		_stat_row("Klasse", str(SpellLibrary.SPECS[Expedition.spec]["name"]), Color(1.0, 0.94, 0.8))
		_stat_row("Tempo", "%d" % Gear.tempo(Expedition.spec), Gear.STAT_COLORS["geschwindigkeit"],
			"Klasse %d + Geschwindigkeit" % SpellLibrary.spec_speed(Expedition.spec),
			"Tempo im Kampf: höher = öfter dran (100 = normal).\nGrundwert der Klasse, Geschwindigkeit der Ausrüstung erhöht ihn.")
	var hp := Gear.total("leben")
	_stat_row("Leben", "%d" % (BASE_HP + hp), Gear.STAT_COLORS["leben"],
		"+%d durch Ausrüstung" % hp if hp > 0 else "Grundleben", Gear.pct_tooltip("leben", hp))
	for stat: String in ["schaden", "schutz", "geschwindigkeit"]:
		var v := Gear.total(stat)
		_stat_row(Gear.STAT_NAMES[stat], "%d" % v, Gear.STAT_COLORS[stat],
			"Maus drüber: in Prozent", Gear.pct_tooltip(stat, v))
	var worn := 0
	for slot: String in Gear.SLOTS:
		worn += 0 if Gear.equipped[slot].is_empty() else 1
	_stat_row("Angelegt", "%d / %d" % [worn, Gear.SLOTS.size()], Color(1, 1, 1, 0.8))


func _stat_row(name: String, value: String, color: Color, sub := "", tip := "") -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	box.mouse_filter = Control.MOUSE_FILTER_STOP if tip != "" else Control.MOUSE_FILTER_IGNORE
	box.tooltip_text = tip
	if tip != "":
		box.mouse_default_cursor_shape = Control.CURSOR_HELP
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var n := label(name, 16, Color(1, 1, 1, 0.65))
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(n)
	row.add_child(label(value, 20, color, true))
	box.add_child(row)
	if sub != "":
		box.add_child(label(sub, 13, Color(1, 1, 1, 0.4)))
	_stats_box.add_child(box)


## Ein Runensockel auf einer Platz-Karte. Leer + Rune gewählt: Klick setzt sie ein.
## Mit Rune: Klick nimmt sie heraus (oder tauscht gegen die gewählte).
func _socket(item: Dictionary, idx: int) -> Control:
	var rune: Dictionary = item["runes"][idx]
	var holding := Gear.is_rune(_selected) and Gear.in_bag(_selected)
	var px := 26
	var s := PanelContainer.new()
	s.custom_minimum_size = Vector2(px, px)
	var edge := Color(1, 1, 1, 0.25)
	if not rune.is_empty():
		edge = Gear.STAT_COLORS[Gear.rune_stat(rune)]
	elif holding:
		edge = GOLD
	var sb := box_style(Color(0.04, 0.035, 0.07, 0.95), edge, px / 2, 1, 2)
	if holding:
		sb.shadow_color = Color(GOLD, 0.5)
		sb.shadow_size = 6
	s.add_theme_stylebox_override("panel", sb)
	if not rune.is_empty():
		s.add_child(_rune_icon(rune))
	s.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if rune.is_empty():
		s.tooltip_text = "Leerer Runensockel" + ("\nKlick: %s einsetzen" % _selected["name"] if holding else "\nWähle eine Rune aus der Tasche")
	else:
		s.tooltip_text = item_tooltip(rune) + ("\nKlick: gegen %s tauschen" % _selected["name"] if holding else "\nKlick: herausnehmen")
	s.gui_input.connect(func(event: InputEvent) -> void:
		if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
			return
		s.accept_event()
		if holding:
			Gear.socket_rune(item, idx, _selected)
			_keep_or_clear(_selected)
		elif not rune.is_empty():
			Gear.unsocket_rune(item, idx)
		_refresh.call_deferred())
	return s


static func _rune_icon(rune: Dictionary) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = load(ICON_PATHS["rune"])
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.modulate = rune_tint(rune)
	return icon


## Runenstein in der Farbe seines Werts einfärben
static func rune_tint(rune: Dictionary) -> Color:
	return Color.WHITE.lerp(Gear.STAT_COLORS[Gear.rune_stat(rune)], 0.7) * 1.15


## Tooltip für einen Gegenstand: Name, Seltenheit, jeder Wert mit Prozent, Runen.
static func item_tooltip(item: Dictionary) -> String:
	var lines: Array = [item["name"], "%s  ·  %s" % [Gear.RARITIES[item["rarity"]]["name"], Gear.SLOT_NAMES[item["slot"]]]]
	if Gear.count(item) > 1:
		lines[0] += "  ×%d" % Gear.count(item)
	var st := Gear.item_stats(item)
	for stat: String in Gear.STAT_ORDER:
		if st.has(stat):
			lines.append("%s  (%s)" % [Gear.stat_text(stat, st[stat]), Gear.pct_label(stat, st[stat])])
	if Gear.sockets(item) > 0:
		var used := 0
		for r: Dictionary in item["runes"]:
			if not r.is_empty():
				used += 1
				lines.append("  ◆ %s: %s" % [r["name"], Gear.stats_line(r)])
		lines.append("Runensockel: %d / %d belegt" % [used, Gear.sockets(item)])
	return "\n".join(lines)


## Wertzeile mit Prozent-Tooltip
static func stat_label(stat: String, value: int, size: int) -> Label:
	var l := label(Gear.stat_text(stat, value), size, Gear.STAT_COLORS[stat])
	l.mouse_filter = Control.MOUSE_FILTER_STOP
	l.mouse_default_cursor_shape = Control.CURSOR_HELP
	l.tooltip_text = Gear.pct_tooltip(stat, value)
	return l


## Unten im Werte-Feld: der angeklickte Gegenstand mit Vergleich und Knöpfen.
func _fill_detail() -> void:
	for c in _detail.get_children():
		c.queue_free()
	if _selected.is_empty():
		var l := label("Wähle einen Gegenstand aus, um ihn zu vergleichen.", 15, Color(1, 1, 1, 0.45))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 210
		_detail.add_child(l)
		return
	var item := _selected
	var n := label(item["name"], 20, Gear.rarity_color(item), true)
	n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	n.custom_minimum_size.x = 210
	_detail.add_child(n)
	_detail.add_child(label("%s  ·  %s" % [Gear.RARITIES[item["rarity"]]["name"], Gear.SLOT_NAMES[item["slot"]]], 14, Color(1, 1, 1, 0.55)))
	if Gear.count(item) > 1:
		_detail.add_child(label("Stapel: %d Stück" % Gear.count(item), 14, GOLD))
	var st := Gear.item_stats(item)
	for stat: String in Gear.STAT_ORDER:
		if st.has(stat):
			_detail.add_child(stat_label(stat, st[stat], 17))
	if Gear.sockets(item) > 0:
		var used := 0
		for r: Dictionary in item["runes"]:
			used += 0 if r.is_empty() else 1
		_detail.add_child(label("Runensockel: %d / %d" % [used, Gear.sockets(item)], 14, Color(1, 1, 1, 0.55)))
	var in_bag := Gear.in_bag(item)
	if not in_bag:
		_detail.add_child(label("Angelegt", 14, GOLD))
		return
	if Gear.is_rune(item):
		_rune_actions(item)
		return
	var worn: Dictionary = Gear.equipped[item["slot"]]
	_detail.add_child(diff_view(item, worn))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var take := button("Anlegen", true)
	take.custom_minimum_size.x = 96
	take.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not Gear.room_to_swap(item, worn):
		take.disabled = true
		take.tooltip_text = "Tasche ist voll – kein Platz für den angelegten Gegenstand"
	take.pressed.connect(func() -> void:
		Gear.equip(item)
		_keep_or_clear(item)
		_refresh())
	row.add_child(take)
	var drop := button("Wegwerfen", false)
	drop.custom_minimum_size.x = 96
	drop.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	drop.pressed.connect(func() -> void:
		Gear.discard(item)
		_keep_or_clear(item)
		_refresh())
	row.add_child(drop)
	_detail.add_child(row)
	_discard_all_button(item)


## Rune in der Tasche: "Anlegen" (Runenplatz) oder "In Stab / In Robe einsetzen"
## (freier Sockel, sonst ersten tauschen).
func _rune_actions(rune: Dictionary) -> void:
	var worn: Dictionary = Gear.equipped["rune"]
	var take := button("Anlegen (Runenplatz)" if worn.is_empty() else "Runenplatz: tauschen", true)
	take.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not worn.is_empty():
		take.tooltip_text = "Tauscht gegen %s (%s)" % [worn["name"], Gear.stats_line(worn)]
	if not Gear.room_to_swap(rune, worn):
		take.disabled = true
		take.tooltip_text = "Tasche ist voll – kein Platz für die angelegte Rune"
	take.pressed.connect(func() -> void:
		Gear.equip(rune)
		_keep_or_clear(rune)
		_refresh())
	_detail.add_child(take)
	var hint := label("Oder in einen Sockel am Stab oder an der Robe:", 14, Color(1, 1, 1, 0.5))
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size.x = 210
	_detail.add_child(hint)
	for slot: String in Gear.SOCKET_SLOTS:
		var target: Dictionary = Gear.equipped[slot]
		var b := button("In %s einsetzen" % Gear.SLOT_NAMES[slot], true)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if target.is_empty() or Gear.sockets(target) == 0:
			b.disabled = true
			b.tooltip_text = "Am Platz %s ist nichts angelegt" % Gear.SLOT_NAMES[slot]
		else:
			var idx := Gear.free_socket(target)
			if idx < 0:
				b.text = "%s: Rune tauschen" % Gear.SLOT_NAMES[slot]
				idx = 0
			if not Gear.room_to_swap(rune, target["runes"][idx]):
				b.disabled = true
				b.tooltip_text = "Tasche ist voll – kein Platz für die alte Rune"
			b.pressed.connect(func() -> void:
				Gear.socket_rune(target, idx, rune)
				_keep_or_clear(rune)
				_refresh())
		_detail.add_child(b)
	var drop := button("Wegwerfen", false)
	drop.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	drop.pressed.connect(func() -> void:
		Gear.discard(rune)
		_keep_or_clear(rune)
		_refresh())
	_detail.add_child(drop)
	_discard_all_button(rune)


## Bei Stapeln: "Alle wegwerfen (n)"
func _discard_all_button(item: Dictionary) -> void:
	if Gear.count(item) <= 1:
		return
	var all := button("Alle wegwerfen (%d)" % Gear.count(item), false)
	all.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	all.pressed.connect(func() -> void:
		Gear.discard(item, true)
		_selected = {}
		_refresh())
	_detail.add_child(all)


## Nach Anlegen/Wegwerfen: liegt vom Stapel noch etwas in der Tasche, bleibt er gewählt.
func _keep_or_clear(item: Dictionary) -> void:
	if not Gear.in_bag(item) or not is_same(item, _selected):
		_selected = {}


func _on_item_input(event: InputEvent, item: Dictionary) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if event.double_click and Gear.is_rune(item):
			var target: Dictionary = {}
			for slot: String in Gear.SOCKET_SLOTS:
				var it: Dictionary = Gear.equipped[slot]
				if target.is_empty() and not it.is_empty() and Gear.free_socket(it) >= 0:
					target = it
			if not target.is_empty():
				Gear.socket_rune(target, Gear.free_socket(target), item)
			else:
				Gear.equip(item)   # kein freier Sockel: auf den Runenplatz (tauscht)
			_keep_or_clear(item)
		elif event.double_click:
			Gear.equip(item)
			_keep_or_clear(item)
		else:
			_selected = item
		_refresh.call_deferred()


func _on_slot_input(event: InputEvent, slot: String) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_selected = Gear.equipped[slot]
		_refresh.call_deferred()


# ---------------------------------------------------------------- Bausteine (auch für LootPopup und Pausemenü)

## Gegenstand als Bild in einem Rahmen in Seltenheitsfarbe. Leer: ausgegrautes Platz-Symbol.
static func item_tile(item: Dictionary, slot: String, px: int, selected := false) -> PanelContainer:
	var tile := PanelContainer.new()
	tile.custom_minimum_size = Vector2(px, px)
	tile.mouse_filter = Control.MOUSE_FILTER_PASS
	var color := Color(1, 1, 1, 0.2) if item.is_empty() else Gear.rarity_color(item)
	var sb := box_style(Color(0.08, 0.07, 0.12, 0.92), color if not selected else Color.WHITE, 10, 4, 3 if selected else 2)
	if not item.is_empty():
		sb.shadow_color = Color(color, 0.45)
		sb.shadow_size = 10 if selected else 6
		sb.bg_color = Color(0.08, 0.07, 0.12, 0.92).lerp(color, 0.12)
	tile.add_theme_stylebox_override("panel", sb)
	var key: String = item.get("slot", slot)
	if key == "rune":
		var m := MarginContainer.new()
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for side: String in ["left", "right", "top", "bottom"]:
			m.add_theme_constant_override("margin_" + side, px / 10)
		var ri := _rune_icon(item)
		if item.is_empty():
			ri.modulate = Color(0.6, 0.6, 0.75, 0.22)
		m.add_child(ri)
		tile.add_child(m)
	elif key != "":
		var icon := TextureRect.new()
		icon.texture = load(ICON_PATHS[key])
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if item.is_empty():
			icon.modulate = Color(0.6, 0.6, 0.75, 0.22)
		tile.add_child(icon)
	if Gear.count(item) > 1:
		tile.add_child(count_badge(Gear.count(item), px))
	return tile


## Kleine Zahl unten rechts auf einem Feld (Stapelgröße).
static func count_badge(n: int, px: int) -> Control:
	# Hülle füllt das Feld (PanelContainer), die Zahl sitzt unten rechts in der Ecke
	var wrap := Control.new()
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := label(str(n), maxi(13, int(px * 0.31)), Color(1.0, 0.96, 0.85))
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE)
	l.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	l.grow_vertical = Control.GROW_DIRECTION_BEGIN
	l.position += Vector2(3, 5)   # etwas in den Rand hinein
	wrap.add_child(l)
	return wrap


## ▲ / ▼ je Wert gegenüber dem angelegten Gegenstand.
static func diff_view(item: Dictionary, worn: Dictionary) -> Control:
	var col := VBoxContainer.new()
	if worn.is_empty():
		col.add_child(label("Platz ist frei", 15, Color(0.45, 0.95, 0.5)))
		return col
	var a := Gear.item_stats(item)
	var b := Gear.item_stats(worn)
	for stat: String in Gear.STAT_ORDER:
		var d := int(a.get(stat, 0)) - int(b.get(stat, 0))
		if d == 0:
			continue
		var text := ("▲ " if d > 0 else "▼ ") + Gear.stat_text(stat, absi(d)).trim_prefix("+")
		var l := label(text, 16, Color(0.45, 0.95, 0.5) if d > 0 else Color(1.0, 0.45, 0.4))
		# Prozent-Unterschied bei deiner jetzigen Gesamtausrüstung
		var now := Gear.total(stat)
		var delta := (Gear.pct(stat, now + d) - Gear.pct(stat, now)) * 100.0
		l.mouse_filter = Control.MOUSE_FILTER_STOP
		l.tooltip_text = ("%+.1f %% %s insgesamt" % [delta, Gear.STAT_NAMES[stat]]).replace(".", ",")
		col.add_child(l)
	if col.get_child_count() == 0:
		col.add_child(label("gleich stark", 15, Color(1, 1, 1, 0.6)))
	return col


## Dunkles Feld mit Goldrand, weichem Schatten und Innenabstand.
static func fancy_style(border: Color, glow := false) -> StyleBoxFlat:
	var sb := box_style(INK, border, 12, 16, 2)
	sb.shadow_color = Color(border, 0.5) if glow else Color(0, 0, 0, 0.55)
	sb.shadow_size = 14 if glow else 10
	sb.border_blend = false
	return sb


## Dünne Goldlinie mit Raute in der Mitte.
static func ornament_line(width: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(width, 12)
	c.draw.connect(func() -> void:
		var w := c.size.x
		var y := c.size.y * 0.5
		var mid := w * 0.5
		c.draw_line(Vector2(mid - 70, y), Vector2(mid - 10, y), Color(GOLD, 0.8), 1.5, true)
		c.draw_line(Vector2(mid + 10, y), Vector2(mid + 70, y), Color(GOLD, 0.8), 1.5, true)
		c.draw_line(Vector2(6, y), Vector2(mid - 70, y), Color(GOLD, 0.35), 1.0, true)
		c.draw_line(Vector2(mid + 70, y), Vector2(w - 6, y), Color(GOLD, 0.35), 1.0, true)
		c.draw_colored_polygon(PackedVector2Array([Vector2(mid, y - 5), Vector2(mid + 6, y), Vector2(mid, y + 5), Vector2(mid - 6, y)]), GOLD))
	return c


## Dunkle Tooltips mit Goldrand (für Prozent-Anzeigen beim Drüberfahren)
static func tooltip_theme() -> Theme:
	var t := Theme.new()
	var sb := box_style(Color(0.05, 0.04, 0.08, 0.97), Color(GOLD, 0.8), 8, 10, 1)
	sb.shadow_color = Color(0, 0, 0, 0.6)
	sb.shadow_size = 8
	t.set_stylebox("panel", "TooltipPanel", sb)
	t.set_color("font_color", "TooltipLabel", Color(1.0, 0.96, 0.88))
	t.set_font_size("font_size", "TooltipLabel", 15)
	return t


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
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Knopf im Gold-Stil des Spiels (main = hervorgehoben).
static func button(text: String, main: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(110, 36)
	b.add_theme_font_override("font", UiFonts.title())
	b.add_theme_font_size_override("font_size", 15)
	b.add_theme_color_override("font_color", Color(1.0, 0.94, 0.8) if main else Color(1, 1, 1, 0.8))
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	var edge := GOLD if main else Color(1, 1, 1, 0.3)
	var top := Color(0.2, 0.14, 0.06, 0.96) if main else Color(0.12, 0.1, 0.14, 0.95)
	for state: Array in [["normal", top, edge], ["hover", top.lightened(0.12), edge.lightened(0.35)],
			["pressed", top.lightened(0.2), Color.WHITE], ["disabled", Color(0.1, 0.09, 0.08, 0.6), edge.darkened(0.6)]]:
		var sb := box_style(state[1], state[2], 8, 6)
		if state[0] == "hover":
			sb.shadow_color = Color(edge, 0.35)
			sb.shadow_size = 6
		b.add_theme_stylebox_override(state[0], sb)
	return b
