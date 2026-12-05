class_name BattleLegend
extends Control
## Tab-Fenster im Kampf: Aktionstypen mit bester Antwort und die gerade aktiven
## Buffs/Debuffs beider Seiten. Entworfen in den Pixeln des Rahmenbilds
## (legend_frame.png, 1018 breit). Damit die Schrift scharf bleibt, wird nicht das
## Fenster skaliert, sondern beim Öffnen alles mit dem Faktor k neu aufgebaut
## (Positionen auf ganze Pixel, Schriftgrößen direkt); nur das Rahmenbild wird skaliert.
## Die Höhe wächst mit der Effekt-Liste (der Rahmen dehnt sich nur senkrecht).

const FRAME := preload("res://assets/ui/legend_frame.png")
const W := 1018.0
const MIN_H := 600.0
const GOLD := Color(0.93, 0.74, 0.32)
const ROW_Y := 160.0
const ROW_H := 72.0
const PAD_X := 52.0
const ANSWER := {
	ActionTypes.Type.SETUP: "Unterbrechen",
	ActionTypes.Type.BUFF: "Druck machen",
	ActionTypes.Type.DEFENSE: "Haltung brechen",
	ActionTypes.Type.HEAVY: "Schild",
	ActionTypes.Type.QUICK: "Parade",
}

var battle: Battle
var k := 1.0               ## Größenfaktor (Bildpixel -> Bildschirm)
var _rows := {}          ## Aktionstyp -> [Panel, StyleBoxFlat]
var _now := -1
var _pl_list: Array = []
var _en_list: Array = []
var _tween: Tween


func build(b: Battle) -> void:
	battle = b
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layout()


## Aktive Effekte merken (Listen wie bei den Abzeichen: [Text, Farbe, Symbol?]);
## aufgebaut wird beim Öffnen.
func set_effects(pl_list: Array, en_list: Array) -> void:
	_pl_list = pl_list
	_en_list = en_list


## Fenster mittig in vp zeigen; blendet kurz auf (läuft auch bei Pause).
func open(vp: Vector2) -> void:
	k = 1.0
	var h := _layout()   # erst in Bildgröße messen …
	k = minf(1.0, minf(vp.x * 0.72 / W, vp.y * 0.95 / h))
	if k < 1.0:
		h = _layout()   # … dann in passender Größe neu aufbauen
		if h > vp.y * 0.97:   # Umbrüche können leicht anders fallen
			k *= vp.y * 0.95 / h
			h = _layout()
	position = ((vp - size) * 0.5).round()
	pivot_offset = (size * 0.5).round()
	if _tween:
		_tween.kill()
	modulate.a = 0.0
	scale = Vector2.ONE * 0.96
	_tween = create_tween().set_parallel().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween.tween_property(self, "modulate:a", 1.0, 0.16)
	_tween.tween_property(self, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.chain().tween_callback(func() -> void: scale = Vector2.ONE)   # exakt 1: scharfe Schrift


## Angesagter Aktionstyp des Gegners leuchtet sanft, die anderen treten zurück.
func set_current(now: int) -> void:
	_now = now
	for t: int in _rows:
		var row: Panel = _rows[t][0]
		if not is_instance_valid(row):
			continue
		var sb: StyleBoxFlat = _rows[t][1]
		var col := ActionTypes.color(t)
		var on := t == now
		sb.bg_color = Color(col.darkened(0.72), 0.6) if on else Color(1, 1, 1, 0.025)
		sb.border_color = Color(col, 0.85) if on else Color(GOLD, 0.12)
		sb.shadow_color = Color(col, 0.35) if on else Color(0, 0, 0, 0)
		sb.shadow_size = int(16 * k) if on else 0
		row.modulate = Color.WHITE if on or now == -1 else Color(1, 1, 1, 0.72)


# ---------------------------------------------------------------- Aufbau

## Alles mit dem aktuellen k neu aufbauen; gibt die Höhe zurück.
func _layout() -> float:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_rows.clear()
	var frame := NinePatchRect.new()
	frame.texture = FRAME
	frame.patch_margin_left = 160
	frame.patch_margin_right = 160
	frame.patch_margin_top = 160
	frame.patch_margin_bottom = 160
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.scale = Vector2.ONE * k   # nur das Bild wird skaliert, nie Text
	add_child(frame)
	var title := _label(self, Rect2(330, 32, 358, 70), "Aktionstypen", 34, GOLD.lightened(0.15), UiFonts.CINZEL)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_constant_override("outline_size", maxi(roundi(6 * k), 2))
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_divider(118.0, "Aktionstypen & beste Antwort")
	for i in ActionTypes.LEGEND.size():
		_make_row(ActionTypes.LEGEND[i], ROW_Y + i * ROW_H)
	var y := _effects(ROW_Y + ActionTypes.LEGEND.size() * ROW_H + 8.0)
	var h := maxf(MIN_H, y + 74.0)
	var foot := _label(self, Rect2(0, h - 66.0, W, 24), "Tab – zurück zum Kampf  ·  Kampf pausiert", 16, Color(GOLD, 0.6), UiFonts.BOLD)
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	frame.size = Vector2(W, h)
	size = Vector2(_p(W), _p(h))
	set_current(_now)
	return h * k


func _make_row(t: int, y: float) -> void:
	var info := ActionTypes.info(t)
	var col: Color = info["color"]
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(roundi(14 * k))
	sb.set_border_width_all(2)
	sb.anti_aliasing_size = 1.0
	var row := Panel.new()
	_place(row, Rect2(PAD_X, y, W - PAD_X * 2.0, ROW_H - 6.0))
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_stylebox_override("panel", sb)
	add_child(row)
	var rw := W - PAD_X * 2.0
	# Symbol in rundem Goldrand
	var ring := Panel.new()
	var rs := StyleBoxFlat.new()
	rs.bg_color = Color(0.04, 0.03, 0.06)
	rs.border_color = GOLD.darkened(0.15)
	rs.set_border_width_all(2)
	rs.set_corner_radius_all(roundi(28 * k))
	rs.anti_aliasing_size = 1.0
	ring.add_theme_stylebox_override("panel", rs)
	_place(ring, Rect2(8, 5, 56, 56))
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(ring)
	var icon := ActionIcon.create(t, _p(48.0))
	icon.position = Vector2(_p(4), _p(4))
	ring.add_child(icon)
	_label(row, Rect2(78, 4, 420, 30), info["name"], 24, col.lightened(0.35), UiFonts.BOLD)
	_label(row, Rect2(78, 34, rw - 92, 26), info["tip"], 17, Color(0.92, 0.88, 0.8, 0.72), UiFonts.BODY)
	# beste Antwort als farbige Plakette rechts
	var pill := PanelContainer.new()
	var ps := StyleBoxFlat.new()
	ps.bg_color = col.darkened(0.68)
	ps.border_color = col.lightened(0.1)
	ps.set_border_width_all(2)
	ps.set_corner_radius_all(roundi(13 * k))
	ps.content_margin_left = _p(14)
	ps.content_margin_right = _p(14)
	ps.content_margin_top = 1
	ps.content_margin_bottom = 1
	ps.anti_aliasing_size = 1.0
	pill.add_theme_stylebox_override("panel", ps)
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pl := Label.new()
	pl.text = "Antwort:  " + ANSWER.get(t, "")
	pl.add_theme_font_override("font", UiFonts.BOLD)
	pl.add_theme_font_size_override("font_size", _fs(18))
	pl.add_theme_color_override("font_color", col.lightened(0.6))
	pill.add_child(pl)
	row.add_child(pill)
	pill.size = pill.get_combined_minimum_size()
	pill.position = Vector2(row.size.x - pill.size.x - _p(12.0), _p(6)).round()
	_rows[t] = [row, sb]


## Abschnitt „Aktive Effekte“ ab Bild-y; gibt das Bild-y darunter zurück.
func _effects(top: float) -> float:
	_divider(top, "Aktive Effekte")
	var y := top + 44.0
	if _pl_list.is_empty() and _en_list.is_empty():
		var none := _label(self, Rect2(0, y, W, 28), "Keine Effekte aktiv", 19, Color(1, 1, 1, 0.55), UiFonts.BODY)
		none.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		return y + 36.0
	var col_w := (W - PAD_X * 2.0 - 28.0) * 0.5
	var hl := _column(_pl_list, false, "Du", battle.player.portrait, Vector2(PAD_X, y), col_w)
	var he := _column(_en_list, true, battle.enemy.display_name, battle.enemy.portrait, Vector2(PAD_X + col_w + 28.0, y), col_w)
	# feine Trennlinie zwischen den Spalten
	var sep := ColorRect.new()
	sep.color = Color(GOLD, 0.25)
	_place(sep, Rect2(W * 0.5, y + 6.0, 1.0 / k, maxf(hl, he) - 12.0))
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sep)
	return y + maxf(hl, he)


func _column(list: Array, negative: bool, title: String, portrait: StringName, at: Vector2, w: float) -> float:
	var accent := Color(1.0, 0.5, 0.45) if negative else GOLD.lightened(0.2)
	var px := 0.0
	var tex := _face(portrait)
	if tex:
		var holder := Panel.new()
		var hs := StyleBoxFlat.new()
		hs.bg_color = Color(0, 0, 0)
		hs.border_color = accent.darkened(0.2)
		hs.set_border_width_all(2)
		hs.set_corner_radius_all(roundi(6 * k))
		holder.add_theme_stylebox_override("panel", hs)
		_place(holder, Rect2(at, Vector2(40, 40)))
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(holder)
		var tr := TextureRect.new()
		tr.texture = tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.position = Vector2(2, 2)
		tr.size = holder.size - Vector2(4, 4)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(tr)
		px = 50.0
	_label(self, Rect2(at.x + px, at.y + 4, w - px, 32), title, 22, accent, UiFonts.BOLD)
	var y := at.y + 50.0
	if list.is_empty():
		_label(self, Rect2(at.x + 4, y, w - 8, 26), "Keine Effekte aktiv", 17, Color(1, 1, 1, 0.5), UiFonts.BODY)
		return y + 34.0 - at.y
	for entry: Array in list:
		var col: Color = entry[1]
		var kind := StatusIcon.kind_for(entry[0], negative, entry[2] if entry.size() > 2 else &"")
		var info := StatusIcon.describe(entry[0], kind, battle)
		var icon := StatusIcon.create(kind, col, _p(40.0))
		icon.position = Vector2(_p(at.x + 2), _p(y + 2))
		add_child(icon)
		_label(self, Rect2(at.x + 54, y, w - 56, 24), info["name"], 20, col.lightened(0.45), UiFonts.BOLD)
		var desc := _label(self, Rect2(at.x + 54, y + 25, w - 56, 20), info["desc"], 16, Color(0.92, 0.88, 0.8, 0.75), UiFonts.BODY)
		desc.clip_text = false
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		var dw := _p(w - 56)
		var dh := UiFonts.BODY.get_multiline_string_size(info["desc"], HORIZONTAL_ALIGNMENT_LEFT, dw, _fs(16)).y
		desc.size = Vector2(dw, ceilf(dh))   # erst nach dem Umbruch: sonst bleibt die volle Textbreite
		y += maxf(25.0 + dh / k, 44.0) + 12.0
	return y - at.y


# ---------------------------------------------------------------- Hilfen

func _p(v: float) -> float:
	return roundf(v * k)


func _fs(n: int) -> int:
	return maxi(roundi(n * k), 9)


## Position und Größe in Bildpixeln setzen (skaliert, auf ganze Pixel gerundet).
func _place(c: Control, r: Rect2) -> void:
	c.position = Vector2(_p(r.position.x), _p(r.position.y))
	c.size = Vector2(maxf(_p(r.size.x), 1.0), _p(r.size.y))


## Goldene Zierlinie mit Rauten und Abschnittstitel in der Mitte.
func _divider(y: float, text: String) -> void:
	var l := _label(self, Rect2(0, y, W, 34), text, 21, GOLD.lightened(0.1), UiFonts.CINZEL)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var tw := UiFonts.CINZEL.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, _fs(21)).x
	var deco := _Ornament.new()
	_place(deco, Rect2(0, y, W, 34))
	deco.gap = tw * 0.5 + _p(22.0)
	deco.reach = _p(300.0)
	deco.color = GOLD
	deco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(deco)


## Label in Bildpixeln (Schriftgröße wird mit k umgerechnet, nicht skaliert).
func _label(parent: Control, rect: Rect2, text: String, fs: int, col: Color, font: Font = null) -> Label:
	var l := Label.new()
	l.text = text
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.clip_text = true
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if font:
		l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", _fs(fs))
	l.add_theme_color_override("font_color", col)
	_place(l, rect)
	parent.add_child(l)
	return l


## Gesichtsausschnitt (oberes Quadrat) eines Porträts.
func _face(id: StringName) -> Texture2D:
	var path := "res://assets/portraits/%s.png" % id
	if not id or not ResourceLoader.exists(path):
		return null
	var full: Texture2D = load(path)
	var at := AtlasTexture.new()
	at.atlas = full
	var w := float(full.get_width())
	at.region = Rect2(0, full.get_height() * 0.06, w, w)
	return at


## Zierlinien links und rechts eines Abschnittstitels (mit Rauten an den Enden).
class _Ornament extends Control:
	var gap := 100.0
	var reach := 300.0
	var color := Color.WHITE

	func _draw() -> void:
		var cy := roundf(size.y * 0.5)
		var mid := roundf(size.x * 0.5)
		for side: float in [-1.0, 1.0]:
			var a := Vector2(mid + side * gap, cy)
			var b := Vector2(mid + side * (gap + reach), cy)
			draw_line(a, b, Color(color, 0.7), 1.5, true)
			draw_line(a + Vector2(0, 4), Vector2(mid + side * (gap + reach * 0.6), cy + 4), Color(color, 0.3), 1.0, true)
			for p: Vector2 in [a, b]:
				var r := 5.0 if p == a else 3.5
				draw_colored_polygon(PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0),
					p + Vector2(0, r), p + Vector2(-r, 0)]), color)
