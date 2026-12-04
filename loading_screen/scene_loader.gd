extends Node
## Autoload „SceneLoader“ – wechselt Szenen über den Aetherwake-Ladebildschirm.
##
## Benutzung (von überall im Spiel):
##     SceneLoader.change_scene("res://welt/hub.tscn")
##
## Signale, falls du nach dem Laden etwas tun willst:
##     SceneLoader.scene_changed.connect(func(path): print("Da: ", path))

signal scene_changed(path: String)
signal load_failed(path: String)

const LoadingScreen := preload("loading_screen.gd")

## Mindestdauer des Ladebalkens in Sekunden (verhindert Aufflackern bei kleinen Szenen).
var min_duration := 2.0

var _screen: LoadingScreen = null


func change_scene(path: String) -> void:
	if is_loading():
		push_warning("[SceneLoader] Es wird bereits geladen – ignoriere: %s" % path)
		return
	_screen = LoadingScreen.new()
	_screen.min_duration = min_duration
	_screen.finished.connect(_on_finished.bind(path))
	# deferred: funktioniert auch, wenn change_scene() in einem _ready() aufgerufen wird
	get_tree().root.add_child.call_deferred(_screen)
	_screen.start.call_deferred(path)


func is_loading() -> bool:
	return is_instance_valid(_screen)


func _on_finished(success: bool, path: String) -> void:
	_screen = null
	if success:
		scene_changed.emit(path)
	else:
		load_failed.emit(path)
