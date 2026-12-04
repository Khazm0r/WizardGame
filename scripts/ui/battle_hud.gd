class_name BattleHud
extends CanvasLayer
## Anzeige für das Duell: Charakterkarten (Porträt, Leben, Mana bzw. Haltung,
## Abzeichen), die Ansage des Gegners als Karte, die Zauber des Spielers und
## der Trank. Wird komplett im Code aufgebaut.

signal card_chosen(card: SpellCard)
signal potion_chosen

const HAND_SPACING := 150.0
const CARD_W := 440.0
const CARD_H := 156.0
const MARGIN := 20.0
const INTENT_W := 260.0
const INTENT_SCALE := 0.95
const GOLD := Color(0.93, 0.74, 0.32)
const POSTURE_COLOR := Color(1.0, 0.78, 0.2)

var battle: Battle
var _root: Control
var _hand: Control
var _potion_btn: Button
var _msg: Label
var _p := {}        # Charakterkarte Spieler
var _e := {}        # Charakterkarte Gegner
var _intent := {}   # Ansage: Band, Karte, Hinweis
var _legend := {}   # Aktionstyp -> Zeile der Legende
var _views := {}    # SpellCard -> SpellCardView
var _input_enabled := false
var _tl := {}       # Zeitleiste: Kopfzeile, Felder (nur im Zeitleisten-Modus)
var _preview: SpellCard   # Karte unter der Maus (Vorschau auf der Zeitleiste)


func setup(b: Battle) -> void:
	battle = b
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_p = _make_char_card(b.player, false)
	_e = _make_char_card(b.enemy, true)
	_make_intent()
	_make_legend()

	_msg = Label.new()
	_msg.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_msg.offset_top = 30
	_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_msg.add_theme_font_override("font", UiFonts.title())
	_msg.add_theme_font_size_override("font_size", 26)
	_outline(_msg, 8)
	_root.add_child(_msg)
	if b.timeline:
		_make_timeline()
		_msg.offset_top = 112   # unter der Zeitleiste

	_hand = Control.new()
	_hand.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_hand)

	_potion_btn = Button.new()
	_potion_btn.size = Vector2(150, 58)
	_potion_btn.focus_mode = Control.FOCUS_NONE
	_potion_btn.add_theme_font_override("font", UiFonts.BOLD)
	_potion_btn.add_theme_font_size_override("font_size", 18)
	_potion_btn.add_theme_color_override("font_color", Color(0.85, 1.0, 0.85))
	var green := Color(0.4, 0.85, 0.45)
	_potion_btn.add_theme_stylebox_override("normal", _flat(Color(0.06, 0.13, 0.08, 0.92), green, 12, 3))
	_potion_btn.add_theme_stylebox_override("hover", _flat(Color(0.1, 0.24, 0.13, 0.96), green.lightened(0.4), 12, 3))
	_potion_btn.add_theme_stylebox_override("pressed", _flat(Color(0.14, 0.32, 0.17, 1.0), Color.WHITE, 12, 3))
	_potion_btn.add_theme_stylebox_override("disabled", _flat(Color(0.07, 0.1, 0.08, 0.55), green.darkened(0.6), 12, 3))
	_potion_btn.pressed.connect(func() -> void: potion_chosen.emit())
	if b.timeline:
		_potion_btn.mouse_entered.connect(func() -> void: _set_preview(null, true))
		_potion_btn.mouse_exited.connect(_set_preview.bind(null))
	_root.add_child(_potion_btn)
	get_viewport().size_changed.connect(refresh)
	refresh()


func set_input(enabled: bool) -> void:
	_input_enabled = enabled
	refresh()


func show_message(text: String) -> void:
	_msg.text = text
	_msg.modulate.a = 0.0
	create_tween().tween_property(_msg, "modulate:a", 1.0, 0.2)


func refresh() -> void:
	var vp := get_viewport().get_visible_rect().size
	var pl := battle.player
	var en := battle.enemy
	_p["panel"].position = Vector2(MARGIN, MARGIN)
	_e["panel"].position = Vector2(vp.x - MARGIN - CARD_W, MARGIN)

	# Spieler
	(_p["hp"] as StatBar).set_value(pl.hp, "%d / %d" % [pl.hp, pl.max_hp])
	(_p["mana"] as ManaGems).set_value(pl.mana)
	_p["mana_label"].text = "%d / %d" % [pl.mana, Battle.MAX_MANA]
	var badges: Array = []
	match battle.defense_kind():
		SpellCard.Kind.PARRY: badges.append(["Parade aktiv", GOLD])
		SpellCard.Kind.SHIELD: badges.append(["Schild aktiv", Color(0.55, 0.8, 1.0)])
	var eb: Panel = _p["energy"]
	eb.visible = battle.ultimate != null
	var ef: Panel = _p["energy_fill"]
	ef.size.x = (eb.size.x - 2.0) * float(battle.energy) / Battle.ENERGY_MAX
	ef.modulate = Color(1.6, 1.5, 1.7) if battle.ultimate_ready() else Color.WHITE
	eb.tooltip_text = "Energie %d / %d – jede Karte +%d, voll: Ultimate bereit" % [battle.energy, Battle.ENERGY_MAX, Battle.ENERGY_PER_CARD]
	if battle.ultimate_ready():
		badges.append(["Ultimate bereit!", CardEffects.ENERGY])
	if battle.round_mana_gain > 0:
		badges.append(["+%d Mana erhalten" % battle.round_mana_gain, CardEffects.MANA])
	for b: Array in battle.player_status():
		badges.append(b)
	if pl.counter_ready:
		badges.append(["Konter bereit", Color(1.0, 0.85, 0.3)])
	if pl.momentum > 0:
		badges.append(["%s %d" % [pl.stack_name, pl.momentum], Schools.color(pl.school).lightened(0.2)])
	if battle.trap_timer > 0:
		badges.append(["Falle liegt", Color(1.0, 0.55, 0.2)])
	if pl.foresight > 0:
		badges.append(["Vorsehung %d" % pl.foresight, Schools.color(&"schicksal")])
	for a: Dictionary in pl.allies:
		badges.append(["%s %d" % [a["name"], a["turns"]], a["color"]])
	if pl.ally_bonus > 0 and not pl.allies.is_empty():
		badges.append(["+%d" % pl.ally_bonus, Schools.color(&"befehl")])
	if pl.poison > 0:
		badges.append(["Gift %d" % pl.poison, Color(0.6, 0.9, 0.3)])
	_set_badges(_p["badges"], badges)

	# Gegner
	(_e["hp"] as StatBar).set_value(en.hp, "%d / %d" % [en.hp, en.max_hp])
	var posture := _e["posture"] as StatBar
	posture.set_value(en.posture, "Haltung gebrochen!" if en.staggered else "Haltung  %d %%" % roundi(en.posture))
	posture.pulsing = en.staggered or en.posture >= 70.0
	badges = []
	if en.staggered:
		badges.append(["Taumelt", POSTURE_COLOR])
	if en.burn > 0:
		badges.append(["Brennt %d" % en.burn, Color(1.0, 0.5, 0.15)])
	if en.frost > 0:
		badges.append(["Frost %d/%d" % [en.frost, Battle.FROST_MAX], Schools.color(&"eis")])
	if en.curse > 0:
		badges.append(["Fluch %d" % en.curse, Schools.color(&"fluch")])
	if en.weak > 0:
		badges.append(["Geschwächt %d" % en.weak, Color(0.75, 0.7, 0.6)])
	if en.silence > 0:
		badges.append(["Schweigen %d" % en.silence, Schools.color(&"bann")])
	if en.mark > 0:
		badges.append(["Leerenmal %d" % en.mark, Schools.color(&"leere").lightened(0.2)])
	if battle.phase() == 2:
		badges.append(["Phase 2:  +15 % Schaden, Gift", Color(0.95, 0.35, 0.35)])
	_set_badges(_e["badges"], badges)

	_sync_intent(vp)
	_sync_legend()
	_sync_hand(vp)
	if battle.timeline:
		_sync_timeline(vp)


# ---------------------------------------------------------------- Ansage als Karte

func _intent_pos(vp: Vector2) -> Vector2:
	# Position des Kartenknotens, sodass die verkleinerte Karte mittig unter dem Band sitzt
	var left := vp.x - MARGIN - INTENT_W + (INTENT_W - SpellCardView.W * INTENT_SCALE) * 0.5
	var top := MARGIN + CARD_H + 48.0
	return Vector2(left, top) - Vector2(SpellCardView.W * 0.5, SpellCardView.H) * (1.0 - INTENT_SCALE)


func _sync_intent(vp: Vector2) -> void:
	var iv := battle.intent_view()
	var ribbon: Panel = _intent["ribbon"]
	ribbon.visible = not iv.is_empty()
	_intent["hint"].visible = ribbon.visible
	if iv.is_empty():
		return
	var col: Color = iv["color"]
	ribbon.position = Vector2(vp.x - MARGIN - INTENT_W, MARGIN + CARD_H + 10.0)
	(_intent["style"] as StyleBoxFlat).bg_color = col.darkened(0.55)
	(_intent["style"] as StyleBoxFlat).border_color = col.lightened(0.2)
	_intent["title"].text = "Ansage  ·  %s" % iv["title"]
	ribbon.set_meta("accent", col)
	var icon: ActionIcon = _intent["icon"]
	icon.type = iv["type"]
	ribbon.tooltip_text = "%s – %s\nAntwort: %s" % [iv["title"], ActionTypes.info(iv["type"])["tip"], ActionTypes.info(iv["type"])["answer"]]
	var hint: Label = _intent["hint"]
	hint.text = iv["hint"]
	hint.position = Vector2(ribbon.position.x, ribbon.position.y + 38.0 + SpellCardView.H * INTENT_SCALE + 6.0)

	var pos := _intent_pos(vp)
	var key := "%d/%s" % [battle.round_no, battle.intent["id"]]
	if _intent.get("key", "") != key:   # neuer Zug: neue Karte dreht sich herein
		_intent["key"] = key
		if is_instance_valid(_intent.get("view")):
			_intent["view"].queue_free()
		var view := SpellCardView.create(battle.move_card(battle.intent))
		_root.add_child(view)
		view.set_state(true, true)
		view.mouse_default_cursor_shape = Control.CURSOR_ARROW
		view.position = pos
		view.scale = Vector2(0.0, INTENT_SCALE)
		var tw := view.create_tween()
		tw.tween_property(view, "scale", Vector2(INTENT_SCALE, INTENT_SCALE), 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		view.shine(0.25)
		_intent["view"] = view
		ribbon.pivot_offset = ribbon.size * 0.5
		ribbon.scale = Vector2(1.15, 1.15)
		create_tween().tween_property(ribbon, "scale", Vector2.ONE, 0.25)
	elif is_instance_valid(_intent.get("view")):
		_intent["view"].position = pos


# ---------------------------------------------------------------- Zauber des Spielers

func _sync_hand(vp: Vector2) -> void:
	var hand := battle.skills_now()
	for c: SpellCard in _views.keys():
		if c not in hand:
			_views[c].queue_free()
			_views.erase(c)
	var n := hand.size()
	var fresh := 0
	for i in n:
		var c := hand[i]
		var t := i - (n - 1) / 2.0
		var pos := Vector2(vp.x * 0.5 + t * HAND_SPACING - SpellCardView.W * 0.5,
			vp.y - SpellCardView.H - 46.0 + t * t * 2.0)
		var rot := t * 0.024
		var view: SpellCardView = _views.get(c)
		if view == null:
			view = SpellCardView.create(c)
			_hand.add_child(view)
			_views[c] = view
			view.chosen.connect(func(picked: SpellCard) -> void: card_chosen.emit(picked))
			if battle.timeline:
				view.mouse_entered.connect(_set_preview.bind(c))
				view.mouse_exited.connect(_set_preview.bind(null))
				_add_tempo_tag(view, c)
			view.position = Vector2(vp.x - 150.0, vp.y + 40.0)
			view.rotation = 0.6
			view.scale = Vector2(0.5, 0.5)
			view.modulate.a = 0.0
			view.move_home(pos, rot, 0.1 + fresh * 0.08, 0.45, true)
			view.shine(0.45 + fresh * 0.08)
			fresh += 1
		else:
			view.move_home(pos, rot)
		_hand.move_child(view, i)
		view.set_state(battle.available(c), _input_enabled)
	_potion_btn.position = Vector2(vp.x * 0.5 - 3.5 * HAND_SPACING - 120.0, vp.y - 130.0)
	_potion_btn.text = "Trank  +%d  (×%d)" % [Battle.POTION_HEAL, battle.player.potions]
	_potion_btn.disabled = not _input_enabled or battle.player.potions <= 0


## Zeigt die gerade gespielte Karte groß am Bildschirmrand (links: du, rechts: Gegner).
func present_card(card: SpellCard, from_player: bool) -> void:
	var vp := get_viewport().get_visible_rect().size
	var view := SpellCardView.create(card)
	_hand.add_child(view)
	var src: SpellCardView = _views.get(card)
	if src:
		view.position = src.position
		view.rotation = src.rotation
	elif not from_player and is_instance_valid(_intent.get("view")):
		view.position = _intent["view"].position   # die angesagte Karte wird gespielt
		view.scale = Vector2(INTENT_SCALE, INTENT_SCALE)
	else:
		view.position = Vector2(60.0, vp.y) if from_player else Vector2(vp.x - 290.0, 60.0)
		view.scale = Vector2(0.35, 0.35)
		view.modulate.a = 0.0
	view.detach_for_show()
	var zoom := 1.25
	var target := Vector2(vp.x * (0.115 if from_player else 0.72) - SpellCardView.W * 0.5,
		vp.y * (0.5 if from_player else 0.4) + SpellCardView.H * (zoom * 0.5 - 1.0))
	var tw := view.create_tween()
	tw.set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_property(view, "position", target, 0.4)
	tw.tween_property(view, "rotation", 0.0, 0.4)
	tw.tween_property(view, "scale", Vector2(zoom, zoom), 0.4)
	tw.tween_property(view, "modulate:a", 1.0, 0.2)
	view.shine(0.3)
	tw.chain().tween_interval(0.95)
	tw.chain()
	tw.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(view, "modulate", Color(2.2, 2.0, 1.6, 0.0), 0.35)
	tw.tween_property(view, "scale", Vector2(zoom * 1.25, zoom * 1.25), 0.35)
	tw.tween_property(view, "position:y", target.y - 30.0, 0.35)
	tw.chain().tween_callback(view.queue_free)


# ---------------------------------------------------------------- Bausteine

func _outline(label: Label, width: int) -> void:
	label.add_theme_constant_override("outline_size", width)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))


func _flat(bg: Color, border: Color, radius := 10, border_width := 2, margin := 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_width)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(margin)
	sb.anti_aliasing_size = 1.0
	return sb


func _label(parent: Control, rect: Rect2, text: String, size: int, color := Color.WHITE, title := false) -> Label:
	var l := Label.new()
	l.text = text
	l.position = rect.position
	l.size = rect.size
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.clip_text = true
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if title:
		l.add_theme_font_override("font", UiFonts.title())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l


func _panel(parent: Control, rect: Rect2, style: StyleBox) -> Panel:
	var p := Panel.new()
	p.position = rect.position
	p.size = rect.size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", style)
	parent.add_child(p)
	return p


## Charakterkarte: Porträt, Name, Lebensleiste, Mana (Spieler) bzw. Haltung (Gegner), Abzeichen.
func _make_char_card(c: Combatant, right: bool) -> Dictionary:
	var col := Schools.color(c.school)
	var rim := GOLD.lerp(col, 0.25)
	var panel := Control.new()
	panel.size = Vector2(CARD_W, CARD_H)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(panel)

	var outer := _flat(Color(0.1, 0.07, 0.03), Color(0.1, 0.07, 0.03), 16, 0, 0)
	outer.shadow_color = Color(0, 0, 0, 0.5)
	outer.shadow_size = 12
	outer.shadow_offset = Vector2(0, 5)
	_panel(panel, Rect2(0, 0, CARD_W, CARD_H), outer)
	_panel(panel, Rect2(2, 2, CARD_W - 4, CARD_H - 4), _flat(Color(0.07, 0.07, 0.11, 0.96).lerp(col, 0.07), rim, 14, 4, 0))
	_panel(panel, Rect2(6, 6, CARD_W - 12, CARD_H - 12), _flat(Color(0, 0, 0, 0), rim.lightened(0.45), 10, 1, 0))

	# Porträt
	var pr := Rect2(CARD_W - 124.0 if right else 12.0, 12.0, 112.0, CARD_H - 24.0)
	var path := "res://assets/portraits/%s.png" % c.portrait
	if c.portrait and ResourceLoader.exists(path):
		var tex := TextureRect.new()
		tex.texture = load(path)
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tex.position = pr.position
		tex.size = pr.size
		tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(tex)
	else:
		_panel(panel, pr, _flat(col.darkened(0.6), col, 6, 0, 0))
		var initial := _label(panel, pr, c.display_name.left(1), 64, col.lightened(0.5), true)
		initial.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_panel(panel, pr.grow(1), _flat(Color(0, 0, 0, 0), rim, 6, 3, 0))

	# Inhalt neben dem Porträt
	var x := 16.0 if right else 136.0
	var w := CARD_W - 152.0
	var name_l := _label(panel, Rect2(x, 10, w, 28), c.display_name, 21, Color(1.0, 0.96, 0.86), true)
	_outline(name_l, 4)
	var sub := _label(panel, Rect2(x, 12, w, 26), c.subtitle, 15, col.lightened(0.4))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	var hp := StatBar.new()
	hp.position = Vector2(x, 42)
	hp.size = Vector2(w, 30)
	hp.setup(c.max_hp, c.hp, Color(0.86, 0.16, 0.18), 4, 15)
	panel.add_child(hp)
	var card := {"panel": panel, "hp": hp}

	if right:   # Gegner: Haltung
		var posture := StatBar.new()
		posture.position = Vector2(x, 79)
		posture.size = Vector2(w, 24)
		posture.setup(Battle.POSTURE_MAX, 0.0, POSTURE_COLOR, 4, 14)
		panel.add_child(posture)
		card["posture"] = posture
	else:       # Spieler: Mana
		var gems := ManaGems.new()
		gems.position = Vector2(x, 78)
		gems.size = Vector2(w - 70.0, 28)
		gems.setup(Battle.MAX_MANA, c.mana)
		panel.add_child(gems)
		var ml := _label(panel, Rect2(x + w - 80.0, 78, 80, 28), "", 15, Color(0.7, 0.88, 1.0), true)
		ml.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		card["mana"] = gems
		card["mana_label"] = ml
		# Energie für die Ultimate: schmale Leiste unter dem Mana
		var eb := _panel(panel, Rect2(x, 109, w, 7), _flat(Color(0.08, 0.05, 0.12), CardEffects.ENERGY.darkened(0.4), 3, 1, 0))
		var ef := _panel(eb, Rect2(1, 1, 0, 5), _flat(CardEffects.ENERGY, CardEffects.ENERGY, 2, 0, 0))
		eb.mouse_filter = Control.MOUSE_FILTER_STOP
		card["energy"] = eb
		card["energy_fill"] = ef

	var badges := HBoxContainer.new()
	badges.position = Vector2(x, 119 if not right else 113)
	badges.size = Vector2(w, 28)
	badges.add_theme_constant_override("separation", 4)
	badges.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(badges)
	card["badges"] = badges
	return card


## Abzeichen (Schild aktiv, Konter bereit, Brennt …). Neue springen kurz auf.
func _set_badges(box: HBoxContainer, list: Array) -> void:
	var key := str(list)
	if box.get_meta("key", "") == key:
		return
	var compact := list.size() > 3   # viele Abzeichen: kleiner, damit sie in die Karte passen
	var old: Array = box.get_meta("names", [])
	var names: Array = []
	box.set_meta("key", key)
	for child in box.get_children():
		child.queue_free()
	for entry: Array in list:
		var col: Color = entry[1]
		var badge := PanelContainer.new()
		var sb := _flat(col.darkened(0.7), col, 12, 2, 0)
		sb.content_margin_left = 6 if compact else 10
		sb.content_margin_right = 6 if compact else 10
		sb.content_margin_top = 2
		sb.content_margin_bottom = 2
		badge.add_theme_stylebox_override("panel", sb)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var l := Label.new()
		l.text = entry[0]
		l.add_theme_font_override("font", UiFonts.BOLD)
		l.add_theme_font_size_override("font_size", 12 if compact else 14)
		l.add_theme_color_override("font_color", col.lightened(0.55))
		badge.add_child(l)
		box.add_child(badge)
		var base: String = (entry[0] as String).rstrip("0123456789/ ")
		names.append(base)
		if base not in old:
			badge.modulate = Color(2.2, 2.2, 2.2, 0.0)
			create_tween().tween_property(badge, "modulate", Color.WHITE, 0.35)
	box.set_meta("names", names)


func _make_intent() -> void:
	var style := _flat(Color(0.1, 0.1, 0.15), Color.WHITE, 15, 2, 0)
	var ribbon := _panel(_root, Rect2(0, 0, INTENT_W, 30), style)
	ribbon.mouse_filter = Control.MOUSE_FILTER_STOP   # für den Tooltip
	ribbon.set_script(_TipPanel)
	var title := _label(ribbon, Rect2(30, 0, INTENT_W - 36, 30), "", 16, Color(1.0, 0.97, 0.9), true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_outline(title, 4)
	var icon := ActionIcon.create(ActionTypes.Type.ATTACK, 38.0)
	icon.position = Vector2(-8, -4)
	ribbon.add_child(icon)
	var hint := Label.new()
	hint.size = Vector2(INTENT_W, 40)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.add_theme_font_override("font", UiFonts.BOLD)
	hint.add_theme_font_size_override("font_size", 15)
	_outline(hint, 6)
	_root.add_child(hint)
	_intent = {"ribbon": ribbon, "style": style, "title": title, "hint": hint, "icon": icon}


# ---------------------------------------------------------------- Legende der Aktionstypen

## Kleine Legende unter deiner Charakterkarte: die fünf Grundtypen mit Symbol,
## Name und bester Antwort. Der Typ der aktuellen Ansage leuchtet auf.
## Überfahren zeigt die volle Erklärung.
const _LEGEND_ANSWER := {
	ActionTypes.Type.SETUP: "Unterbrechen",
	ActionTypes.Type.BUFF: "Druck machen",
	ActionTypes.Type.DEFENSE: "Haltung brechen",
	ActionTypes.Type.HEAVY: "Schild",
	ActionTypes.Type.QUICK: "Parade",
}
const LEGEND_W := 320.0
const LEGEND_ROW := 30.0


func _make_legend() -> void:
	var box := _panel(_root, Rect2(MARGIN, MARGIN + CARD_H + 10.0, LEGEND_W, 30.0 + LEGEND_ROW * ActionTypes.LEGEND.size()),
		_flat(Color(0.05, 0.04, 0.08, 0.78), GOLD.darkened(0.45), 10, 1, 0))
	var head := _label(box, Rect2(10, 4, LEGEND_W - 20, 22), "Aktionstypen  ·  beste Antwort", 13, GOLD.lightened(0.2))
	head.add_theme_font_override("font", UiFonts.BOLD)
	for i in ActionTypes.LEGEND.size():
		var t: int = ActionTypes.LEGEND[i]
		var info := ActionTypes.info(t)
		var row := _panel(box, Rect2(4, 28 + i * LEGEND_ROW, LEGEND_W - 8, LEGEND_ROW - 2),
			_flat(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 8, 2, 0))
		row.mouse_filter = Control.MOUSE_FILTER_STOP
		row.set_script(_TipPanel)
		row.tooltip_text = "%s – %s\nAntwort: %s" % [info["name"], info["tip"], info["answer"]]
		row.set_meta("accent", info["color"])
		var icon := ActionIcon.create(t, 24.0)
		icon.position = Vector2(4, 2)
		row.add_child(icon)
		var name_l := _label(row, Rect2(34, 0, 136, LEGEND_ROW - 2), info["name"], 14, (info["color"] as Color).lightened(0.35))
		name_l.add_theme_font_override("font", UiFonts.BOLD)
		var ans := _label(row, Rect2(158, 0, LEGEND_W - 172, LEGEND_ROW - 2), "→ " + _LEGEND_ANSWER[t], 13, Color(1, 1, 1, 0.75))
		ans.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_legend[t] = row


func _sync_legend() -> void:
	var iv := battle.intent_view()
	var now: int = iv.get("type", -1)
	for t: int in _legend:
		var row: Panel = _legend[t]
		var sb := row.get_theme_stylebox("panel") as StyleBoxFlat
		var col := ActionTypes.color(t)
		var on := t == now
		sb.bg_color = col.darkened(0.6) if on else Color(0, 0, 0, 0)
		sb.border_color = col if on else Color(0, 0, 0, 0)
		row.modulate = Color.WHITE if on or now == -1 else Color(1, 1, 1, 0.7)


## Panel mit Tooltip im Spielstil (Akzentfarbe aus meta "accent")
const _TipPanel := preload("res://scripts/ui/tip_panel.gd")


# ---------------------------------------------------------------- Zeitleiste (Kampfsystem "Zeitleiste")

const TL_SLOTS := 6
const TL_W := 92.0
const TL_GAP := 8.0
const TL_PLAYER := Color(0.25, 0.85, 0.75)
const TL_ENEMY := Color(1.0, 0.42, 0.52)
const TL_FAST := Color(1.0, 0.86, 0.25)
const TL_SLOW := Color(1.0, 0.45, 0.35)
var _preview_potion := false


## Oben in der Mitte: die nächsten 6 Züge. Überfährst du eine Karte,
## zeigt die Leiste, wie es aussähe, wenn du sie jetzt wirkst.
func _make_timeline() -> void:
	var width := TL_SLOTS * TL_W + (TL_SLOTS - 1) * TL_GAP
	var head := _label(_root, Rect2(0, 0, width + 120.0, 24), "", 16, Color(1.0, 0.97, 0.9))
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_theme_font_override("font", UiFonts.BOLD)
	_outline(head, 5)
	var slots: Array = []
	for i in TL_SLOTS:
		var style := _flat(TL_PLAYER, TL_PLAYER, 9, 2, 0)
		var chip := _panel(_root, Rect2(0, 0, TL_W, 38), style)
		var l := _label(chip, Rect2(4, 0, TL_W - 8, 38), "", 16, Color(0.08, 0.06, 0.1))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_override("font", UiFonts.BOLD)
		slots.append({"chip": chip, "style": style, "label": l})
	_tl = {"head": head, "slots": slots, "width": width}


func _set_preview(card: SpellCard, potion := false) -> void:
	_preview = card
	_preview_potion = potion
	if battle.timeline:
		_sync_timeline(get_viewport().get_visible_rect().size)


func _sync_timeline(vp: Vector2) -> void:
	var width: float = _tl["width"]
	var left := (vp.x - width) * 0.5
	var head: Label = _tl["head"]
	head.position = Vector2(left - 60.0, 14)
	var preview := _input_enabled and (_preview_potion or (_preview != null and battle.available(_preview)))
	var card: SpellCard = _preview if preview and not _preview_potion else null
	var order := battle.turn_order(TL_SLOTS, card, preview)
	var foe := battle.enemy.display_name.get_slice(" ", 0)
	var pushed := false
	for e: Dictionary in order:
		pushed = pushed or e["pushed"]
	if preview:
		var what := "den Trank" if _preview_potion else card.title
		var tname := Battle.tempo_name(card)
		head.text = "Wenn du %s wirkst  (%s)%s" % [what, tname, "  –  %s rutscht nach hinten!" % foe if pushed else ""]
		head.add_theme_color_override("font_color", TL_FAST if tname == "Schnell" else (TL_SLOW if tname == "Langsam" else Color(1.0, 0.97, 0.9)))
	else:
		head.text = "Nächste Züge"
		head.add_theme_color_override("font_color", Color(1.0, 0.97, 0.9))
	var slots: Array = _tl["slots"]
	for i in TL_SLOTS:
		var e: Dictionary = order[i]
		var slot: Dictionary = slots[i]
		var chip: Panel = slot["chip"]
		var col := TL_PLAYER if e["player"] else TL_ENEMY
		var now: bool = i == 0 and (_input_enabled or not e["player"])
		chip.position = Vector2(left + i * (TL_W + TL_GAP), 40)
		var sb: StyleBoxFlat = slot["style"]
		sb.bg_color = col if i > 0 or not preview else col.lightened(0.25)
		sb.border_color = Color.WHITE if e["pushed"] or now else col.darkened(0.3)
		sb.set_border_width_all(4 if e["pushed"] else (3 if now else 2))
		chip.modulate = Color.WHITE if i < 4 else Color(1, 1, 1, 0.75 if i == 4 else 0.55)
		(slot["label"] as Label).text = "Du" if e["player"] else foe


## Kleines Schild unter der Karte: Schnell (früher wieder dran) / Langsam (später).
func _add_tempo_tag(view: SpellCardView, c: SpellCard) -> void:
	var tname := Battle.tempo_name(c)
	if tname == "Normal":
		return
	var col := TL_FAST if tname == "Schnell" else TL_SLOW
	var tag := _panel(view, Rect2(SpellCardView.W * 0.5 - 44.0, SpellCardView.H + 4.0, 88, 24),
		_flat(col.darkened(0.65), col, 10, 2, 0))
	var l := _label(tag, Rect2(0, 0, 88, 24), tname, 14, col.lightened(0.4))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", UiFonts.BOLD)
