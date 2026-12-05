extends CanvasLayer
## Einfache Oberfläche: Hinweise, Interaktions-Prompt, Titel und Blende.

@onready var prompt: Label = $Prompt
@onready var title: Label = $Title
@onready var subtitle: Label = $Subtitle
@onready var toast_label: Label = $Toast
@onready var fade: ColorRect = $Fade
@onready var help: Label = $Help

var _title_tw: Tween
var _toast_tw: Tween


func _ready() -> void:
	prompt.visible = false
	title.modulate.a = 0.0
	subtitle.modulate.a = 0.0
	toast_label.modulate.a = 0.0


func set_prompt(text: String) -> void:
	prompt.text = text
	prompt.visible = text != ""


func show_title(t: String, sub: String, hold := 2.8) -> void:
	title.text = t
	subtitle.text = sub
	if _title_tw:
		_title_tw.kill()
	_title_tw = create_tween()
	_title_tw.tween_property(title, "modulate:a", 1.0, 0.8)
	_title_tw.parallel().tween_property(subtitle, "modulate:a", 1.0, 1.0)
	_title_tw.tween_interval(hold)
	_title_tw.tween_property(title, "modulate:a", 0.0, 1.0)
	_title_tw.parallel().tween_property(subtitle, "modulate:a", 0.0, 1.0)


func toast(text: String) -> void:
	toast_label.text = text
	if _toast_tw:
		_toast_tw.kill()
	_toast_tw = create_tween()
	_toast_tw.tween_property(toast_label, "modulate:a", 1.0, 0.25)
	_toast_tw.tween_interval(2.6)
	_toast_tw.tween_property(toast_label, "modulate:a", 0.0, 0.6)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_H:
		help.visible = not help.visible
