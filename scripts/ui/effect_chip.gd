class_name EffectChip
extends Control
## Kleiner Chip auf einer Karte: gezeichnetes Symbol + kurze Zahl
## (z. B. Mana-Edelstein "+1", Flamme "3", Schneeflocke "+2").

const H := 22.0

var icon: StringName
var text := ""
var color := Color.WHITE
var font: Font
var font_size := 13
var h := H                 ## Höhe (größer für die Hauptzeile: Schaden, Heilung, Schild)
var plain := false         ## ohne Kapsel-Hintergrund


static func create(e: Dictionary, f: Font, fs := 13, height := H) -> EffectChip:
	var chip := EffectChip.new()
	chip.icon = e["icon"]
	chip.text = e["text"]
	chip.color = e["color"]
	chip.font = f
	chip.font_size = fs
	chip.h = height
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.size = Vector2(chip.width(), height)
	return chip


func width() -> float:
	var w := h + 2.0
	if text != "":
		w += font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + 4.0
	return w


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var bg := StyleBoxFlat.new()
	bg.bg_color = color.darkened(0.72)
	bg.bg_color.a = 0.92
	bg.border_color = color.darkened(0.1)
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(int(H * 0.5))
	bg.set_corner_radius_all(int(h * 0.5))
	if not plain:
		draw_style_box(bg, r)
	_glyph(Rect2(2, 2, h - 4, h - 4), color.lightened(0.35))
	if text != "":
		var asc := font.get_ascent(font_size)
		var desc := font.get_descent(font_size)
		var y := (h + asc - desc) * 0.5
		draw_string_outline(font, Vector2(h, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 3, Color(0, 0, 0, 0.8))
		draw_string(font, Vector2(h, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color.lightened(0.55))


## Zeichnet das Symbol in das Quadrat q (Koordinaten 0..1).
func _glyph(q: Rect2, g: Color) -> void:
	var p := func(pts: Array) -> void:
		var arr := PackedVector2Array()
		for v: Vector2 in pts:
			arr.append(q.position + v * q.size)
		draw_colored_polygon(arr, g)
	var at := func(v: Vector2) -> Vector2: return q.position + v * q.size
	var s := q.size.x
	var lw := maxf(s * 0.13, 1.5)
	match icon:
		&"mana":   # Edelstein
			p.call([Vector2(0.5, 0.05), Vector2(0.88, 0.42), Vector2(0.5, 0.95), Vector2(0.12, 0.42)])
		&"energy":   # vierzackiger Stern (Ultimate-Energie)
			var pts: Array = []
			for i in 8:
				var a := -PI * 0.5 + i * PI / 4.0
				pts.append(Vector2(0.5, 0.5) + Vector2(cos(a), sin(a)) * (0.48 if i % 2 == 0 else 0.16))
			p.call(pts)
		&"mana_later":   # Edelstein mit Pfeil: kommt im nächsten Zug
			p.call([Vector2(0.36, 0.05), Vector2(0.66, 0.38), Vector2(0.36, 0.8), Vector2(0.06, 0.38)])
			p.call([Vector2(0.62, 0.62), Vector2(0.98, 0.8), Vector2(0.62, 0.98)])
		&"empower":   # Schwert mit Aufwärtspfeil
			p.call([Vector2(0.62, 0.06), Vector2(0.72, 0.16), Vector2(0.3, 0.58), Vector2(0.2, 0.48)])
			p.call([Vector2(0.08, 0.46), Vector2(0.16, 0.38), Vector2(0.4, 0.62), Vector2(0.32, 0.7)])
			p.call([Vector2(0.2, 0.58), Vector2(0.28, 0.66), Vector2(0.1, 0.84), Vector2(0.02, 0.76)])
			p.call([Vector2(0.8, 0.44), Vector2(0.98, 0.66), Vector2(0.86, 0.66), Vector2(0.86, 0.96),
				Vector2(0.74, 0.96), Vector2(0.74, 0.66), Vector2(0.62, 0.66)])
		&"stack":  # zwei Winkel nach oben
			for dy: float in [0.0, 0.38]:
				draw_polyline(PackedVector2Array([at.call(Vector2(0.15, 0.5 + dy)), at.call(Vector2(0.5, 0.15 + dy)),
					at.call(Vector2(0.85, 0.5 + dy))]), g, lw, true)
		&"posture":   # gebrochenes Schild: zwei Hälften, durch einen Zickzack-Riss getrennt
			p.call([Vector2(0.44, 0.04), Vector2(0.5, 0.2), Vector2(0.38, 0.42), Vector2(0.5, 0.62),
				Vector2(0.4, 0.94), Vector2(0.12, 0.6), Vector2(0.05, 0.18)])
			p.call([Vector2(0.56, 0.04), Vector2(0.95, 0.18), Vector2(0.88, 0.6), Vector2(0.6, 0.96),
				Vector2(0.62, 0.64), Vector2(0.5, 0.42), Vector2(0.62, 0.2)])
		&"burn":   # Flamme
			p.call([Vector2(0.5, 0.02), Vector2(0.78, 0.42), Vector2(0.84, 0.68), Vector2(0.66, 0.92),
				Vector2(0.34, 0.92), Vector2(0.16, 0.68), Vector2(0.28, 0.4), Vector2(0.4, 0.5)])
		&"frost":   # Schneeflocke
			for a in 3:
				var d := Vector2.from_angle(a * PI / 3.0) * 0.45
				draw_line(at.call(Vector2(0.5, 0.5) - d), at.call(Vector2(0.5, 0.5) + d), g, lw, true)
		&"curse":   # Totenkopf, schlicht
			draw_circle(at.call(Vector2(0.5, 0.42)), s * 0.36, g)
			p.call([Vector2(0.3, 0.6), Vector2(0.7, 0.6), Vector2(0.64, 0.92), Vector2(0.36, 0.92)])
			draw_circle(at.call(Vector2(0.36, 0.44)), s * 0.1, color.darkened(0.75))
			draw_circle(at.call(Vector2(0.64, 0.44)), s * 0.1, color.darkened(0.75))
		&"weak":   # Pfeil nach unten
			p.call([Vector2(0.38, 0.08), Vector2(0.62, 0.08), Vector2(0.62, 0.5), Vector2(0.86, 0.5),
				Vector2(0.5, 0.95), Vector2(0.14, 0.5), Vector2(0.38, 0.5)])
		&"up":   # Pfeil nach oben
			p.call([Vector2(0.5, 0.05), Vector2(0.86, 0.5), Vector2(0.62, 0.5), Vector2(0.62, 0.92),
				Vector2(0.38, 0.92), Vector2(0.38, 0.5), Vector2(0.14, 0.5)])
		&"silence":   # durchgestrichener Kreis
			draw_arc(at.call(Vector2(0.5, 0.5)), s * 0.4, 0.0, TAU, 20, g, lw, true)
			draw_line(at.call(Vector2(0.22, 0.22)), at.call(Vector2(0.78, 0.78)), g, lw, true)
		&"mark":   # Zielscheibe
			draw_arc(at.call(Vector2(0.5, 0.5)), s * 0.42, 0.0, TAU, 20, g, lw * 0.8, true)
			draw_arc(at.call(Vector2(0.5, 0.5)), s * 0.22, 0.0, TAU, 16, g, lw * 0.8, true)
			draw_circle(at.call(Vector2(0.5, 0.5)), s * 0.07, g)
		&"heal":
			p.call([Vector2(0.38, 0.08), Vector2(0.62, 0.08), Vector2(0.62, 0.38), Vector2(0.92, 0.38),
				Vector2(0.92, 0.62), Vector2(0.62, 0.62), Vector2(0.62, 0.92), Vector2(0.38, 0.92),
				Vector2(0.38, 0.62), Vector2(0.08, 0.62), Vector2(0.08, 0.38), Vector2(0.38, 0.38)])
		&"shield", &"reflect":
			p.call([Vector2(0.5, 0.04), Vector2(0.9, 0.18), Vector2(0.84, 0.58), Vector2(0.5, 0.96),
				Vector2(0.16, 0.58), Vector2(0.1, 0.18)])
			if icon == &"reflect":   # Rückpfeil im Schild
				draw_polyline(PackedVector2Array([at.call(Vector2(0.66, 0.3)), at.call(Vector2(0.34, 0.5)),
					at.call(Vector2(0.66, 0.7))]), color.darkened(0.7), lw, true)
		&"hits", &"counter", &"dmg":   # Schwert
			p.call([Vector2(0.82, 0.08), Vector2(0.92, 0.18), Vector2(0.4, 0.7), Vector2(0.3, 0.6)])
			p.call([Vector2(0.16, 0.56), Vector2(0.26, 0.46), Vector2(0.54, 0.74), Vector2(0.44, 0.84)])
			p.call([Vector2(0.3, 0.7), Vector2(0.38, 0.78), Vector2(0.16, 0.98), Vector2(0.06, 0.9)])
		&"parry":   # zwei gekreuzte Klingen
			for flip: float in [1.0, -1.0]:
				var a := Vector2(0.5 - 0.4 * flip, 0.1)
				var b := Vector2(0.5 + 0.34 * flip, 0.84)
				draw_line(at.call(a), at.call(b), g, lw * 1.2, true)
				var hilt := Vector2(0.5 + 0.22 * flip, 0.66)
				draw_line(at.call(hilt + Vector2(-0.1, 0.06) * Vector2(flip, 1)), at.call(hilt + Vector2(0.1, -0.06) * Vector2(flip, 1)), g, lw, true)
		&"stop":   # Achteck mit Querbalken (Unterbrechen)
			var pts: Array = []
			for i in 8:
				var a := PI / 8.0 + i * PI / 4.0
				pts.append(Vector2(0.5, 0.5) + Vector2(cos(a), sin(a)) * 0.47)
			p.call(pts)
			draw_rect(Rect2(at.call(Vector2(0.24, 0.42)), Vector2(0.52, 0.16) * s), color.darkened(0.75))
		&"blood":   # Tropfen
			p.call([Vector2(0.5, 0.04), Vector2(0.78, 0.5), Vector2(0.8, 0.72), Vector2(0.64, 0.94),
				Vector2(0.36, 0.94), Vector2(0.2, 0.72), Vector2(0.22, 0.5)])
		&"trap":   # Zacken
			p.call([Vector2(0.05, 0.92), Vector2(0.25, 0.3), Vector2(0.4, 0.92)])
			p.call([Vector2(0.3, 0.92), Vector2(0.5, 0.08), Vector2(0.7, 0.92)])
			p.call([Vector2(0.6, 0.92), Vector2(0.75, 0.3), Vector2(0.95, 0.92)])
		&"summon":   # Figur
			draw_circle(at.call(Vector2(0.5, 0.28)), s * 0.2, g)
			p.call([Vector2(0.2, 0.95), Vector2(0.28, 0.56), Vector2(0.72, 0.56), Vector2(0.8, 0.95)])
		&"eye":
			p.call([Vector2(0.04, 0.5), Vector2(0.3, 0.24), Vector2(0.7, 0.24), Vector2(0.96, 0.5),
				Vector2(0.7, 0.76), Vector2(0.3, 0.76)])
			draw_circle(at.call(Vector2(0.5, 0.5)), s * 0.17, color.darkened(0.75))
		&"time":   # Sanduhr
			p.call([Vector2(0.18, 0.06), Vector2(0.82, 0.06), Vector2(0.5, 0.5)])
			p.call([Vector2(0.5, 0.5), Vector2(0.82, 0.94), Vector2(0.18, 0.94)])
		&"again":   # Doppelpfeil vorwärts
			p.call([Vector2(0.06, 0.15), Vector2(0.5, 0.5), Vector2(0.06, 0.85)])
			p.call([Vector2(0.48, 0.15), Vector2(0.94, 0.5), Vector2(0.48, 0.85)])
		&"pierce":   # Pfeil durch Linie
			draw_line(at.call(Vector2(0.06, 0.5)), at.call(Vector2(0.7, 0.5)), g, lw, true)
			p.call([Vector2(0.6, 0.22), Vector2(0.96, 0.5), Vector2(0.6, 0.78)])
			draw_line(at.call(Vector2(0.4, 0.1)), at.call(Vector2(0.4, 0.9)), g, lw * 0.6, true)
		&"dice":
			p.call([Vector2(0.1, 0.1), Vector2(0.9, 0.1), Vector2(0.9, 0.9), Vector2(0.1, 0.9)])
			for v: Vector2 in [Vector2(0.3, 0.3), Vector2(0.5, 0.5), Vector2(0.7, 0.7)]:
				draw_circle(at.call(v), s * 0.08, color.darkened(0.75))
		_:
			draw_circle(at.call(Vector2(0.5, 0.5)), s * 0.3, g)
