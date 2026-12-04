class_name ManaGems
extends Control
## Mana als Reihe geschliffener Kristalle. Neue Kristalle springen kurz auf.

const FULL := Color(0.3, 0.68, 1.0)

var count := 6
var value := 0
var _pop: Array[float] = []


func setup(max_count: int, start_value: int) -> void:
	count = max_count
	value = start_value
	_pop.resize(count)
	_pop.fill(1.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_value(v: int) -> void:
	if v == value:
		return
	for i in count:
		if (i < v) != (i < value):
			_pop[i] = 1.7 if i < v else 0.6
	value = v
	var tw := create_tween()
	tw.tween_method(_ease_pop, 0.0, 1.0, 0.35)


func _ease_pop(t: float) -> void:
	for i in count:
		_pop[i] = lerpf(_pop[i], 1.0, t)
	queue_redraw()


func _draw() -> void:
	var h := size.y
	var step := h * 1.05
	for i in count:
		var c := Vector2(h * 0.5 + i * step, h * 0.5)
		var s := h * 0.46 * _pop[i]
		var top := c + Vector2(0, -s)
		var right := c + Vector2(s * 0.78, 0)
		var bottom := c + Vector2(0, s)
		var left := c + Vector2(-s * 0.78, 0)
		var full := i < value
		draw_colored_polygon([top + Vector2(0, -2), right + Vector2(2, 0), bottom + Vector2(0, 2), left + Vector2(-2, 0)],
			Color(0.02, 0.04, 0.1, 0.95))
		if full:
			draw_colored_polygon([top, right, bottom, left], FULL)
			draw_colored_polygon([top, c, left], FULL.lightened(0.45))         # helle Facette
			draw_colored_polygon([c, right, bottom], FULL.darkened(0.3))       # dunkle Facette
			draw_polyline([top, right, bottom, left, top], Color(0.85, 0.95, 1.0), 1.5, true)
		else:
			draw_colored_polygon([top, right, bottom, left], Color(0.1, 0.16, 0.3, 0.9))
			draw_polyline([top, right, bottom, left, top], Color(0.35, 0.5, 0.75, 0.7), 1.2, true)
