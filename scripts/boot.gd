extends Control
## Startszene: schwarzer Hintergrund, dann über den Ladebildschirm in den Hub.
## Automatische Tests (--screenshot=...) springen wie bisher direkt in den Kampf.

const HUB_SCENE := "res://aetherhold/scenes/aetherhold.tscn"
const BATTLE_SCENE := "res://scenes/main.tscn"


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.02, 0.05)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--screenshot="):
			get_tree().change_scene_to_file.call_deferred(BATTLE_SCENE)
			return
	SceneLoader.change_scene(HUB_SCENE)
