class_name BattleHud
extends CanvasLayer
## Anzeige für das Duell: Charakterkarten (Porträt, Leben, Mana bzw. Haltung,
## Abzeichen), die Ansage des Gegners als Karte, die Zauber des Spielers und
## der Trank. Wird komplett im Code aufgebaut.

signal card_chosen(card: SpellCard)
signal potion_chosen

## Größe der ganzen Kampfanzeige (Charakterkarten, Ansage, Legende, Meldung, Trank,
## Zugreihenfolge). Alle Maße unten sind für 1.0 angegeben; die Handkarten haben HAND_SCALE.
const HUD_SCALE := 0.72
const HAND_SPACING := 114.0
const HAND_SCALE := 0.72       ## Handkarten etwas kleiner, damit die Arena frei bleibt
const CARD_W := 440.0
const CARD_H := 156.0
const MARGIN := 20.0
const INTENT_W := 260.0
const INTENT_SCALE := 0.95
const GOLD := Color(0.93, 0.74, 0.32)
const POSTURE_COLOR := Color(1.0, 0.78, 0.2)

var battle: Battle
var _screen: Control   # ganzer Bildschirm, unskaliert (Handkarten, ausgespielte Karten, Trank)
var _root: Control     # Kampfanzeige, um HUD_SCALE verkleinert (Koordinaten in ungeskalierten Maßen)
var _hand: Control
var _potion_bar: VBoxContainer
var _potion_slots: Array = []   ## PotionSlot je Trank-Platz
var _msg: Label
var _p := {}        # Charakterkarte Spieler
var _e := {}        # Charakterkarte Gegner
var _intent := {}   # Ansage: Band, Karte, Hinweis
var _views := {}    # SpellCard -> SpellCardView
var _input_enabled := false
var _tl := {}       # Zugreihenfolge links: Felder, Vorschau-Hinweis
var _preview: SpellCard   # Karte unter der Maus (Vorschau auf der Zeitleiste)


func setup(b: Battle) -> void:
	battle = b
	process_mode = Node.PROCESS_MODE_ALWAYS   # Tab-Legende funktioniert auch bei Pause
	_screen = Control.new()
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_screen)
	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.scale = Vector2.ONE * HUD_SCALE
	_root.size = _ui_size()
	_screen.add_child(_root)

	_p = _make_char_card(b.player, false)
	_e = _make_char_card(b.enemy, true)
	_make_intent()
	_make_legend()

	_msg = Label.new()
	_msg.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_msg.offset_top = 30
	# oben mittig (links frei von der Zugreihenfolge, rechts von der Gegnerkarte), lange Meldungen brechen um
	_msg.offset_left = MARGIN + CARD_W + 12.0
	_msg.offset_right = -(MARGIN + CARD_W + 12.0)
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_msg.add_theme_font_override("font", UiFonts.title())
	_msg.add_theme_font_size_override("font_size", 30)
	_outline(_msg, 8)
	_root.add_child(_msg)
	_make_timeline()

	_hand = Control.new()
	_hand.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.add_child(_hand)

	# Tränke: so viele Plätze, wie du in den Kampf mitnimmst (bis zu Battle.MAX_POTIONS)
	_potion_bar = VBoxContainer.new()
	_potion_bar.add_theme_constant_override("separation", 2)
	_potion_bar.scale = Vector2.ONE * HUD_SCALE
	_screen.add_child(_potion_bar)
	var head := Label.new()
	head.text = "Trank  +%d" % Battle.POTION_HEAL
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_theme_font_override("font", UiFonts.BOLD)
	head.add_theme_font_size_override("font_size", 15)
	head.add_theme_color_override("font_color", Color(0.8, 1.0, 0.82))
	_outline(head, 5)
	_potion_bar.add_child(head)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_potion_bar.add_child(row)
	for i in clampi(b.player.potions, 1, Battle.MAX_POTIONS):
		var slot := PotionSlot.new()
		slot.pressed.connect(_on_potion_pressed.bind(slot))
		slot.mouse_entered.connect(func() -> void:
			if slot.enabled:
				_set_preview(null, true))
		slot.mouse_exited.connect(_set_preview.bind(null))
		row.add_child(slot)
		_potion_slots.append(slot)
	get_viewport().size_changed.connect(refresh)
	refresh()


func set_input(enabled: bool) -> void:
	_input_enabled = enabled
	refresh()


func show_message(text: String) -> void:
	_msg.text = text
	_msg.modulate.a = 0.0
	create_tween().tween_property(_msg, "modulate:a", 1.0, 0.2)


## Bildschirmgröße in den Maßen der Kampfanzeige (vor HUD_SCALE).
func _ui_size() -> Vector2:
	return get_viewport().get_visible_rect().size / HUD_SCALE


# ---------------------------------------------------------------- Spielerkarte unten links

const FLAME_PAD := 26.0   ## so weit lodern die Flammen über den Porträtrahmen hinaus
const _FLAME_SHADER := preload("res://shaders/portrait_flames.gdshader")
var _tab_hint: Label      ## „Tab – Aktionstypen …“ direkt über der Spielerkarte
var _flames_on := false
var _flame_tween: Tween


## Spielerkarte in die linke untere Ecke; ist die Zugreihenfolge so lang, dass sie
## hineinragen würde, rückt die Karte rechts neben die Leiste.
func _place_player_card(vp: Vector2) -> void:
	var y := vp.y - MARGIN - CARD_H
	var tl_bottom := _slot_rect(TL_SLOTS - 1).end.y + 60.0   # inkl. Vorschau-Hinweis
	var x := MARGIN if y - 30.0 > tl_bottom else PANEL_X
	_p["panel"].position = Vector2(x, y)
	if _tab_hint:
		_tab_hint.position = Vector2(x + 156.0, y - 28.0)   # neben den Flammen über dem Porträt


## Flammen um das Porträt ein- bzw. ausblenden (Ultimate bereit).
func _sync_flames(on: bool) -> void:
	var flames: ColorRect = _p.get("flames")
	if flames == null or on == _flames_on:
		return
	_flames_on = on
	var mat := flames.material as ShaderMaterial
	if _flame_tween:
		_flame_tween.kill()
	flames.visible = true
	(_p["embers"] as CPUParticles2D).emitting = on
	_flame_tween = flames.create_tween()
	_flame_tween.tween_method(func(v: float) -> void: mat.set_shader_parameter("intensity", v),
		float(mat.get_shader_parameter("intensity")), 1.0 if on else 0.0, 0.6 if on else 0.45) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT if on else Tween.EASE_IN)
	if not on:
		_flame_tween.tween_callback(flames.hide)
	else:
		# kurzes Aufflammen beim Einschalten
		flames.modulate = Color(1.8, 1.6, 1.3)
		flames.create_tween().tween_property(flames, "modulate", Color.WHITE, 0.8)


func refresh() -> void:
	var screen := get_viewport().get_visible_rect().size
	var vp := _ui_size()
	_root.size = vp
	var pl := battle.player
	var en := battle.enemy
	_place_player_card(vp)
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
	_sync_flames(battle.ultimate_ready())
	if battle.round_mana_gain > 0:
		badges.append(["+%d Mana erhalten" % battle.round_mana_gain, CardEffects.MANA])
	for b: Array in battle.player_status():
		badges.append(b)
	if pl.counter_ready:
		badges.append(["Konter bereit", Color(1.0, 0.85, 0.3)])
	if pl.momentum > 0:
		badges.append(["%s %d" % [pl.stack_name, pl.momentum], Schools.color(pl.school).lightened(0.2), &"stack"])
	if battle.trap_timer > 0:
		badges.append(["Falle liegt", Color(1.0, 0.55, 0.2)])
	if pl.foresight > 0:
		badges.append(["Vorsehung %d" % pl.foresight, Schools.color(&"schicksal")])
	for a: Dictionary in pl.allies:
		badges.append(["%s %d" % [a["name"], a["turns"]], a["color"], &"ally"])
	if pl.ally_bonus > 0 and not pl.allies.is_empty():
		badges.append(["Gehilfen +%d" % pl.ally_bonus, Schools.color(&"befehl"), &"ally_bonus"])
	if pl.poison > 0:
		badges.append(["Gift %d" % pl.poison, Color(0.6, 0.9, 0.3)])
	_set_badges(_p["badges"], badges)

	# Gegner
	(_e["hp"] as StatBar).set_value(en.hp, "%d / %d" % [en.hp, en.max_hp])
	var posture := _e["posture"] as StatBar
	posture.set_value(en.posture, "Haltung gebrochen!" if en.staggered else "Haltung  %d %%" % roundi(en.posture), en.staggered)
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
	_sync_hand(screen)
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
	var title: Label = _intent["title"]
	if title.text != "Ansage  ·  %s" % iv["title"]:
		title.text = "Ansage  ·  %s" % iv["title"]
		# Schrift so weit verkleinern, dass der Text ins Band passt (sonst ragt er links und rechts heraus)
		var font := title.get_theme_font("font")
		var fs := 16
		while fs > 10 and font.get_string_size(title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > title.size.x - 4.0:
			fs -= 1
		title.add_theme_font_size_override("font_size", fs)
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
		# Drehpunkt der Karte ist unten in der Mitte: die Unterkante bleibt bei vp.y - 34
		var pos := Vector2(vp.x * 0.5 + t * HAND_SPACING - SpellCardView.W * 0.5,
			vp.y - SpellCardView.H - 34.0 + t * t * 2.0)
		var rot := t * 0.024
		var view: SpellCardView = _views.get(c)
		if view == null:
			view = SpellCardView.create(c)
			view.home_scale = HAND_SCALE
			_hand.add_child(view)
			_views[c] = view
			view.chosen.connect(func(picked: SpellCard) -> void: card_chosen.emit(picked))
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
	# Tränke rechts neben der Hand: rechte Kante der letzten Karte, auch wenn sie angehoben
	# (1.22-fach vergrößert) ist, plus etwas Luft
	_potion_bar.reset_size()
	var right := vp.x * 0.5 + maxf(n - 1, 0) * 0.5 * HAND_SPACING + SpellCardView.W * HAND_SCALE * 1.22 * 0.5 + 14.0
	_potion_bar.position = Vector2(right, vp.y - 24.0 - _potion_bar.size.y * HUD_SCALE)
	for i in _potion_slots.size():
		var ps := _potion_slots[i] as PotionSlot
		ps.set_state(i < battle.player.potions, _input_enabled)
		ps.set_key(i == battle.player.potions - 1)


## Klick auf einen Trank: er läuft sichtbar leer, dann wird getrunken.
func _on_potion_pressed(slot: PotionSlot) -> void:
	if not _input_enabled or battle.player.potions <= 0:
		return
	# immer den hintersten vollen Trank leeren, damit die vollen links bleiben
	var last: PotionSlot = _potion_slots[battle.player.potions - 1]
	last.drink()
	_set_preview(null)
	potion_chosen.emit()


## Zeigt die gerade gespielte Karte groß am Bildschirmrand (links: du, rechts: Gegner).
func present_card(card: SpellCard, from_player: bool) -> void:
	if not from_player:
		# Gegner: keine zweite große Karte – die Ansage oben leuchtet auf und pulst kurz
		var iv: SpellCardView = _intent.get("view")
		if is_instance_valid(iv):
			# nur aufleuchten, nicht wachsen – sonst schiebt sich die Karte über das Ansage-Band
			iv.shine(0.3)
			iv.modulate = Color(1.6, 1.5, 1.3)
			iv.create_tween().tween_property(iv, "modulate", Color.WHITE, 0.5).set_trans(Tween.TRANS_SINE)
		return
	var vp := get_viewport().get_visible_rect().size
	var view := SpellCardView.create(card)
	_hand.add_child(view)
	var src: SpellCardView = _views.get(card)
	if src:
		view.position = src.position
		view.rotation = src.rotation
	elif not from_player and is_instance_valid(_intent.get("view")):
		# die angesagte Karte wird gespielt (sie liegt in der verkleinerten Anzeige; Drehpunkt unten Mitte)
		var pivot := Vector2(SpellCardView.W * 0.5, SpellCardView.H)
		view.position = (_intent["view"].position + pivot) * HUD_SCALE - pivot
		view.scale = Vector2.ONE * INTENT_SCALE * HUD_SCALE
	else:
		view.position = Vector2(60.0, vp.y) if from_player else Vector2(vp.x - 290.0, 60.0)
		view.scale = Vector2(0.35, 0.35)
		view.modulate.a = 0.0
	view.detach_for_show()
	var zoom := 1.25 * HUD_SCALE
	var target := Vector2(maxf(vp.x * 0.115 - SpellCardView.W * 0.5, PANEL_X * HUD_SCALE) if from_player else vp.x * 0.72 - SpellCardView.W * 0.5,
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
		# Ultimate bereit: Flammen lodern um den Porträtrahmen (siehe _sync_flames)
		var frame := pr.grow(1)
		var fr := frame.grow_individual(FLAME_PAD, FLAME_PAD * 2.5, FLAME_PAD, FLAME_PAD * 0.8)   # oben Platz zum Steigen
		var flames := ColorRect.new()
		flames.position = fr.position
		flames.size = fr.size
		flames.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var fm := ShaderMaterial.new()
		fm.shader = _FLAME_SHADER
		fm.set_shader_parameter("rect_size", fr.size)
		fm.set_shader_parameter("frame_pos", frame.position - fr.position)
		fm.set_shader_parameter("frame_size", frame.size)
		fm.set_shader_parameter("flame_len", FLAME_PAD * 1.6)
		fm.set_shader_parameter("intensity", 0.0)
		flames.material = fm
		flames.visible = false
		panel.add_child(flames)
		card["flames"] = flames
		# Glutfunken, die vom Rahmen aufsteigen und verglühen
		var embers := CPUParticles2D.new()
		embers.position = frame.position - fr.position
		embers.emitting = false
		embers.amount = 18
		embers.lifetime = 1.6
		embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_POINTS
		var pts := PackedVector2Array()   # Startpunkte auf dem Rahmen (oben und an den Seiten)
		for i in 12:
			pts.append(Vector2(frame.size.x * (i + 0.5) / 12.0, -2.0))
		for i in 6:
			var y := frame.size.y * (0.1 + 0.15 * i)
			pts.append(Vector2(-3.0, y))
			pts.append(Vector2(frame.size.x + 3.0, y))
		embers.emission_points = pts
		embers.direction = Vector2(0, -1)
		embers.spread = 18.0
		embers.gravity = Vector2(0, -40)
		embers.initial_velocity_min = 25.0
		embers.initial_velocity_max = 60.0
		embers.angular_velocity_min = -90.0
		embers.angular_velocity_max = 90.0
		embers.scale_amount_min = 1.5
		embers.scale_amount_max = 3.2
		var sc := Curve.new()
		sc.add_point(Vector2(0, 0.4))
		sc.add_point(Vector2(0.2, 1.0))
		sc.add_point(Vector2(1, 0.0))
		embers.scale_amount_curve = sc
		var ramp := Gradient.new()
		ramp.set_color(0, Color(1.0, 0.95, 0.7, 1.0))
		ramp.set_color(1, Color(0.8, 0.1, 0.02, 0.0))
		ramp.add_point(0.35, Color(1.0, 0.82, 0.35, 1.0))
		ramp.add_point(0.7, Color(1.0, 0.4, 0.06, 0.8))
		embers.color_ramp = ramp
		var em := CanvasItemMaterial.new()
		em.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		embers.material = em
		flames.add_child(embers)
		card["embers"] = embers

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
	box.set_meta("list", list)   # für die Effekt-Liste in der Tab-Legende
	var negative: bool = _e.has("badges") and box == _e["badges"]
	for child in box.get_children():
		child.queue_free()
	for entry: Array in list:
		var col: Color = entry[1]
		var full: String = entry[0]
		var kind := StatusIcon.kind_for(full, negative, entry[2] if entry.size() > 2 else &"")
		var badge := PanelContainer.new()
		# nur Symbol + Zahl, ohne Kapsel und ohne Text – was es ist, zeigt der Tooltip (und die Tab-Legende)
		var num := "" if kind == &"phase" else _badge_short(full)
		var sb := StyleBoxEmpty.new()
		sb.content_margin_right = 6.0
		badge.add_theme_stylebox_override("panel", sb)
		badge.mouse_filter = Control.MOUSE_FILTER_PASS   # Tooltip mit Erklärung
		badge.tooltip_text = "%s\n%s" % [full, StatusIcon.describe(full, kind, battle)["desc"]]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 3)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.add_child(row)
		row.add_child(StatusIcon.create(kind, col, 22.0 if compact else 25.0))
		if num != "":
			var l := Label.new()
			l.text = num
			l.add_theme_font_override("font", UiFonts.BOLD)
			l.add_theme_font_size_override("font_size", 13 if compact else 15)
			l.add_theme_color_override("font_color", col.lightened(0.55))
			_outline(l, 4)
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			row.add_child(l)
		box.add_child(badge)
		var base: String = (entry[0] as String).rstrip("0123456789/ ")
		names.append(base)
		if base not in old:
			badge.modulate = Color(2.2, 2.2, 2.2, 0.0)
			create_tween().tween_property(badge, "modulate", Color.WHITE, 0.35)
	box.set_meta("names", names)


## Zahl eines Abzeichens ("Fluch 3" -> "3", "+2 Mana erhalten" -> "+2");
## ohne Zahl leer ("Konter bereit" -> nur das Symbol).
func _badge_short(text: String) -> String:
	var words := text.split(":")[0].split(" ", false)
	for w in words:
		if w.rstrip("!").is_valid_int() or w.contains("/") or w.begins_with("+"):
			return w
	return ""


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

## Legende der Aktionstypen als eigenes Fenster (BattleLegend): per Tab auf- und
## zuklappbar. Solange es offen ist, pausiert der Kampf im Hintergrund. Der Typ der
## aktuellen Ansage leuchtet auf; darunter die aktiven Buffs/Debuffs beider Seiten.
var _legend_layer: ColorRect   ## abgedunkelter Hintergrund mit dem Fenster
var _legend_box: BattleLegend


func _make_legend() -> void:
	_legend_layer = ColorRect.new()
	_legend_layer.color = Color(0, 0, 0, 0.6)
	_legend_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_legend_layer.mouse_filter = Control.MOUSE_FILTER_STOP   # Kampf darunter nicht anklickbar
	_legend_layer.visible = false
	_screen.add_child(_legend_layer)
	_legend_box = BattleLegend.new()
	_legend_layer.add_child(_legend_box)
	_legend_box.build(battle)
	# kleiner Hinweis direkt über deiner Charakterkarte (Position: _place_player_card)
	var hint := _label(_root, Rect2(PANEL_X + 4, MARGIN + CARD_H + 8.0, 320, 22), "Tab – Aktionstypen & beste Antworten", 14, GOLD.lightened(0.1))
	_outline(hint, 3)
	_tab_hint = hint


## Legende öffnen/schließen; pausiert bzw. setzt den Kampf fort.
func toggle_legend(open := not legend_open()) -> void:
	if _legend_layer == null or _screen.modulate.a < 0.5:   # nicht im Kinomodus
		return
	_legend_layer.visible = open
	get_tree().paused = open
	if open:
		_screen.move_child(_legend_layer, -1)   # über Handkarten und allem anderen
		_sync_legend()
		# aktive Effekte aus den Abzeichen beider Charakterkarten
		_legend_box.set_effects(_p["badges"].get_meta("list", []) if _p.has("badges") else [],
			_e["badges"].get_meta("list", []) if _e.has("badges") else [])
		_legend_box.open(get_viewport().get_visible_rect().size)


func legend_open() -> bool:
	return _legend_layer != null and _legend_layer.visible


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_TAB:
		toggle_legend()
		get_viewport().set_input_as_handled()
	elif legend_open() and event.is_action_pressed("ui_cancel"):
		toggle_legend(false)
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F \
			and not legend_open() and _input_enabled and battle.player.potions > 0 and not _potion_slots.is_empty():
		# Taste F: Trank trinken (wie ein Klick auf die Flasche)
		_on_potion_pressed(_potion_slots[0])
		get_viewport().set_input_as_handled()


func _sync_legend() -> void:
	if _legend_box:
		_legend_box.set_current(battle.intent_view().get("type", -1))


## Panel mit Tooltip im Spielstil (Akzentfarbe aus meta "accent")
const _TipPanel := preload("res://scripts/ui/tip_panel.gd")


# ---------------------------------------------------------------- Zugreihenfolge (Zeitleiste)
# Senkrechte Leiste am linken Rand: oben groß, wer gerade dran ist, darunter die
# nächsten Züge als kleine Porträts mit ihrer Wartezeit (wie lange bis zum Zug).
# Gold = du, Rot = Gegner, Verbündete in ihrer eigenen Farbe.

const TL_X := 14.0
const TL_BIG := Vector2(112, 100)     ## wer gerade dran ist
const TL_SMALL := Vector2(100, 58)    ## die nächsten Züge
const TL_GAP := 8.0
const TL_SLOTS := 7                   ## 1 groß + 6 klein
const PANEL_X := TL_X + TL_BIG.x + 14.0   ## Charakterkarte und Legende rücken rechts neben die Leiste
const TL_PLAYER := Color(0.97, 0.78, 0.34)
const TL_ENEMY := Color(0.93, 0.3, 0.3)
const TL_PUSH := Color(0.72, 0.55, 1.0)
const TL_FAST := Color(1.0, 0.86, 0.25)
const TL_SLOW := Color(1.0, 0.45, 0.35)
const TL_INK := Color(0.055, 0.045, 0.085, 0.94)
var _preview_potion := false
var _cur := {}          ## wer gerade dran ist (Eintrag aus turn_order) …
var _cur_time := -1     ## … und seine Zeit zu Beginn des Zuges
var _tex_cache := {}


func _slot_rect(i: int) -> Rect2:
	if i == 0:
		return Rect2(Vector2(TL_X, MARGIN), TL_BIG)
	var y := MARGIN + TL_BIG.y + TL_GAP + 6.0 + (i - 1) * (TL_SMALL.y + TL_GAP)
	return Rect2(Vector2(TL_X + (TL_BIG.x - TL_SMALL.x) * 0.5, y), TL_SMALL)


func _make_timeline() -> void:
	# goldene Leitlinie hinter den Feldern
	var spine := Control.new()
	spine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(spine)
	var top := _slot_rect(0)
	var bottom := _slot_rect(TL_SLOTS - 1)
	spine.position = Vector2(top.get_center().x - 10.0, top.end.y - 6.0)
	spine.size = Vector2(20, bottom.end.y - top.end.y + 22.0)
	spine.draw.connect(func() -> void:
		var x := 10.0
		var h := spine.size.y
		spine.draw_line(Vector2(x, 0), Vector2(x, h - 10.0), Color(GOLD, 0.45), 2.0, true)
		spine.draw_colored_polygon(PackedVector2Array([Vector2(x, h - 12.0), Vector2(x + 6, h - 4.0),
			Vector2(x, h + 4.0), Vector2(x - 6, h - 4.0)]), Color(GOLD, 0.8)))
	var slots: Array = []
	for i in TL_SLOTS:
		slots.append(_make_tl_slot(i))
	# Vorschau-Hinweis unter der Leiste (beim Überfahren einer Karte)
	var tip := PanelContainer.new()
	var sb := GearScreen.box_style(TL_INK, GOLD.darkened(0.3), 8, 8, 1)
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	tip.add_theme_stylebox_override("panel", sb)
	tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tip.position = Vector2(TL_X, bottom.end.y + 26.0)
	tip.visible = false
	var tl := GearScreen.label("", 14, Color(1.0, 0.95, 0.85))
	tl.add_theme_font_override("font", UiFonts.BOLD)
	tip.add_child(tl)
	_root.add_child(tip)
	_tl = {"slots": slots, "tip": tip, "tip_label": tl}


## Ein Feld der Leiste: Rahmen, Bild (Porträt oder Wappen), Name, Wartezeit, Hinweis.
func _make_tl_slot(i: int) -> Dictionary:
	var r := _slot_rect(i)
	var big := i == 0
	var slot := Control.new()
	slot.position = r.position
	slot.size = r.size
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(slot)
	var body := Control.new()
	body.size = r.size
	body.pivot_offset = r.size * 0.5
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(body)
	var frame_sb := _flat(TL_INK, GOLD, 10 if big else 8, 3 if big else 2, 0)
	frame_sb.shadow_color = Color(0, 0, 0, 0.55)
	frame_sb.shadow_size = 8
	frame_sb.shadow_offset = Vector2(0, 3)
	var frame := _panel(body, Rect2(Vector2.ZERO, r.size), frame_sb)
	var inset := 4.0 if big else 3.0
	var clip := Control.new()
	clip.position = Vector2(inset, inset)
	clip.size = r.size - Vector2(inset, inset) * 2.0
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(clip)
	var pic := TextureRect.new()
	pic.size = clip.size
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_SCALE
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.add_child(pic)
	var crest := Control.new()   # gezeichnetes Wappen, wenn es kein Porträt gibt
	crest.size = clip.size
	crest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crest.draw.connect(_draw_crest.bind(crest))
	clip.add_child(crest)
	# dunkler Verlauf unten, damit Name und Zahl lesbar bleiben
	var shade := Control.new()
	shade.size = clip.size
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.draw.connect(func() -> void:
		var h := shade.size.y
		var w := shade.size.x
		shade.draw_polygon(PackedVector2Array([Vector2(0, h * 0.45), Vector2(w, h * 0.45), Vector2(w, h), Vector2(0, h)]),
			PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0.8), Color(0, 0, 0, 0.8)])))
	clip.add_child(shade)
	# Rahmen noch einmal obendrauf (das Bild liegt darunter)
	var rim_sb := _flat(Color(0, 0, 0, 0), GOLD, 10 if big else 8, 3 if big else 2, 0)
	var rim := _panel(body, Rect2(Vector2.ZERO, r.size), rim_sb)
	var name_l := _label(body, Rect2(7, r.size.y - (26 if big else 21), r.size.x - (14 if big else 44), 20 if big else 18),
		"", 17 if big else 13, Color(1.0, 0.96, 0.86), big)
	if not big:
		name_l.add_theme_font_override("font", UiFonts.BOLD)
	_outline(name_l, 4)
	# Wartezeit (Aktionswert) unten rechts
	var av_sb := _flat(Color(0.03, 0.025, 0.05, 0.92), GOLD.darkened(0.2), 7, 1, 0)
	var av := _panel(body, Rect2(r.size.x - 38, r.size.y - 22, 34, 18), av_sb)
	var av_l := _label(av, Rect2(0, -1, 34, 18), "", 13, Color(1.0, 0.95, 0.82), true)
	av_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Hinweis oben (Am Zug / Verzögert / Taumelt / Neu / Hier)
	var tag_sb := _flat(GOLD.darkened(0.6), GOLD, 6, 1, 0)
	var tag := _panel(body, Rect2(4, -7, r.size.x - 8, 16), tag_sb)
	var tag_l := _label(tag, Rect2(0, -1, r.size.x - 8, 16), "", 11, Color.WHITE)
	tag_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag_l.add_theme_font_override("font", UiFonts.BOLD)
	# Pfeil rechts neben dem Feld: hier landest du (Vorschau)
	var arrow := Control.new()
	arrow.position = Vector2(r.size.x + 4.0, r.size.y * 0.5 - 9.0)
	arrow.size = Vector2(16, 18)
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arrow.draw.connect(func() -> void:
		arrow.draw_colored_polygon(PackedVector2Array([Vector2(0, 9), Vector2(14, 0), Vector2(14, 18)]), TL_PLAYER))
	body.add_child(arrow)
	# Züge, die ein Verbündeter noch hat (Punkte)
	var pips := Control.new()
	pips.position = Vector2(6, 5)
	pips.size = Vector2(40, 8)
	pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pips.draw.connect(func() -> void:
		var n: int = pips.get_meta("n", 0)
		var c: Color = pips.get_meta("col", Color.WHITE)
		for k in n:
			pips.draw_circle(Vector2(4 + k * 9, 4), 3.2, Color(0, 0, 0, 0.7))
			pips.draw_circle(Vector2(4 + k * 9, 4), 2.4, c))
	body.add_child(pips)
	return {"slot": slot, "body": body, "frame": frame_sb, "rim": rim_sb, "pic": pic, "crest": crest,
		"name": name_l, "av": av, "av_label": av_l, "tag": tag, "tag_style": tag_sb, "tag_label": tag_l,
		"arrow": arrow, "pips": pips, "big": big, "clip": clip}


## Wappen statt Porträt: Farbfläche mit Ring und Anfangsbuchstabe.
func _draw_crest(c: Control) -> void:
	var col: Color = c.get_meta("col", GOLD)
	var letter: String = c.get_meta("letter", "")
	var s := c.size
	c.draw_rect(Rect2(Vector2.ZERO, s), col.darkened(0.72))
	var center := Vector2(s.x * 0.5, s.y * 0.44)
	var rad := minf(s.x, s.y) * 0.36
	for k in 6:   # weicher Schein
		c.draw_circle(center, rad * (1.6 - k * 0.1), Color(col, 0.05))
	c.draw_circle(center, rad, col.darkened(0.45))
	c.draw_arc(center, rad, 0.0, TAU, 40, col.lightened(0.25), 2.0, true)
	c.draw_arc(center, rad * 0.78, 0.0, TAU, 40, Color(col.lightened(0.4), 0.45), 1.0, true)
	if letter == "^":   # du: Zauberhut mit Stern
		var hat := PackedVector2Array()
		for v: Vector2 in [Vector2(-0.95, 0.55), Vector2(0.95, 0.55), Vector2(0.42, 0.32), Vector2(0.18, -0.35),
				Vector2(0.38, -0.78), Vector2(-0.05, -0.5), Vector2(-0.42, 0.32)]:
			hat.append(center + v * rad * 0.8)
		c.draw_colored_polygon(hat, col.lightened(0.55))
		c.draw_polyline(hat + PackedVector2Array([hat[0]]), Color(0, 0, 0, 0.6), 1.5, true)
		c.draw_line(center + Vector2(-0.5, 0.3) * rad * 0.8, center + Vector2(0.5, 0.3) * rad * 0.8, col.darkened(0.3), 3.0, true)
		c.draw_circle(center + Vector2(0.02, 0.0) * rad, rad * 0.1, col.darkened(0.4))
		return
	var font := UiFonts.title()
	var fs := int(rad * 1.15)
	var w := font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	c.draw_string_outline(font, center + Vector2(-w * 0.5, fs * 0.36), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.8))
	c.draw_string(font, center + Vector2(-w * 0.5, fs * 0.36), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col.lightened(0.6))


## Porträt-Ausschnitt ums Gesicht (Porträts sind 3:4, das Gesicht sitzt im oberen Drittel).
func _portrait(id: StringName, big: bool) -> Texture2D:
	var key := "%s/%s" % [id, big]
	if _tex_cache.has(key):
		return _tex_cache[key]
	var tex: Texture2D = null
	var path := "res://assets/portraits/%s.png" % id
	if id and ResourceLoader.exists(path):
		var full: Texture2D = load(path)
		var at := AtlasTexture.new()
		at.atlas = full
		var w := float(full.get_width())
		var ratio := (TL_BIG.x / TL_BIG.y) if big else (TL_SMALL.x / TL_SMALL.y)
		var h := w / ratio
		at.region = Rect2(0, full.get_height() * (0.08 if big else 0.17), w, h)
		tex = at
	_tex_cache[key] = tex
	return tex


## Aussehen eines Eintrags: [Name, Farbe, Porträt-id, Anfangsbuchstabe]
func _entry_look(e: Dictionary) -> Array:
	match e["kind"]:
		&"player":
			return ["Du", TL_PLAYER, battle.player.portrait, "^"]   # ^ = Zauberhut
		&"enemy":
			var en := battle.enemy
			return [en.display_name.get_slice(" ", 0), TL_ENEMY, en.portrait, en.display_name.left(1)]
	return [e["name"], e["color"], &"", (e["name"] as String).left(1)]


func _set_preview(card: SpellCard, potion := false) -> void:
	var was := _preview != null or _preview_potion
	_preview = card
	_preview_potion = potion
	_sync_timeline(_ui_size())
	if was != (card != null or potion) and not _tl.is_empty():   # kurz aufblenden beim Umschalten
		for i in range(1, TL_SLOTS):
			var body: Control = _tl["slots"][i]["body"]
			body.modulate = Color(1.35, 1.3, 1.2)
			create_tween().tween_property(body, "modulate", Color.WHITE, 0.2)


## Die aktuelle Reihenfolge. Hat der, der gerade dran ist, schon gehandelt, bleibt er
## bis zum nächsten Zug oben stehen.
func _current_order(preview: bool, card: SpellCard) -> Array:
	if preview:
		return battle.turn_order(TL_SLOTS, card, true)
	if _cur.is_empty() or not _cur_acted():
		return battle.turn_order(TL_SLOTS)
	var head := _cur.duplicate()
	head["av"] = 0
	head["pushed"] = false
	return [head] + battle.turn_order(TL_SLOTS - 1, null, false, _cur_time)


func _cur_acted() -> bool:
	match _cur["kind"]:
		&"player": return battle.time_player != _cur_time
		&"enemy": return battle.time_enemy != _cur_time
	for a: Dictionary in battle.player.allies:
		if a["id"] == _cur.get("id") and a["time"] == _cur_time:
			return false
	return true


## Ein neuer Zug beginnt (main.gd): alles rückt sichtbar einen Platz nach oben.
func next_turn() -> void:
	var first := battle.next_actor()
	var fresh := _cur.is_empty()
	_cur = battle.turn_order(1)[0]
	_cur_time = first["time"]
	_sync_timeline(_ui_size())
	if fresh:
		return
	var step := TL_SMALL.y + TL_GAP
	for i in TL_SLOTS:
		var d: Dictionary = _tl["slots"][i]
		var body: Control = d["body"]
		var tw := create_tween().set_parallel()
		if i == 0:   # der Neue oben wächst aus dem ersten kleinen Feld heraus
			body.position.y = TL_BIG.y * 0.5 + TL_GAP
			body.scale = Vector2(0.82, 0.62)
			body.modulate = Color(1.6, 1.5, 1.3)
			tw.tween_property(body, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(body, "modulate", Color.WHITE, 0.5)
		else:
			body.position.y = step
			if i == TL_SLOTS - 1:   # neuer Eintrag blendet unten ein
				body.modulate.a = 0.0
				tw.tween_property(body, "modulate:a", 1.0, 0.35).set_delay(0.15)
		tw.tween_property(body, "position:y", 0.0, 0.38).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## Der Gegner wurde zurückgeworfen: sein Feld rutscht sichtbar nach unten und leuchtet violett.
func show_pushed() -> void:
	_sync_timeline(_ui_size())
	for i in range(1, TL_SLOTS):
		var d: Dictionary = _tl["slots"][i]
		if not (d["slot"] as Control).get_meta("pushed", false):
			continue
		var body: Control = d["body"]
		body.position.y = -(TL_SMALL.y + TL_GAP) * 1.5
		body.modulate = Color(1.8, 1.4, 2.2)
		var tw := create_tween().set_parallel()
		tw.tween_property(body, "position:y", 0.0, 0.55).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		tw.tween_property(body, "modulate", Color.WHITE, 0.8)
		break


func _sync_timeline(_vp: Vector2) -> void:
	if _tl.is_empty():
		return
	var preview := _input_enabled and (_preview_potion or (_preview != null and battle.available(_preview)))
	var card: SpellCard = _preview if preview and not _preview_potion else null
	var order := _current_order(preview, card)
	var slots: Array = _tl["slots"]
	var land_av := -1
	var pushed_any := false
	for i in TL_SLOTS:
		var e: Dictionary = order[i]
		var d: Dictionary = slots[i]
		var look := _entry_look(e)
		var col: Color = look[1]
		var big: bool = d["big"]
		var tex := _portrait(look[2], big)
		var pic: TextureRect = d["pic"]
		var crest: Control = d["crest"]
		pic.texture = tex
		pic.visible = tex != null
		crest.visible = tex == null
		if crest.get_meta("col", Color.BLACK) != col or crest.get_meta("letter", "") != look[3]:
			crest.set_meta("col", col)
			crest.set_meta("letter", look[3])
			crest.queue_redraw()
		var name_l: Label = d["name"]
		if name_l.text != look[0]:
			name_l.text = look[0]
			var font := name_l.get_theme_font("font")
			name_l.add_theme_font_size_override("font_size", UiFonts.fit_size(font, look[0], name_l.size.x, 17 if big else 13, 10))
		var land: bool = e.get("land", false)
		var pushed: bool = e.get("pushed", false)
		var ghost: bool = e.get("new", false)
		pushed_any = pushed_any or pushed
		(d["slot"] as Control).set_meta("pushed", pushed)
		var edge := TL_PUSH if pushed else (TL_PLAYER.lightened(0.3) if land else col)
		var rim: StyleBoxFlat = d["rim"]
		rim.border_color = edge
		rim.set_border_width_all((4 if big else 3) if land or pushed or big else 2)
		var frame: StyleBoxFlat = d["frame"]
		frame.bg_color = TL_INK.lerp(col, 0.12)
		frame.shadow_color = Color(edge, 0.6) if big or land or pushed else Color(0, 0, 0, 0.55)
		frame.shadow_size = 14 if big or land else 8
		# Wartezeit
		var av: Panel = d["av"]
		av.visible = i > 0
		(d["av_label"] as Label).text = str(e["av"])
		(av.get_theme_stylebox("panel") as StyleBoxFlat).border_color = edge.darkened(0.1)
		if land:
			land_av = e["av"]
		# Hinweis oben
		var tag_text := ""
		var tag_col := col
		if i == 0:
			tag_text = "Am Zug" if not preview else "Du wirkst"
		elif land:
			tag_text = "Wieder dran"
			tag_col = TL_PLAYER
		elif pushed:
			tag_text = "Verzögert"
			tag_col = TL_PUSH
		elif e.get("staggered", false):
			tag_text = "Taumelt"
			tag_col = POSTURE_COLOR
		elif ghost:
			tag_text = "+ Neu"
		var tag: Panel = d["tag"]
		tag.visible = tag_text != ""
		(d["tag_label"] as Label).text = tag_text
		var tsb: StyleBoxFlat = d["tag_style"]
		tsb.bg_color = tag_col.darkened(0.65)
		tsb.border_color = tag_col
		(d["tag_label"] as Label).add_theme_color_override("font_color", tag_col.lightened(0.55))
		(d["arrow"] as Control).visible = land
		var pips: Control = d["pips"]
		var n: int = e.get("turns", 0) if e["kind"] == &"ally" else 0
		if pips.get_meta("n", -1) != n or pips.get_meta("col", Color.BLACK) != col:
			pips.set_meta("n", n)
			pips.set_meta("col", col.lightened(0.3))
			pips.queue_redraw()
		pips.position.y = 12.0 if tag.visible else 5.0
		# weiter hinten = etwas blasser; neue Beschwörung (Vorschau) halb durchsichtig
		var fade := 1.0 if i < 4 else (0.85 if i < 6 else 0.7)
		(d["clip"] as Control).modulate = Color(1, 1, 1, 0.55 if ghost else 1.0)
		(d["slot"] as Control).modulate = Color(1, 1, 1, fade)
	# Vorschau-Hinweis
	var tip: PanelContainer = _tl["tip"]
	tip.visible = preview
	if preview:
		var what := "den Trank" if _preview_potion else card.title
		var tname := Battle.tempo_name(card)
		var text := "%s  ·  %s" % [what, tname]
		if land_av >= 0:
			text += "\nwieder dran in %d" % land_av
		if pushed_any:
			text += "\n%s rutscht nach hinten!" % battle.enemy.display_name.get_slice(" ", 0)
		var tl: Label = _tl["tip_label"]
		tl.text = text
		tl.add_theme_color_override("font_color", TL_FAST if tname == "Schnell" else (TL_SLOW if tname in ["Langsam", "Schwer"] else Color(1.0, 0.95, 0.85)))
		tip.reset_size()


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


## Kinomodus (Todesstoß): die ganze Kampfanzeige aus- bzw. wieder einblenden.
## Läuft in echter Zeit, auch während der Zeitlupe.
func cinema(on: bool, time := 0.3) -> void:
	if _screen == null:
		return
	var tw := create_tween().set_ignore_time_scale(true)
	tw.tween_property(_screen, "modulate:a", 0.0 if on else 1.0, time) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
