extends Control
## Leuchtender Aether-Fortschrittsbalken. progress = 0..1

const COL_A := Color(0.62, 0.50, 1.0)  # Violett (links)
const COL_B := Color(0.45, 0.88, 1.0)  # Cyan (rechts)

var progress := 0.0
var _t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = mat


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var y := size.y * 0.5
	var h := maxf(2.0, size.y)
	var p := clampf(progress, 0.0, 1.0)

	# Schiene + Endsteine
	draw_line(Vector2(0, y), Vector2(w, y), Color(1, 1, 1, 0.09), h * 0.5)
	_diamond(Vector2(-h * 3.5, y), h * 1.2, Color(COL_A, 0.85))
	_diamond(Vector2(w + h * 3.5, y), h * 1.2, Color(COL_B, 0.85 if p >= 1.0 else 0.3))

	var x := w * p
	if x < 1.0:
		return

	# Füllung mit Farbverlauf Violett -> Cyan
	var segs := 48
	for i in segs:
		var x0 := x * i / segs
		var x1 := x * (i + 1) / segs
		var col := COL_A.lerp(COL_B, (x0 + x1) * 0.5 / w)
		draw_line(Vector2(x0, y), Vector2(x1, y), Color(col, 0.08), h * 4.5)
		draw_line(Vector2(x0, y), Vector2(x1, y), Color(col, 0.28), h * 1.8)
		draw_line(Vector2(x0, y), Vector2(x1, y), Color(col.lerp(Color.WHITE, 0.55), 0.95), h * 0.7)

	# Lichtimpuls, der durch die Füllung wandert
	var sx := (fposmod(_t * 0.45, 1.4) - 0.2) * w
	if sx > 0.0 and sx < x:
		var half := h * 14.0
		draw_line(Vector2(maxf(0.0, sx - half), y), Vector2(minf(x, sx + half), y), Color(1, 1, 1, 0.25), h * 0.9)
		draw_circle(Vector2(sx, y), h * 2.0, Color(1, 1, 1, 0.10), true, -1.0, true)

	# Leuchtende Spitze
	var pulse := 0.5 + 0.5 * sin(_t * 6.0)
	draw_circle(Vector2(x, y), h * (5.0 + pulse), Color(COL_B, 0.07), true, -1.0, true)
	draw_circle(Vector2(x, y), h * 2.4, Color(COL_B, 0.25), true, -1.0, true)
	draw_circle(Vector2(x, y), h * 1.0, Color(1, 1, 1, 0.95), true, -1.0, true)


func _diamond(p: Vector2, r: float, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)
	]), col)
