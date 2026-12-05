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
const BattleTransition := preload("battle_transition.gd")

## Mindestdauer des Ladebalkens in Sekunden (verhindert Aufflackern bei kleinen Szenen).
var min_duration := 2.0

var _screen: LoadingScreen = null
var _transition: BattleTransition = null
var _requested := {}          ## Pfad -> true: läuft/lief schon im Hintergrund
var _cache := {}              ## Pfad -> PackedScene (bleibt geladen, damit der Wechsel sofort geht)
var _intro_pending := false


# ------------------------------------------------------------ Kampfübergang (nahtlos)
# Ladebildschirm nur bei Gebietswechseln. In den Kampf (und zurück) geht es ohne:
#     SceneLoader.preload_scene(Expedition.BATTLE_SCENE)       # früh, z. B. in _ready()
#     SceneLoader.enter_battle(Expedition.BATTLE_SCENE, foe_screen_pos)
#     SceneLoader.leave_battle(Expedition.WORLD_SCENE)

## Lädt eine Szene schon im Hintergrund, damit der spätere Wechsel ohne Wartezeit klappt.
func preload_scene(path: String) -> void:
	if _cache.has(path) or _requested.has(path):
		return
	if ResourceLoader.load_threaded_request(path, "", true) == OK:
		_requested[path] = true


## Liefert die Szene (wartet notfalls, bis das Hintergrundladen fertig ist).
func take_packed(path: String) -> PackedScene:
	if _cache.has(path):
		return _cache[path]
	var packed: PackedScene
	if _requested.has(path):
		packed = ResourceLoader.load_threaded_get(path) as PackedScene
		_requested.erase(path)
	if packed == null:   # nie angefragt oder schon vom Ladebildschirm abgeholt
		packed = load(path) as PackedScene
	if packed != null:
		_cache[path] = packed
	return packed


## Wirbel um den Gegner -> Licht -> Kampfarena. center = Gegner auf dem Bildschirm (0..1).
func enter_battle(path: String, center := Vector2(0.5, 0.5)) -> void:
	_intro_pending = true
	_run_transition(path, center, 1.0, 0.7)


## Ruhiger Rückweg aus dem Kampf in die Welt.
func leave_battle(path: String) -> void:
	_run_transition(path, Vector2(0.5, 0.5), 0.0, 0.45)


## Die Kampfszene fragt das einmal ab: true = sie wurde über den Übergang betreten
## und soll mit einem Kameraschwenk beginnen.
func take_battle_intro() -> bool:
	var v := _intro_pending
	_intro_pending = false
	return v


func _run_transition(path: String, center: Vector2, swirl: float, out_time: float) -> void:
	if is_loading():
		push_warning("[SceneLoader] Es läuft schon ein Wechsel – ignoriere: %s" % path)
		return
	preload_scene(path)
	_transition = BattleTransition.new()
	get_tree().root.add_child(_transition)
	_transition.finished.connect(func() -> void:
		_transition = null
		scene_changed.emit(path))
	_transition.play(path, center, swirl, out_time)


# ------------------------------------------------------------ Ladebildschirm (Gebiete)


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
	return is_instance_valid(_screen) or is_instance_valid(_transition)


func _on_finished(success: bool, path: String) -> void:
	_screen = null
	if success:
		scene_changed.emit(path)
	else:
		load_failed.emit(path)
