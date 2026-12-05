extends CanvasLayer
## Nahtloser Kampfübergang (ohne Ladebildschirm).
## Wird vom Autoload SceneLoader erzeugt – nicht direkt instanzieren.
##
## Ablauf: aktuelles Bild einfrieren -> es wirbelt um den Gegner und blendet in Licht ->
## unter dem Licht wird die (vorgeladene) Szene getauscht -> ein Lichtkreis öffnet die neue Szene.

signal finished

const OUT_SHADER := preload("encounter.gdshader")
const REVEAL_SHADER := preload("encounter_reveal.gdshader")

var _still: TextureRect
var _still_mat: ShaderMaterial
var _reveal: ColorRect
var _reveal_mat: ShaderMaterial


func _ready() -> void:
	layer = 110
	process_mode = Node.PROCESS_MODE_ALWAYS
	_still = TextureRect.new()
	_still.set_anchors_preset(Control.PRESET_FULL_RECT)
	_still.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_still.stretch_mode = TextureRect.STRETCH_SCALE
	_still.mouse_filter = Control.MOUSE_FILTER_STOP
	_still_mat = ShaderMaterial.new()
	_still_mat.shader = OUT_SHADER
	_still.material = _still_mat
	_still.visible = false
	add_child(_still)

	_reveal = ColorRect.new()
	_reveal.set_anchors_preset(Control.PRESET_FULL_RECT)
	_reveal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reveal_mat = ShaderMaterial.new()
	_reveal_mat.shader = REVEAL_SHADER
	_reveal.material = _reveal_mat
	_reveal.visible = false
	add_child(_reveal)


## center: Bildschirmposition (0..1) des Gegners. swirl: 1 = Kampfbeginn, 0 = ruhiger Rückweg.
func play(path: String, center: Vector2, swirl: float, out_time: float) -> void:
	var size := get_viewport().get_visible_rect().size
	var aspect := size.x / maxf(size.y, 1.0)

	# 1) Bild einfrieren (erst wenn der Frame fertig gezeichnet ist)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	_still.texture = ImageTexture.create_from_image(img)
	_still_mat.set_shader_parameter("center", center)
	_still_mat.set_shader_parameter("aspect", aspect)
	_still_mat.set_shader_parameter("swirl", swirl)
	_still_mat.set_shader_parameter("progress", 0.0)
	_still.visible = true

	# 2) Wirbel + Lichtblitz
	var tw := create_tween()
	tw.tween_property(_still_mat, "shader_parameter/progress", 1.0, out_time) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	await tw.finished

	# 3) Unter dem Licht die Szene tauschen und ihr zwei Frames zum Aufbauen geben
	var packed := SceneLoader.take_packed(path)
	if packed == null:
		push_error("[Kampfübergang] Szene konnte nicht geladen werden: %s" % path)
		_still.visible = false
		finished.emit()
		queue_free()
		return
	get_tree().change_scene_to_packed(packed)
	for i in 3:
		await get_tree().process_frame

	# 4) Lichtkreis öffnet die neue Szene
	_reveal_mat.set_shader_parameter("aspect", aspect)
	_reveal_mat.set_shader_parameter("progress", 0.0)
	_reveal.visible = true
	_still.visible = false
	var tw2 := create_tween()
	tw2.tween_property(_reveal_mat, "shader_parameter/progress", 1.0, 0.75) \
		.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	await tw2.finished
	finished.emit()
	queue_free()
