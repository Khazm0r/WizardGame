class_name SpellCardView
extends Control
## Eine Zauberkarte auf dem Bildschirm: Rahmen, Bild, Texte und Animationen.
## Der Knoten selbst ist die (ruhende) Klickfläche; alles Sichtbare liegt in
## _body und wird beim Überfahren angehoben, ohne dass die Maus "abrutscht".
##
## Kartenbild: assets/cards/<karten-id>.png, falls vorhanden – sonst ein
## bewegtes Platzhalterbild aus dem Shader.

signal chosen(card: SpellCard)

const W := 176.0
const H := 256.0
const GOLD := Color(0.93, 0.74, 0.32)
const KIND_NAMES := {
	SpellCard.Kind.DAMAGE: "Angriff", SpellCard.Kind.HEAL: "Heilung",
	SpellCard.Kind.SHIELD: "Schild", SpellCard.Kind.PARRY: "Parade",
	SpellCard.Kind.INTERRUPT: "Unterbrechen", SpellCard.Kind.FINISHER: "Todesstoß",
	SpellCard.Kind.BUFF: "Verstärkung", SpellCard.Kind.SUMMON: "Beschwörung",
}
## Zeichen im Platzhalterbild: 0 Stern, 1 Kreuz, 2 Schild, 3 Klinge
const ART_EMBLEM := {
	SpellCard.Kind.DAMAGE: 0, SpellCard.Kind.HEAL: 1, SpellCard.Kind.SHIELD: 2,
	SpellCard.Kind.PARRY: 3, SpellCard.Kind.INTERRUPT: 0, SpellCard.Kind.FINISHER: 3,
	SpellCard.Kind.BUFF: 0, SpellCard.Kind.SUMMON: 2,
}
const ART_SHADER := preload("res://shaders/card_art.gdshader")
const SHINE_SHADER := preload("res://shaders/card_shine.gdshader")
const FINISHER_SHADER := preload("res://shaders/card_finisher_frame.gdshader")
const CRIMSON := Color(0.62, 0.06, 0.05)
const FIN_GOLD := Color(1.0, 0.82, 0.4)
const FIN_GLOW := 22.0   ## so weit reicht die Glut über den Kartenrand hinaus

var card: SpellCard
var affordable := true
var interactive := false
var always_clickable := false   ## für die Zauberwahl vor dem Kampf
var home_scale := 1.0           ## Größe in der Hand (der Kampf zeigt die Hand etwas kleiner)

var _body: Control
var _shine: ShaderMaterial
var _hover := false
var _body_tw: Tween
var _move_tw: Tween
var _shine_tw: Tween
var _fin_mats: Array[ShaderMaterial] = []   ## Todesstoß: Glut hinter und Glanz auf dem Rahmen
var _fin_announced := false


static func create(c: SpellCard) -> SpellCardView:
	var v := SpellCardView.new()
	v._build(c)
	return v


# ---------------------------------------------------------------- Zustand

func set_state(can_afford: bool, can_click: bool) -> void:
	affordable = can_afford
	interactive = can_click
	mouse_default_cursor_shape = CURSOR_POINTING_HAND if (always_clickable or (affordable and interactive)) else CURSOR_ARROW
	_apply_pose()
	if not _fin_mats.is_empty():
		var ready := affordable and interactive
		for m in _fin_mats:
			m.set_shader_parameter("intensity", 1.0 if ready else 0.4)
		if ready and not _fin_announced:
			_fin_announced = true
			_announce()


## Todesstoß wird spielbar: Karte springt kurz auf und leuchtet golden auf.
func _announce() -> void:
	var tw := create_tween()
	tw.tween_interval(0.5)   # erst in der Hand ankommen lassen
	tw.tween_callback(shine)
	tw.tween_property(_body, "scale", Vector2(1.16, 1.16), 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_body, "modulate", Color(1.7, 1.45, 1.1), 0.16)
	tw.tween_property(_body, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(_body, "modulate", Color.WHITE, 0.45)
	tw.tween_callback(_apply_pose)


## Karte gleitet an ihren Platz in der Hand.
func move_home(pos: Vector2, rot: float, delay := 0.0, duration := 0.3, bounce := false) -> void:
	if _move_tw:
		_move_tw.kill()
	_move_tw = create_tween().set_parallel()
	_move_tw.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK if bounce else Tween.TRANS_CUBIC)
	_move_tw.tween_property(self, "position", pos, duration).set_delay(delay)
	_move_tw.tween_property(self, "rotation", rot, duration).set_delay(delay)
	_move_tw.tween_property(self, "scale", Vector2.ONE * home_scale, duration).set_delay(delay)
	_move_tw.tween_property(self, "modulate:a", 1.0, duration * 0.6).set_delay(delay)


## Karte wird ausgespielt: löst sich aus der Hand, reagiert nicht mehr auf die Maus.
func detach_for_show() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	interactive = false
	_hover = false
	for tw: Tween in [_move_tw, _body_tw]:
		if tw:
			tw.kill()
	_body.position = Vector2.ZERO
	_body.scale = Vector2.ONE
	_body.rotation = 0.0
	_body.modulate = Color.WHITE
	z_index = 30


func shine(delay := 0.0) -> void:
	if _shine_tw:
		_shine_tw.kill()
	_shine.set_shader_parameter("progress", -0.4)
	_shine_tw = create_tween()
	_shine_tw.tween_method(func(v: float) -> void: _shine.set_shader_parameter("progress", v),
		-0.4, 1.4, 0.55).set_delay(delay)


# ---------------------------------------------------------------- Maus

func _on_hover(inside: bool) -> void:
	_hover = inside
	if inside:
		shine()
	_apply_pose()


func _apply_pose() -> void:
	if _body_tw:
		_body_tw.kill()
	var y := 0.0 if interactive else 12.0   # Hand "ruht", solange man nicht dran ist
	if not _fin_mats.is_empty() and affordable and interactive:
		y = -16.0   # Todesstoß bereit: ragt etwas aus der Hand heraus
	var s := 1.0
	var tint := Color.WHITE
	if not affordable:
		tint = Color(0.48, 0.48, 0.55)
	elif not interactive:
		tint = Color(0.85, 0.85, 0.88)
	if _hover:
		y = -34.0
		s = 1.22
		tint = tint.lerp(Color.WHITE, 0.5)
	z_index = 20 if _hover else 0
	_body_tw = create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_body_tw.tween_property(_body, "position", Vector2(0, y), 0.16)
	_body_tw.tween_property(_body, "scale", Vector2(s, s), 0.16)
	_body_tw.tween_property(_body, "rotation", -rotation if _hover else 0.0, 0.16)
	_body_tw.tween_property(_body, "modulate", tint, 0.2)


## Chips nebeneinander, mittig. Passt es nicht, wird die Schrift kleiner,
## zur Not fallen die letzten (unwichtigsten) Chips weg – der Tooltip nennt alle.
func _chip_row(chips: Array[Dictionary], area: Rect2) -> void:
	var fs := 15
	var views: Array[EffectChip] = []
	var total := 0.0
	for attempt in 2:
		views.clear()
		total = 0.0
		for e in chips:
			var chip := EffectChip.create(e, UiFonts.BOLD, fs)
			if total + chip.size.x > area.size.x:
				chip.free()
				break
			views.append(chip)
			total += chip.size.x + 3.0
		if views.size() == chips.size() or attempt == 1:
			break
		for v in views:
			v.free()
		fs = 12
	var x := area.position.x + (area.size.x - (total - 3.0)) * 0.5
	for v in views:
		v.position = Vector2(x, area.position.y)
		_body.add_child(v)
		x += v.size.x + 3.0


func _make_custom_tooltip(for_text: String) -> Object:
	return ActionTypes.make_tooltip(for_text, ActionTypes.color(ActionTypes.of_card(card)))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if always_clickable or (affordable and interactive):
			chosen.emit(card)
		else:   # kurzes Kopfschütteln: geht gerade nicht
			var tw := create_tween()
			for dx: float in [-7.0, 7.0, -4.0, 0.0]:
				tw.tween_property(_body, "position:x", dx, 0.05)


# ---------------------------------------------------------------- Aufbau

func _box(bg: Color, border: Color, width: int, radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(width)
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing_size = 1.0
	return sb


func _panel(parent: Control, rect: Rect2, style: StyleBox) -> Panel:
	var p := Panel.new()
	p.position = rect.position
	p.size = rect.size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", style)
	parent.add_child(p)
	return p


func _text(parent: Control, rect: Rect2, text: String, font_size: int, color: Color, outline := 0, title_font := false) -> Label:
	var l := Label.new()
	if title_font:   # Cinzel, so groß wie es in die Zeile passt
		l.add_theme_font_override("font", UiFonts.title())
		font_size = UiFonts.fit_size(UiFonts.title(), text, rect.size.x - 2.0, font_size)
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		l.clip_text = true
	if not title_font:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.text = text
	l.position = rect.position
	l.size = rect.size
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_constant_override("line_spacing", -2)
	if outline > 0:
		l.add_theme_constant_override("outline_size", outline)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	parent.add_child(l)
	return l


func _build(c: SpellCard) -> void:
	card = c
	var col := Schools.color(c.school)
	var ult := CardEffects.is_ultimate(c)
	var fin := c.kind == SpellCard.Kind.FINISHER
	var rim := CardEffects.ENERGY.lightened(0.2) if ult else GOLD.lerp(col, 0.22)
	var dark := Color(0.06, 0.05, 0.09).lerp(col, 0.1)
	if fin:   # Todesstoß: Gold auf Blutrot
		rim = FIN_GOLD
		dark = Color(0.1, 0.02, 0.025)

	size = Vector2(W, H)
	pivot_offset = Vector2(W * 0.5, H)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_entered.connect(_on_hover.bind(true))
	mouse_exited.connect(_on_hover.bind(false))

	_body = Control.new()
	_body.size = size
	_body.pivot_offset = pivot_offset
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_body)

	# Rahmen: dunkler Außenrand mit Schatten, Goldrand, feine Innenlinie
	if fin:
		_finisher_glow()
	var outer := _box(Color(0.1, 0.07, 0.03), Color(0.1, 0.07, 0.03), 0, 15)
	outer.shadow_color = Color(0, 0, 0, 0.5)
	outer.shadow_size = 12
	outer.shadow_offset = Vector2(0, 5)
	if fin:
		outer.bg_color = Color(0.16, 0.02, 0.01)
		outer.shadow_color = Color(0.5, 0.04, 0.0, 0.55)
	_panel(_body, Rect2(0, 0, W, H), outer)
	var gold := _box(dark, rim, 5, 13)
	gold.border_blend = false
	_panel(_body, Rect2(2, 2, W - 4, H - 4), gold)
	if fin:   # doppelter Rahmen: Gold, Blutrot, feines Gold
		_panel(_body, Rect2(7, 7, W - 14, H - 14), _box(Color(0, 0, 0, 0), CRIMSON, 3, 9))
		_panel(_body, Rect2(10, 10, W - 20, H - 20), _box(dark.lerp(CRIMSON, 0.12), FIN_GOLD.darkened(0.15), 1, 6))
	else:
		_panel(_body, Rect2(5, 5, W - 10, H - 10), _box(Color(0, 0, 0, 0), rim.lightened(0.45), 1, 10))
		_panel(_body, Rect2(9, 9, W - 18, H - 18), _box(dark.lerp(col, 0.12), rim.darkened(0.45), 1, 7))

	# Titelband in der Farbe des Aktionstyps: der Typ ist das Erste, was man sieht
	var type := ActionTypes.of_card(c)
	var tcol := ActionTypes.color(type)
	if fin:   # Titel auf Blutrot mit Goldkante
		_panel(_body, Rect2(13, 13, W - 26, 30), _box(Color(0.32, 0.03, 0.02), FIN_GOLD, 2, 6))
	else:
		_panel(_body, Rect2(13, 13, W - 26, 30), _box(tcol.darkened(0.6), tcol.darkened(0.1), 2, 6))
	var enemy_card := c.action_type >= 0
	_text(_body, Rect2(31 if c.cost >= 0 else 16, 13, W - (47 if c.cost >= 0 else 32) - (16 if enemy_card else 0), 30), c.title, 15, Color(1.0, 0.96, 0.86), 4, true)

	# Bild
	var art_rect := Rect2(13, 47, W - 26, 104)
	var art_path := "res://assets/cards/%s.png" % c.id
	if ResourceLoader.exists(art_path):
		var tex := TextureRect.new()
		tex.texture = load(art_path)
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tex.position = art_rect.position
		tex.size = art_rect.size
		tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_body.add_child(tex)
	else:
		var art := ColorRect.new()
		art.position = art_rect.position
		art.size = art_rect.size
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mat := ShaderMaterial.new()
		mat.shader = ART_SHADER
		mat.set_shader_parameter("color_a", col.lerp(Color.WHITE, 0.1))
		mat.set_shader_parameter("color_b", col.darkened(0.85))
		mat.set_shader_parameter("kind", ART_EMBLEM[c.kind])
		mat.set_shader_parameter("seed", float(hash(c.id) % 1000) / 1000.0)
		mat.set_shader_parameter("aspect", art_rect.size.x / art_rect.size.y)
		art.material = mat
		_body.add_child(art)
	_panel(_body, art_rect.grow(1), _box(Color(0, 0, 0, 0), rim.darkened(0.2), 2, 4))

	# Aktionstyp: kräftiges Band unten im Bild (Symbol + Typ; Abwehr: wogegen)
	var band := Rect2(art_rect.position.x - 1, art_rect.end.y - 24, art_rect.size.x + 2, 25)
	_panel(_body, band, _box(tcol.darkened(0.5), tcol, 2, 4))
	var label: String = ActionTypes.info(type)["short"].to_upper()
	if ult:
		label = "ULT · " + label
	var vs := ActionTypes.counters(c)
	if vs >= 0:
		label += "  vs"
	var tl := _text(_body, Rect2(band.position.x + 26, band.position.y, band.size.x - 28, band.size.y), label, 14, tcol.lightened(0.6), 3)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	tl.autowrap_mode = TextServer.AUTOWRAP_OFF
	tl.add_theme_font_override("font", UiFonts.BOLD)
	var small := ActionIcon.create(type, 22.0)
	small.position = band.position + Vector2(2, 1.5)
	_body.add_child(small)
	if vs >= 0:   # Abwehr: Symbol des Angriffs, gegen den sie am besten hilft
		var tw := UiFonts.BOLD.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		var vs_icon := ActionIcon.create(vs, 22.0)
		vs_icon.position = Vector2(band.position.x + 30 + tw, band.position.y + 1.5)
		_body.add_child(vs_icon)

	# Nebenwirkungen als Symbol-Chips (Mana, Stapel, Haltung, Brand …).
	# Ohne Chips steht hier Art · Schule.
	var chips := CardEffects.side_effects(c)
	if chips.is_empty():
		_text(_body, Rect2(13, 154, W - 26, 16),
			"%s  ·  %s" % [c.kind_label if c.kind_label != "" else (ActionTypes.title(type) if enemy_card else KIND_NAMES[c.kind]), Schools.title(c.school)], 12, tcol.lerp(col, 0.3).lightened(0.4))
	else:
		_chip_row(chips, Rect2(10, 152, W - 20, EffectChip.H))

	# Hauptwirkung: die EINE Sache der Karte groß als Symbol + Zahl. Der Erklärtext steht
	# nur noch im Tooltip; bei Symbolen ohne Zahl (Parade, Brand …) ein Wort darunter.
	_panel(_body, Rect2(13, 177, W - 26, 68), _box(Color(0, 0, 0, 0.32), rim.darkened(0.5), 1, 5))
	var main := CardEffects.headline(c)
	if main.is_empty():
		_text(_body, Rect2(15, 178, W - 30, 26), c.effect_text(), 16, Color(1.0, 0.93, 0.66), 3, true)
		_text(_body, Rect2(16, 204, W - 32, 40), c.description(), 12, Color(1, 1, 1, 0.85))
	else:
		var caption: bool = main["icon"] not in [&"dmg", &"heal", &"shield"]
		var big := EffectChip.create(main, UiFonts.title(), 30, 42.0)
		big.plain = true
		big.position = Vector2((W - big.size.x) * 0.5, 180.0 if caption else 190.0)
		_body.add_child(big)
		if caption:
			var word := c.effect_text()
			if word.begins_with("Nächster Angriff"):
				word = "Nächster Angriff"
			_text(_body, Rect2(16, 222, W - 32, 20), word, 13, Color(1.0, 0.93, 0.66), 3, true)

	# Mana-Kosten (Edelstein oben links)
	if ult:   # Ultimate: Energie-Stern statt Mana-Edelstein
		_panel(_body, Rect2(-9, -9, 42, 42), _box(Color(0.1, 0.07, 0.03), Color(0.1, 0.07, 0.03), 0, 21))
		var star := EffectChip.create({"icon": &"energy", "text": "", "color": CardEffects.ENERGY}, UiFonts.BOLD, 13, 36.0)
		star.position = Vector2(-6, -6)
		_body.add_child(star)
	elif c.cost >= 0:
		_panel(_body, Rect2(-9, -9, 42, 42), _box(Color(0.1, 0.07, 0.03), Color(0.1, 0.07, 0.03), 0, 21))
		_panel(_body, Rect2(-6, -6, 36, 36), _box(Color(0.35, 0.7, 1.0), Color(0.8, 0.93, 1.0), 3, 18))
		_text(_body, Rect2(-6, -6, 36, 36), str(c.cost), 20, Color(0.02, 0.1, 0.25), 0, true)
	if enemy_card:   # Gegnerzug: Typ-Medaillon oben rechts (statt Mana-Edelstein)
		var medal := ActionIcon.create(type, 38.0)
		medal.position = Vector2(W - 31, -7)
		_body.add_child(medal)
	tooltip_text = ActionTypes.card_tip(c)
	if fin:
		_finisher_ornaments()

	# Lichtstreifen
	var shine_rect := ColorRect.new()
	shine_rect.position = Vector2(7, 7)
	shine_rect.size = Vector2(W - 14, H - 14)
	shine_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shine = ShaderMaterial.new()
	_shine.shader = SHINE_SHADER
	shine_rect.material = _shine
	_body.add_child(shine_rect)


# ---------------------------------------------------------------- Todesstoß-Rahmen

## Lodernde Glut rund um die Karte (liegt hinter allem anderen).
func _finisher_glow() -> void:
	var r := ColorRect.new()
	r.position = Vector2(-FIN_GLOW, -FIN_GLOW)
	r.size = Vector2(W, H) + Vector2.ONE * FIN_GLOW * 2.0
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = FINISHER_SHADER
	m.set_shader_parameter("rect_size", r.size)
	m.set_shader_parameter("card_size", Vector2(W, H))
	m.set_shader_parameter("mode", 0)
	r.material = m
	_body.add_child(r)
	_fin_mats.append(m)


## Eckzier aus Gold und Rubin, Lauflicht auf dem Goldrand, Edelstein über dem Titel.
func _finisher_ornaments() -> void:
	# oben links sitzt der Mana-Edelstein
	for corner: Vector2 in [Vector2(W - 6, 6), Vector2(6, H - 6), Vector2(W - 6, H - 6)]:
		_diamond(corner, 15.0, FIN_GOLD, Color(0.25, 0.03, 0.02))
		_diamond(corner, 7.0, Color(0.95, 0.15, 0.08), Color(1.0, 0.6, 0.4))
	_diamond(Vector2(W * 0.5, 13), 13.0, FIN_GOLD, Color(0.25, 0.03, 0.02))
	_diamond(Vector2(W * 0.5, 13), 6.0, Color(0.95, 0.15, 0.08), Color(1.0, 0.6, 0.4))
	var r := ColorRect.new()
	r.size = Vector2(W, H)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = FINISHER_SHADER
	m.set_shader_parameter("rect_size", r.size)
	m.set_shader_parameter("card_size", Vector2(W, H))
	m.set_shader_parameter("mode", 1)
	r.material = m
	_body.add_child(r)
	_fin_mats.append(m)


## Auf die Spitze gestellte Raute (Mitte bei center).
func _diamond(center: Vector2, s: float, fill: Color, border: Color) -> void:
	var p := _panel(_body, Rect2(center - Vector2(s, s) * 0.5, Vector2(s, s)), _box(fill, border, 1 if s < 10.0 else 2, 2))
	p.pivot_offset = Vector2(s, s) * 0.5
	p.rotation = PI * 0.25
