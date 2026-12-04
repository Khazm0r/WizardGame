extends Control
## Prozedural gezeichneter Aether-Magiekreis.
## - progress (0..1) lädt den äußeren Ring auf
## - highlight (0/1/2) lässt eine Klassen-Kugel aufleuchten, -1 = keine
## - flare (0..1) lässt den ganzen Kreis aufblitzen (am Ende des Ladens)

const AETHER := Color(0.45, 0.88, 1.0)
const VIOLET := Color(0.62, 0.50, 1.0)
const CORE := Color(0.85, 0.97, 1.0)
## Reihenfolge: Pyromancer, Chronomancer, Necromancer
const CLASS_COLORS := [Color(1.0, 0.50, 0.24), Color(1.0, 0.82, 0.42), Color(0.45, 1.0, 0.62)]

const GLYPH_COUNT := 28
## Bausteine für die prozeduralen Runen (Einheitsraum -0.5..0.5)
const STROKES := [
	[Vector2(0, -0.5), Vector2(0.32, -0.22)],
	[Vector2(0, -0.5), Vector2(-0.32, -0.22)],
	[Vector2(0, -0.12), Vector2(0.32, 0.16)],
	[Vector2(0, -0.12), Vector2(-0.32, 0.16)],
	[Vector2(0, 0.5), Vector2(0.32, 0.22)],
	[Vector2(0, 0.5), Vector2(-0.32, 0.22)],
	[Vector2(0, -0.25), Vector2(0.3, 0.0), Vector2(0, 0.25)],
	[Vector2(0, -0.25), Vector2(-0.3, 0.0), Vector2(0, 0.25)],
	[Vector2(-0.3, -0.35), Vector2(0.3, 0.35)],
	[Vector2(-0.3, 0.1), Vector2(0.3, 0.1)],
]

var progress := 0.0
var highlight := -1
var flare := 0.0

var _t := 0.0
var _hl := [0.0, 0.0, 0.0]
var _glyphs: Array = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = mat
	var rng := RandomNumberGenerator.new()
	rng.seed = 1337  # fester Seed = immer dieselben Runen
	for i in GLYPH_COUNT:
		_glyphs.append(_make_glyph(rng))


func _process(delta: float) -> void:
	_t += delta
	for i in 3:
		var goal := 1.0 if i == highlight else 0.0
		_hl[i] = move_toward(_hl[i], goal, delta * 2.5)
	queue_redraw()


func _make_glyph(rng: RandomNumberGenerator) -> Array:
	var lines: Array = []
	if rng.randf() < 0.85:
		lines.append(PackedVector2Array([Vector2(0, -0.5), Vector2(0, 0.5)]))
	for k in rng.randi_range(1, 3):
		lines.append(PackedVector2Array(STROKES[rng.randi() % STROKES.size()]))
	return lines


func _draw() -> void:
	var c := size * 0.5
	var R := minf(size.x, size.y) * 0.5 * (1.0 + 0.05 * flare)
	var w := maxf(1.0, R / 230.0)
	var breathe := 0.5 + 0.5 * sin(_t * 1.6)
	var b := 1.0 + flare * 1.5  # Helligkeit, steigt beim Aufblitzen

	# 1) Weicher Schein im Inneren
	for i in 10:
		var k := 1.0 - float(i) / 10.0
		draw_circle(c, R * (0.15 + 0.55 * k), Color(VIOLET, (0.016 + 0.010 * breathe) * b), true, -1.0, true)

	# 2) Äußerer Ladering = Fortschritt
	var r_out := R * 0.97
	_arc(c, r_out, 0.0, TAU, Color(AETHER, 0.16 * b), w * 0.8, false)
	var p := clampf(progress, 0.0, 1.0)
	if p > 0.001:
		var start := -PI * 0.5
		_arc(c, r_out, start, start + TAU * p, Color(AETHER, 0.95), w * 2.2)
		_orb(c + Vector2.from_angle(start + TAU * p) * r_out, w * 4.5, AETHER, 1.0)

	# 3) Skalenring (Uhrwerk), dreht langsam im Uhrzeigersinn
	var rot1 := _t * 0.12
	var r_tick := R * 0.91
	for i in 120:
		var dir := Vector2.from_angle(rot1 + TAU * i / 120.0)
		var big := i % 10 == 0
		var tick_len := R * (0.045 if big else 0.018)
		var alpha := (0.55 if big else 0.25) * b
		draw_line(c + dir * r_tick, c + dir * (r_tick - tick_len), Color(AETHER, minf(alpha, 1.0)), w * (1.4 if big else 0.8), true)

	# 4) Runenring, dreht gegen den Uhrzeigersinn
	var r_a := R * 0.775
	var r_b := R * 0.86
	_arc(c, r_a, 0.0, TAU, Color(VIOLET, minf(0.55 * b, 1.0)), w)
	_arc(c, r_b, 0.0, TAU, Color(VIOLET, minf(0.55 * b, 1.0)), w)
	var rot2 := -_t * 0.18
	var r_mid := (r_a + r_b) * 0.5
	var gsize := (r_b - r_a) * 0.62
	for i in _glyphs.size():
		var ang := rot2 + TAU * i / _glyphs.size()
		var rad := Vector2.from_angle(ang)
		var tng := Vector2(-rad.y, rad.x)
		var pos := c + rad * r_mid
		var shimmer := 0.35 + 0.65 * pow(0.5 + 0.5 * sin(_t * 2.2 - i * 0.7), 3.0)
		var col := Color(CORE, minf(shimmer * 0.9 * b, 1.0))
		for line in _glyphs[i]:
			var pts := PackedVector2Array()
			for q in line:
				pts.append(pos + tng * q.x * gsize - rad * q.y * gsize)
			draw_polyline(pts, col, w * 1.1, true)

	# 5) Hexagramm, langsame Drehung
	var rot3 := _t * 0.22
	var r_hex := R * 0.66
	_arc(c, r_hex, 0.0, TAU, Color(AETHER, minf(0.45 * b, 1.0)), w)
	for tri in 2:
		var pts := PackedVector2Array()
		for k in 4:
			pts.append(c + Vector2.from_angle(rot3 + tri * PI / 3.0 + k * TAU / 3.0 - PI * 0.5) * r_hex)
		draw_polyline(pts, Color(AETHER, 0.10 * b), w * 4.0, true)
		draw_polyline(pts, Color(AETHER, minf(0.55 * b, 1.0)), w * 1.1, true)

	# 6) Innerer Zahnkranz – schnell und gestrichelt
	var rot4 := -_t * 0.7
	var r_in := R * 0.36
	for i in 16:
		var a0 := rot4 + TAU * i / 16.0
		_arc(c, r_in, a0, a0 + TAU / 16.0 * 0.55, Color(VIOLET, minf(0.7 * b, 1.0)), w * 1.4)
	_arc(c, R * 0.30, 0.0, TAU, Color(AETHER, minf(0.35 * b, 1.0)), w * 0.8, false)

	# 7) Klassen-Kugeln auf den Spitzen: Pyromancer, Chronomancer, Necromancer
	for i in 3:
		var pos := c + Vector2.from_angle(rot3 + TAU * i / 3.0 - PI * 0.5) * r_hex
		var hl: float = _hl[i]
		var orb_r := w * (5.0 + 4.0 * hl) * (1.0 + 0.08 * sin(_t * 3.0 + i))
		_orb(pos, orb_r, CLASS_COLORS[i], 0.7 + 0.7 * hl + flare)
		_arc(pos, orb_r * 2.6, 0.0, TAU, Color(CLASS_COLORS[i], 0.25 + 0.5 * hl), w * 0.8, false)

	# 8) Kern
	var core_r := R * (0.055 + 0.012 * breathe) * (1.0 + flare * 0.8)
	_orb(c, core_r, CORE, 1.0 + flare)


func _arc(center: Vector2, r: float, a0: float, a1: float, col: Color, width: float, glow := true) -> void:
	var pts := maxi(8, int(absf(a1 - a0) * r / 6.0))
	if glow:
		draw_arc(center, r, a0, a1, pts, Color(col, col.a * 0.10), width * 6.0, true)
		draw_arc(center, r, a0, a1, pts, Color(col, col.a * 0.22), width * 2.6, true)
	draw_arc(center, r, a0, a1, pts, col, width, true)


func _orb(p: Vector2, r: float, col: Color, strength: float) -> void:
	draw_circle(p, r * 4.0, Color(col, minf(0.05 * strength, 1.0)), true, -1.0, true)
	draw_circle(p, r * 2.2, Color(col, minf(0.12 * strength, 1.0)), true, -1.0, true)
	draw_circle(p, r * 1.2, Color(col, minf(0.35 * strength, 1.0)), true, -1.0, true)
	draw_circle(p, r * 0.55, Color(col.lerp(Color.WHITE, 0.6), minf(0.95 * strength, 1.0)), true, -1.0, true)
