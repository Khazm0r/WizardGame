extends Node
## Autoload „Music“: Hintergrundmusik für das ganze Spiel.
##
## Schaut selbst, welche Szene gerade läuft, und spielt den passenden Track mit Überblendung
## und Endlosschleife. Kein anderes Skript muss etwas aufrufen.
##
## Neues Gebiet anbinden: je eine Zeile in WORLD_MUSIC und BATTLE_MUSIC eintragen.
## Schlüssel ist immer die Welt-Szene des Gebiets (wie in Expedition.LEVELS[...]["world"]).
## Kampfmusik richtet sich nach dem Gebiet, aus dem man in den Kampf gegangen ist.
##
## Von Hand geht es auch: Music.play("res://assets/music/xyz.mp3") bzw. Music.stop().
## Die Lautstärke regelt der Master-Regler im Menü (GameSettings.volume).

const DIR := "res://assets/music/"

## Musik im Hub
const HUB_SCENE := "res://aetherhold/scenes/aetherhold.tscn"
const HUB_MUSIC := DIR + "age_of_wonder.mp3"

## Musik beim Herumlaufen im Gebiet: Welt-Szene -> Track
const WORLD_MUSIC := {
	"res://scenes/expedition.tscn": DIR + "ppeak_overworld.mp3",          # Wald der Lebenshexe
	"res://scenes/expedition_jungle.tscn": DIR + "ppeak_overworld.mp3",   # Urwald der vier Lichtungen
	"res://scenes/expedition_viking.tscn": DIR + "ppeak_overworld.mp3",   # Hrimfjord
	"res://scenes/expedition_ostasien.tscn": DIR + "shenxian_drumless.mp3",   # Tempel von Shenlan
}

## Musik im Kampf: Welt-Szene des aktuellen Gebiets -> Track
const BATTLE_MUSIC := {
	"res://scenes/expedition.tscn": DIR + "ppeak_combat_3.mp3",
	"res://scenes/expedition_jungle.tscn": DIR + "ppeak_combat_3.mp3",
	"res://scenes/expedition_viking.tscn": DIR + "ppeak_combat_1.mp3",
	"res://scenes/expedition_ostasien.tscn": DIR + "wuxia.mp3",
}

## Lautstärke der Musik relativ zum Master (dB). Musik soll unter den Effekten liegen.
const MUSIC_DB := -8.0
const FADE := 1.6

var _players: Array[AudioStreamPlayer] = []
var _active := 0
var _current := ""
var _scene := ""
var _tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # läuft auch im Pausemenü weiter
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.volume_db = -80.0
		add_child(p)
		_players.append(p)


func _process(_delta: float) -> void:
	var cs := get_tree().current_scene
	var path := cs.scene_file_path if cs else ""
	if path == _scene:
		return
	_scene = path
	var track := _track_for(path)
	if track != "":
		play(track)
	elif path != "":
		stop()


## Welcher Track zu dieser Szene gehört ("" = keiner bekannt).
func _track_for(path: String) -> String:
	if path == HUB_SCENE:
		return HUB_MUSIC
	if WORLD_MUSIC.has(path):
		return WORLD_MUSIC[path]
	if path == Expedition.BATTLE_SCENE:
		return BATTLE_MUSIC.get(Expedition.WORLD_SCENE, "")
	# Ladebildschirm, Startszene o. Ä.: laufende Musik einfach weiterspielen
	return _current if path.contains("boot") or path.contains("loading") else ""


## Spielt einen Track (überblendet). Derselbe Track läuft einfach weiter.
func play(path: String, fade := FADE) -> void:
	if path == _current:
		return
	var stream := load(path) as AudioStream
	if stream == null:
		push_warning("Music: Track fehlt: " + path)
		return
	if stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
	elif stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	_current = path
	print_verbose("Musik: ", path.get_file())
	if OS.get_cmdline_user_args().has("--musiclog"):
		print("Musik: ", path.get_file(), " in ", _scene)
	var old := _players[_active]
	_active = 1 - _active
	var nxt := _players[_active]
	nxt.stream = stream
	nxt.volume_db = -40.0
	nxt.play()
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel(true)
	_tween.tween_property(nxt, "volume_db", MUSIC_DB, fade).set_trans(Tween.TRANS_SINE)
	if old.playing:
		_tween.tween_property(old, "volume_db", -60.0, fade)
		_tween.chain().tween_callback(old.stop)


func stop(fade := FADE) -> void:
	if _current == "":
		return
	_current = ""
	var p := _players[_active]
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(p, "volume_db", -60.0, fade)
	_tween.tween_callback(p.stop)


## Welcher Track gerade läuft (für Tests).
func current() -> String:
	return _current
