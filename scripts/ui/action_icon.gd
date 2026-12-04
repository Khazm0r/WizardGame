class_name ActionIcon
extends Control
## Rundes Symbol eines Aktionstyps (ActionTypes.Type), komplett gezeichnet:
## Blitz = schnell, Hammer = schwer, Schild = Abwehr, Sanduhr = Vorbereitung,
## Pfeil hoch = Verstärkung, Schwert = Angriff, Kreuz = Heilung,
## Fragezeichen = Finte, Stern = Spezial, Sterne = Taumelt.

var type := ActionTypes.Type.ATTACK:
	set(v):
		type = v
		queue_redraw()


static func create(t: int, px := 32.0) -> ActionIcon:
	var icon := ActionIcon.new()
	icon.type = t
	icon.custom_minimum_size = Vector2(px, px)
	icon.size = Vector2(px, px)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon


func _draw() -> void:
	var s := minf(size.x, size.y)
	var col := ActionTypes.color(type)
	var c := Vector2(s, s) * 0.5
	draw_circle(c, s * 0.5, Color(0.05, 0.04, 0.07))
	draw_circle(c, s * 0.46, col.darkened(0.62))
	draw_arc(c, s * 0.46, 0.0, TAU, 40, col, maxf(s * 0.06, 1.5), true)
	var g := col.lightened(0.55)
	match type:
		ActionTypes.Type.QUICK:
			_poly(s, [Vector2(0.56, 0.16), Vector2(0.3, 0.54), Vector2(0.48, 0.54),
				Vector2(0.42, 0.86), Vector2(0.7, 0.44), Vector2(0.52, 0.44), Vector2(0.6, 0.16)], g)
		ActionTypes.Type.HEAVY:
			_rect(s, Rect2(0.2, 0.22, 0.6, 0.24), g)   # Hammerkopf
			_rect(s, Rect2(0.44, 0.46, 0.12, 0.36), g)  # Stiel
		ActionTypes.Type.DEFENSE:
			_poly(s, [Vector2(0.5, 0.18), Vector2(0.76, 0.28), Vector2(0.72, 0.56),
				Vector2(0.5, 0.82), Vector2(0.28, 0.56), Vector2(0.24, 0.28)], g)
			_poly(s, [Vector2(0.5, 0.28), Vector2(0.66, 0.34), Vector2(0.63, 0.54),
				Vector2(0.5, 0.7)], col.darkened(0.3))
		ActionTypes.Type.SETUP:   # Sanduhr
			_rect(s, Rect2(0.28, 0.18, 0.44, 0.07), g)
			_rect(s, Rect2(0.28, 0.75, 0.44, 0.07), g)
			_poly(s, [Vector2(0.33, 0.25), Vector2(0.67, 0.25), Vector2(0.5, 0.5)], g)
			_poly(s, [Vector2(0.5, 0.5), Vector2(0.67, 0.75), Vector2(0.33, 0.75)], g)
		ActionTypes.Type.BUFF:    # Pfeil nach oben
			_poly(s, [Vector2(0.5, 0.16), Vector2(0.78, 0.48), Vector2(0.6, 0.48),
				Vector2(0.6, 0.82), Vector2(0.4, 0.82), Vector2(0.4, 0.48), Vector2(0.22, 0.48)], g)
		ActionTypes.Type.HEAL:
			_rect(s, Rect2(0.41, 0.2, 0.18, 0.6), g)
			_rect(s, Rect2(0.2, 0.41, 0.6, 0.18), g)
		ActionTypes.Type.SPECIAL:
			_star(s, Vector2(0.5, 0.5), 0.32, 0.11, g)
		ActionTypes.Type.STAGGER:
			_star(s, Vector2(0.34, 0.4), 0.16, 0.05, g)
			_star(s, Vector2(0.64, 0.34), 0.13, 0.04, g)
			_star(s, Vector2(0.55, 0.68), 0.15, 0.05, g)
		ActionTypes.Type.FEINT:
			var font := ThemeDB.fallback_font
			var fs := int(s * 0.62)
			var w := font.get_string_size("?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			draw_string(font, Vector2((s - w) * 0.5, s * 0.72), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, g)
		_:   # Angriff: Schwert schräg
			_poly(s, [Vector2(0.74, 0.2), Vector2(0.8, 0.26), Vector2(0.42, 0.64), Vector2(0.36, 0.58)], g)
			_poly(s, [Vector2(0.28, 0.54), Vector2(0.34, 0.48), Vector2(0.52, 0.66), Vector2(0.46, 0.72)], g)
			_poly(s, [Vector2(0.36, 0.64), Vector2(0.42, 0.7), Vector2(0.28, 0.84), Vector2(0.22, 0.78)], g)


func _poly(s: float, pts: Array, col: Color) -> void:
	var p := PackedVector2Array()
	for v: Vector2 in pts:
		p.append(v * s)
	draw_colored_polygon(p, col)


func _rect(s: float, r: Rect2, col: Color) -> void:
	draw_rect(Rect2(r.position * s, r.size * s), col)


func _star(s: float, c: Vector2, outer: float, inner: float, col: Color) -> void:
	var pts: Array = []
	for i in 8:
		var a := -PI * 0.5 + i * PI / 4.0
		pts.append(c + Vector2(cos(a), sin(a)) * (outer if i % 2 == 0 else inner))
	_poly(s, pts, col)
