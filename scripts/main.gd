extends Node3D
## Duell-Szene: verbindet die Kampflogik (Battle) mit Figuren, Effekten und Anzeige.
## Ein Zug: Gegner sagt an -> du antwortest -> erst dein Zauber, dann seiner ->
## Haltung prüfen. Ist sie voll, taumelt der Gegner und du bekommst den Todesstoß.

const IDLE := "Idle_Loop"
const K := SpellCard.Kind
const I := EnemyLibrary.Intent
## Zauber mit eigener Effekt-Szene statt der einfachen Leuchtkugel
const SPELL_SCENES := {
	&"flammensturm": preload("res://scenes/vfx/flammensturm.tscn"),
}

@onready var player_node: ModularCharacter = $Player
@onready var enemy_node: ModularCharacter = $Opponent
@onready var circle: MeshInstance3D = $SpellCircle
@onready var cam: Camera3D = $Camera3D

var battle: Battle
var hud: BattleHud
var autoplay := false    # nur für automatische Tests
var shot_path := ""
var spec: StringName = &"pyromancer"
var force_card: StringName    # Test: diese Karte bevorzugt spielen
var _ally_orbs := {}          # Verbündeten-id -> leuchtende Kugel neben dir
var _leaving := false         # Szenenwechsel läuft schon
var _test_foe := -1           # Test (--foe=): dieser Gegner des Gebiets statt des Bosses
var _turn_circles: TurnCircles   # Stand- und Gehilfenkreise + Uhrzeiger als Zug-Anzeige
## Kampfkamera: schräg hinter dir (etwas über deine Schulter), Blick mehr zum Gegner.
const CAM_LOOK := Vector3(0, 0.3, -1.3)
const ALLY_SPOTS := [Vector3(-1.3, 1.1, 0.5), Vector3(1.3, 1.1, 0.5), Vector3(0.0, 1.7, 1.2)]
const INTRO_TIME := 1.4


## Im Urwald (Gebiet 1) steht der Kampfkreis auf der Urwald-Wiese statt im Wald.
func _enter_tree() -> void:
	if not Expedition.active:   # direkter Testlauf: Gebiet schon hier festlegen
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--level="):
				Expedition.set_level(int(arg.trim_prefix("--level=")))
	JungleArena.install_battle_backdrop(self)
	VikingArena.install_battle_backdrop(self)   # Hrimfjord: Platz vor der Jarlshalle
	ShenlanArena.install_battle_backdrop(self)  # Shenlan: Platz vor der Haupthalle


func _ready() -> void:
	cam.look_at(CAM_LOOK)
	# Figuren schauen sich an (Quaternius-Modelle blicken in +Z → use_model_front)
	player_node.look_at(Vector3(enemy_node.position.x, 0, enemy_node.position.z), Vector3.UP, true)
	enemy_node.look_at(Vector3(player_node.position.x, 0, player_node.position.z), Vector3.UP, true)
	player_node.play(IDLE)

	# Kampfkreis: gemaltes Bild statt des alten Linien-Shaders
	var circle_mat := ShaderMaterial.new()
	circle_mat.shader = preload("res://shaders/battle_circle.gdshader")
	circle_mat.set_shader_parameter("circle_tex", preload("res://assets/circle/battle_circle.png"))
	circle_mat.set_shader_parameter("clock_tex", preload("res://assets/ui/clock_face.png"))
	circle.material_override = circle_mat
	# Standkreise für dich und den Gegner; der Stern im Kampfkreis zeigt, wer dran ist
	_turn_circles = TurnCircles.new()
	_turn_circles.name = "TurnCircles"
	add_child(_turn_circles)
	_turn_circles.setup(player_node.position, enemy_node.position, circle_mat)

	# Nur zum automatischen Testen:
	# godot -- --screenshot=C:/pfad/bild.png [--spec=duelist]
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--screenshot="):
			autoplay = true
			shot_path = arg.trim_prefix("--screenshot=").get_basename()
		elif arg.begins_with("--force="):
			force_card = StringName(arg.trim_prefix("--force="))
		elif arg.begins_with("--spec="):
			spec = StringName(arg.trim_prefix("--spec="))
		# Direkter Testlauf (ohne Kampfwelt): Gebiet und Gegner wählen, z. B. --level=1 --foe=0
		elif arg.begins_with("--level=") and not Expedition.active:
			Expedition.set_level(int(arg.trim_prefix("--level=")))
		elif arg.begins_with("--foe=") and not Expedition.active:
			_test_foe = clampi(int(arg.trim_prefix("--foe=")), 0, Expedition.ENEMIES.size() - 1)

	# Über den Kampfübergang gekommen: Kamera schwenkt von hinter dir in die Arena
	var intro := SceneLoader.take_battle_intro() and not autoplay
	if intro:
		_intro_sweep()

	# Kampfwelt: ab dem 2. Kampf stehen Klasse und Zauber schon fest
	if Expedition.in_battle():
		SceneLoader.preload_scene(Expedition.WORLD_SCENE)   # Rückweg ohne Ladebildschirm
		_dress_opponent()
		if Expedition.has_loadout():
			spec = Expedition.spec
			if intro:
				await _wait(INTRO_TIME * 0.8)
			_start_battle(Expedition.loadout)
			return
	else:
		_dress_opponent()

	var classes := ClassScreen.new()
	add_child(classes)
	classes.setup()
	classes.chosen.connect(_show_loadout)
	if autoplay:
		await _wait(0.8)
		await _shot("classes")
		classes.pick(spec)


func _show_loadout(picked: StringName) -> void:
	spec = picked
	var info: Dictionary = SpellLibrary.SPECS[spec]
	var loadout := LoadoutScreen.new()
	add_child(loadout)
	loadout.setup(info["name"], info["pool"], info["default"], "Kampf beginnen", info.get("later", []))
	loadout.confirmed.connect(_start_battle)
	if autoplay:
		await _wait(1.3)
		await _shot("loadout")
		loadout.confirm()


func _start_battle(ids: Array) -> void:
	if force_card and force_card not in ids:
		ids = ids.duplicate()
		ids[1] = force_card
	var foe_def := EnemyLibrary.LEBENSHEXE
	if Expedition.in_battle():
		foe_def = Expedition.enemy_def(Expedition.current)
	elif _test_foe >= 0 or Expedition.level != 0:   # Testlauf mit --level / --foe
		foe_def = Expedition.enemy_def(_direct_foe())
		Expedition.spec = spec
		Expedition.loadout = ids
	var me := SpellLibrary.make_player("Du", spec, 100, ids)
	Gear.apply(me)   # Ausrüstung: mehr Leben, Schaden, Schutz
	battle = Battle.new(me, foe_def)
	hud = BattleHud.new()
	add_child(hud)
	hud.setup(battle)
	hud.card_chosen.connect(_take_turn)
	hud.potion_chosen.connect(_take_turn.bind(null))
	if autoplay:
		_capture_series()
	battle.start_round()
	_timeline_step()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_R and not _leaving:
		get_tree().reload_current_scene()
	# H = zurück (in die Kampfwelt bzw. in den Hub) – vor dem Kampf oder wenn er vorbei ist
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_H:
		if (battle == null or battle.is_over()) and not _leaving:
			_leaving = true
			if Expedition.in_battle():
				Expedition.current = -1
				_leave_to_world()
			else:
				SceneLoader.change_scene("res://aetherhold/scenes/aetherhold.tscn")


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout   # steht still, solange pausiert ist (Tab-Legende)


func _above(node: Node3D, height := 2.0) -> Vector3:
	if node is ModularCharacter:   # Monster sind kleiner/größer als ein Mensch
		height = (node as ModularCharacter).fit_height(height)
	return node.global_position + Vector3.UP * height


# ---------------------------------------------------------------- Ablauf eines Zuges

func _take_turn(card: SpellCard) -> void:
	hud.set_input(false)
	var res := battle.player_act(card)
	await _show_player(res)
	if res["pushed"] > 0 and not battle.is_over():
		SpellVfx.floating_text(self, _above(enemy_node, 3.0), "Zurückgeworfen in der Zeit!", Color(0.75, 0.6, 1.0), 90)
		hud.show_pushed()
		await _wait(0.5)
	_timeline_step()


# ---------------------------------------------------------------- Zeitleiste
# Wer auf der Zeitleiste vorne steht, ist dran: du, einer deiner Verbündeten oder der
# Gegner. Du kannst also mehrmals hintereinander dran sein (schnelle Zauber) oder der
# Gegner (nach langsamen Zaubern). Beschworene Verbündete handeln in eigenen Zügen.
# Ein Gegnerzug: seine Ansage ausführen -> Zugende (Brand, Fallen …) -> neue Ansage.

func _timeline_step() -> void:
	if battle.is_over():
		_finish()
		return
	var next := battle.next_actor()
	hud.next_turn()
	if next["kind"] == &"ally":
		hud.set_input(false)
		await _show_ally_turn(battle.ally_act(next["ally"]))
		_timeline_step()
		return
	if next["kind"] == &"enemy":
		hud.set_input(false)
		await _set_turn(false)
		await _show_enemy(battle.enemy_act())
		if not battle.is_over():
			await _show_end(battle.end_round())
		if not battle.is_over():
			battle.start_round()
			_pulse_circle(battle.intent_view()["color"])
			hud.refresh()
		_timeline_step()
		return
	# erst wenn der Stundenzeiger auf dich zeigt, darfst du handeln
	await _set_turn(true)
	var iv := battle.intent_view()
	if battle.finisher_ready():
		hud.show_message("%s taumelt – setze den Todesstoß!" % battle.enemy.display_name)
	else:
		hud.show_message("Du bist dran  ·  Ansage: %s" % iv["title"])
	hud.set_input(true)
	if autoplay:
		await _wait(0.9)
		var pick := battle.suggest()
		for c in battle.player.skills:
			if c.id == force_card and battle.available(c) and not battle.finisher_ready():
				pick = c
		_take_turn(pick)


func _finish() -> void:
	var won := battle.winner() == battle.player
	(enemy_node if won else player_node).play("Death01", 0.1)
	hud.refresh()
	print("Kampf vorbei nach %d Zügen: %s" % [battle.round_no, "Sieg" if won else "Niederlage"])
	if Expedition.in_battle():
		_finish_expedition(won)
		return
	hud.show_message("Sieg!  (R = neuer Kampf · H = zurück zum Hub)" if won else "Niederlage …  (R = neuer Kampf · H = zurück zum Hub)")


## Kampfwelt: nach einem Sieg geht es von selbst zurück in die Welt (nach dem Boss in den Hub).
func _finish_expedition(won: bool) -> void:
	if not won:
		hud.show_message("Niederlage …  (R = nochmal versuchen · H = zurück in die Welt)")
		return
	var foe_index := Expedition.current
	var boss := Expedition.mark_won()
	_leaving = true
	if boss:
		hud.show_message("%s %s ist besiegt! Zurück zum Hub …" % ["Der" if battle.enemy_def.get("male", false) else "Die", battle.enemy.display_name])
	else:
		hud.show_message("Sieg! Noch %d Wächter – zurück in die Welt …" % Expedition.guards_left() if Expedition.guards_left() > 0 else "Sieg! Jetzt wartet der Boss auf dich …")
	# Beute: manchmal lässt der Gegner etwas fallen (der Boss immer)
	# (Bosse lassen zusätzlich eine Rune fallen)
	var drops := Gear.roll_drops(foe_index)
	for k in drops.size():
		await _wait(1.2 if k == 0 else 0.3)
		var popup := LootPopup.new()
		add_child(popup)
		popup.setup(drops[k])
		if autoplay:
			await _wait(0.6)
			await _shot("loot" if k == 0 else "loot%d" % k)
			popup.stash()
		await popup.done
	if autoplay:
		return
	await _wait(0.8 if not drops.is_empty() else 2.5)
	if boss:
		Expedition.reset()
		SceneLoader.change_scene("res://aetherhold/scenes/aetherhold.tscn")
	else:
		_leave_to_world()


## Zurück in die Kampfwelt – gleiches Gebiet, also ohne Ladebildschirm.
func _leave_to_world() -> void:
	if hud != null:
		hud.visible = false
	SceneLoader.leave_battle(Expedition.WORLD_SCENE)


## Kamera startet über deiner Schulter (wie eben noch in der Welt) und schwenkt
## im Bogen auf die seitliche Kampfansicht.
func _intro_sweep() -> void:
	var end_pos := cam.position
	var end_look := CAM_LOOK
	var start_pos := player_node.position + Vector3(0.9, 2.1, 2.6)
	var start_look := enemy_node.position + Vector3.UP * 1.3
	var bend := Vector3(end_pos.x * 0.85, end_pos.y + 1.4, start_pos.z + 3.0)
	var apply := func(t: float) -> void:
		var a := start_pos.lerp(bend, t)
		var b := bend.lerp(end_pos, t)
		cam.position = a.lerp(b, t)
		cam.look_at(start_look.lerp(end_look, t))
	apply.call(0.0)
	var tw := create_tween()
	tw.tween_method(apply, 0.0, 1.0, INTRO_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


## Gegner eines direkt gestarteten Kampfes: der Boss des Gebiets (Test: --foe=<index>).
func _direct_foe() -> int:
	return _test_foe if _test_foe >= 0 else Expedition.BOSS


## Kampfwelt: der Gegner sieht aus wie in der Welt (Boss etwas größer).
func _dress_opponent() -> void:
	# ohne Expedition (Kampf direkt gestartet) ist der Gegner der Boss
	var info: Dictionary = Expedition.ENEMIES[Expedition.current if Expedition.in_battle() else _direct_foe()]
	var look: Dictionary = info["look"]
	var model: String = look.get("model", "")
	if look["body"] != enemy_node.body or look["outfit"] != enemy_node.outfit or look["hair"] != enemy_node.hair \
			or model != enemy_node.model_path or int(look.get("skin", 0)) != enemy_node.skin \
			or look.get("tint", Color(1, 1, 1, 0)) != enemy_node.tint:
		enemy_node.model_path = model
		enemy_node.skin = look.get("skin", 0)
		enemy_node.tint = look.get("tint", Color(1, 1, 1, 0))
		enemy_node.body = look["body"]
		enemy_node.outfit = look["outfit"]
		enemy_node.hair = look["hair"]
		enemy_node.build()
		enemy_node.play(IDLE)
	enemy_node.scale = Vector3.ONE * float(info["size"])


# ---------------------------------------------------------------- Dein Zauber

func _show_player(res: Dictionary) -> void:
	var card: SpellCard = res["card"]
	print("Z%d Ansage %s | Du: %s -> %s" % [battle.round_no, battle.intent["name"],
		card.title if card else "Trank", res])
	if card == null:
		hud.show_message("Du trinkst den Trank")
		hud.refresh()
		SpellVfx.rise(self, player_node.global_position, Color(0.5, 1.0, 0.5))
		SpellVfx.floating_text(self, _above(player_node), "+%d" % res["heal"], Color(0.4, 1.0, 0.4))
		await _wait(1.3)   # so lange läuft der Trank im HUD leer
		return

	var color := Schools.color(card.school)
	hud.show_message("Du wirkst %s" % card.title)
	hud.present_card(card, true)
	_pulse_circle(color)
	if res["self_dmg"] > 0:
		SpellVfx.floating_text(self, _above(player_node, 2.4), "Blutzoll −%d" % res["self_dmg"], Color(0.9, 0.2, 0.3), 80)
		hud.refresh()
	if res["read"]:
		SpellVfx.floating_text(self, _above(player_node, 2.7), "Richtig gelesen!  +1 %s" % battle.player.stack_name, color.lightened(0.3), 80)
	await player_node.play_once("Spell_Simple_Enter")
	match card.kind:
		K.PARRY:
			SpellVfx.ring(self, player_node.global_position, Color(1.0, 0.85, 0.3), 1)
			SpellVfx.floating_text(self, _above(player_node), "Parade bereit", Color(1.0, 0.85, 0.3), 80)
		K.SHIELD:
			SpellVfx.ring(self, player_node.global_position, Color(0.6, 0.85, 1.0), 3)
			SpellVfx.floating_text(self, _above(player_node), "Schild", Color(0.6, 0.85, 1.0), 80)
		K.HEAL:
			SpellVfx.rise(self, player_node.global_position, Color(0.5, 1.0, 0.5))
			SpellVfx.floating_text(self, _above(player_node), "+%d" % res["heal"], Color(0.4, 1.0, 0.4))
		K.SUMMON:
			SpellVfx.rise(self, player_node.global_position, color)
			SpellVfx.floating_text(self, _above(player_node), "%s erscheint!" % res["summoned"], color.lightened(0.3), 90)
			_sync_allies()
		K.BUFF:
			SpellVfx.ring(self, player_node.global_position, color, 2)
			SpellVfx.floating_text(self, _above(player_node), card.effect, color.lightened(0.3), 90)
			if res["time_stop"]:
				SpellVfx.ring(self, enemy_node.global_position, color, 3)
				SpellVfx.floating_text(self, _above(enemy_node, 2.4), "Die Zeit steht still!", color.lightened(0.3), 100)
			if not res["rally"].is_empty():
				await _wait(0.3)
				await _show_ally_hits(res["rally"])
		_:
			if card.trap:
				SpellVfx.ring(self, enemy_node.global_position, color, 1)
				SpellVfx.floating_text(self, _above(enemy_node), "Falle gelegt", color.lightened(0.3), 80)
			else:
				player_node.play("Spell_Simple_Shoot", 0.1)
				await _wait(0.2)
				if SPELL_SCENES.has(card.id):   # Zauber mit eigener Animation
					await _play_spell_scene(card.id, enemy_node)
				elif card.kind == K.FINISHER:   # Todesstoß: eigene Inszenierung bis zum Einschlag
					# Kinomodus: ganze Anzeige aus, nur der Angriff; danach blendet sie wieder ein
					await hud.cinema(true, 0.3)
					var fx: FinisherFx = await FinisherFx.strike(self, cam, player_node, enemy_node)
					fx.tree_exiting.connect(func() -> void: hud.cinema(false, 0.6))
				else:
					for i in card.hits - 1:   # Kettenblitz & Co.: mehrere Treffer
						_shoot(player_node, enemy_node, color)
						await _wait(0.14)
					await _shoot(player_node, enemy_node, color)
				var text := "−%d" % res["dmg"]
				if res["exploded"]:
					text += "  Explosion!"
				if res["shattered"] > 0:
					text += "  Zersplittert!"
				if res["cursed_out"] > 0:
					text += "  Flüche geerntet!"
				if res["mana_spent"] > 0:
					text += "  Aether ×%d!" % res["mana_spent"]
				if res["gamble"] != "":
					text += "  %s!" % res["gamble"]
				if res["countered"]:
					text += "  Konter!"
				if res["momentum_spent"] > 0:
					text += "  %s ×%d!" % [battle.player.stack_name, res["momentum_spent"]]
				if res["guarded"]:
					text += "  (Deckung)"
				if res["pierced"]:
					text += "  Deckung durchbrochen!"
				var size := 160 if card.kind == K.FINISHER else 120
				# über hohen Effekten (Feuertornado) höher ansetzen, damit die Zahl frei steht
				var height := 2.9 if SPELL_SCENES.has(card.id) else 2.0
				SpellVfx.floating_text(self, _above(enemy_node, height), text, Color(1.0, 0.35, 0.2), size)
				if card.kind == K.FINISHER or res["exploded"]:
					SpellVfx.burst(self, _above(enemy_node, 1.2), color, 90)
				_hit(enemy_node, res["killed"])
				if card.lifesteal > 0.0 and res["heal"] > 0:
					SpellVfx.rise(self, player_node.global_position, color)
					SpellVfx.floating_text(self, _above(player_node), "+%d" % res["heal"], Color(0.4, 1.0, 0.4))
				if res["interrupted"]:
					await _wait(0.35)
					SpellVfx.floating_text(self, _above(enemy_node, 2.5), "Unterbrochen!", Color(0.75, 0.6, 1.0), 100)
				if not res["rally"].is_empty():   # Ultimates der Invoker: alle Verbündeten schlagen mit zu
					await _wait(0.3)
					await _show_ally_hits(res["rally"])
	if res["frozen"]:
		await _wait(0.3)
		SpellVfx.ring(self, enemy_node.global_position, Schools.color(&"eis"), 3)
		SpellVfx.burst(self, _above(enemy_node, 1.2), Schools.color(&"eis"), 60)
		SpellVfx.floating_text(self, _above(enemy_node, 2.6), "Eingefroren!", Schools.color(&"eis"), 110)
	elif not res["applied"].is_empty():
		SpellVfx.floating_text(self, _above(enemy_node, 2.6), "  ".join(res["applied"]), color.lightened(0.3), 70)
	hud.refresh()
	if res["broke"]:
		await _show_break()
	await _wait(0.45)
	await player_node.play_once("Spell_Simple_Exit")
	player_node.play(IDLE)


func _show_break() -> void:
	await _wait(0.3)
	hud.show_message("Haltung gebrochen!")
	SpellVfx.floating_text(self, _above(enemy_node, 2.6), "Haltung gebrochen!", Color(1.0, 0.85, 0.3), 120)
	SpellVfx.ring(self, enemy_node.global_position, Color(1.0, 0.85, 0.3), 2)
	SpellVfx.burst(self, _above(enemy_node, 1.2), Color(1.0, 0.85, 0.3), 50)
	_hit(enemy_node, false)
	await _wait(0.5)


# ---------------------------------------------------------------- Zug des Gegners

func _show_enemy(res: Dictionary) -> void:
	var foe := battle.enemy.display_name
	print("    %s: %s" % [foe, res])
	if res["skipped"] == "stagger":
		hud.show_message("%s taumelt – %s Zug fällt aus" % [foe, "sein" if battle.enemy_def.get("male", false) else "ihr"])
		await _wait(0.9)
		return
	if res["skipped"] == "interrupt":
		hud.show_message("%s wurde unterbrochen" % foe)
		await _wait(0.9)
		return

	var move: Dictionary = res["move"]
	var color := Schools.color(battle.enemy.school)
	hud.show_message("%s wirkt %s" % [foe, move["name"]])
	hud.present_card(battle.move_card(move), false)
	_pulse_circle(color)
	await enemy_node.play_once("Spell_Simple_Enter")
	if res["setup"]:
		SpellVfx.ring(self, enemy_node.global_position, Color(0.7, 0.5, 1.0), 2)
		SpellVfx.floating_text(self, _above(enemy_node), "holt aus …", Color(0.75, 0.6, 1.0), 90)
	elif move["intent"] == I.GUARD:
		SpellVfx.ring(self, enemy_node.global_position, Color(0.8, 0.85, 0.9), 3)
		SpellVfx.floating_text(self, _above(enemy_node), "Deckung", Color(0.85, 0.88, 0.95), 90)
	elif move.has("heal"):
		SpellVfx.rise(self, enemy_node.global_position, Color(0.5, 1.0, 0.5))
		SpellVfx.floating_text(self, _above(enemy_node), "+%d" % res["heal"], Color(0.4, 1.0, 0.4))
	else:
		enemy_node.play("Spell_Simple_Shoot", 0.1)
		await _wait(0.2)
		for i in int(move.get("hits", 1)) - 1:
			_shoot(enemy_node, player_node, color)
			await _wait(0.16)
		await _shoot(enemy_node, player_node, color)
		if res["perfect"]:
			SpellVfx.ring(self, player_node.global_position, Color(1.0, 0.85, 0.3), 2)
			SpellVfx.floating_text(self, _above(player_node), "Perfekte Parade!", Color(1.0, 0.85, 0.3), 100)
		else:
			var text := "−%d" % res["dmg"]
			if res["defense"] == K.PARRY:
				text += "  (Parade)"
			elif res["defense"] == K.SHIELD:
				text += "  (Schild)"
			if res["poisoned"]:
				text += "  Gift!"
			SpellVfx.floating_text(self, _above(player_node), text, Color(1.0, 0.35, 0.25))
			_hit(player_node, res["killed"])
			if res["leech"] > 0:   # Lebensraub: das geraubte Leben steigt beim Gegner auf
				SpellVfx.rise(self, enemy_node.global_position, color)
				SpellVfx.floating_text(self, _above(enemy_node, 2.4), "+%d  Lebensraub" % res["leech"], Color(0.4, 1.0, 0.4), 80)
		if res["absorbed"] > 0:
			SpellVfx.floating_text(self, _above(player_node, 2.6), "+%d Mana" % res["absorbed"], Color(0.5, 0.8, 1.0), 80)
		if res["reflected"] > 0:
			await _wait(0.2)
			await _shoot(player_node, enemy_node, Schools.color(battle.player.school))
			SpellVfx.floating_text(self, _above(enemy_node), "−%d  Zurückgeworfen!" % res["reflected"], Color(1.0, 0.35, 0.2))
			_hit(enemy_node, res["enemy_killed"])
	hud.refresh()
	if res["broke"]:
		await _show_break()
	await _wait(0.45)
	await enemy_node.play_once("Spell_Simple_Exit")
	enemy_node.play(IDLE)


# ---------------------------------------------------------------- Ende des Zuges

func _show_end(res: Dictionary) -> void:
	var busy := false
	if res["trap_dmg"] > 0:
		hud.show_message("%s explodiert!" % res["trap_name"])
		SpellVfx.burst(self, _above(enemy_node, 0.6), Schools.color(battle.player.school), 90)
		SpellVfx.floating_text(self, _above(enemy_node), "Falle!  −%d" % res["trap_dmg"], Color(1.0, 0.45, 0.2))
		_hit(enemy_node, battle.enemy.is_dead())
		hud.refresh()
		await _wait(0.7)
		busy = true
	if res["burn_dmg"] > 0:
		SpellVfx.burst(self, _above(enemy_node, 1.0), Schools.color(&"feuer"), 16)
		SpellVfx.floating_text(self, _above(enemy_node, 2.3), "Brand −%d" % res["burn_dmg"], Color(1.0, 0.55, 0.2), 80)
		busy = true
	if res["curse_dmg"] > 0:
		SpellVfx.burst(self, _above(enemy_node, 1.0), Schools.color(&"fluch"), 16)
		SpellVfx.floating_text(self, _above(enemy_node, 2.0), "Fluch −%d" % res["curse_dmg"], Schools.color(&"fluch"), 80)
		busy = true
	_sync_allies()
	if res["poison_dmg"] > 0:
		SpellVfx.floating_text(self, _above(player_node, 2.3), "Gift −%d" % res["poison_dmg"], Color(0.6, 0.9, 0.3), 80)
		busy = true
	hud.refresh()
	if res["broke"]:
		await _show_break()
	if busy:
		await _wait(0.7)


# ---------------------------------------------------------------- Verbündete (Invoker)

## Dein Gehilfe (höchstens einer) schwebt als leuchtende Kugel über seinem Gehilfenkreis.
## Eine neue Beschwörung ersetzt ihn: alte Kugel zerfällt, neue erscheint.
func _sync_allies() -> void:
	var keys: Array = []
	for a: Dictionary in battle.player.allies:
		keys.append(a["uid"])
		if not _ally_orbs.has(a["uid"]):
			var orb := SpellVfx.orb(self, a["color"])
			_ally_orbs[a["uid"]] = orb
			orb.global_position = _minion_pos()
			SpellVfx.burst(self, orb.global_position, a["color"], 30)
	for key: int in _ally_orbs.keys():
		if key not in keys:
			var orb: Node3D = _ally_orbs[key]
			SpellVfx.burst(self, orb.global_position, Color(0.8, 0.8, 0.8), 20)
			orb.queue_free()
			_ally_orbs.erase(key)
	if _turn_circles:
		_turn_circles.set_minion(true, not keys.is_empty())


## Wo dein Gehilfe schwebt: über deinem Gehilfenkreis.
func _minion_pos() -> Vector3:
	if _turn_circles:
		return _turn_circles.minion_spot(true) + Vector3(0, player_node.global_position.y + 0.45, 0)
	return player_node.global_position + ALLY_SPOTS[0]


func _show_ally_hits(hits: Array) -> void:
	hud.show_message("Deine Verbündeten greifen an")
	for h: Dictionary in hits:
		var from := player_node.global_position + Vector3.UP * 1.2
		if _ally_orbs.has(h["uid"]):
			from = (_ally_orbs[h["uid"]] as Node3D).global_position
		await SpellVfx.projectile(self, from, _above(enemy_node, 1.2), h["color"], 0.35).finished
		SpellVfx.floating_text(self, _above(enemy_node, 2.0 + randf() * 0.4), "%s −%d" % [h["name"], h["dmg"]], h["color"], 85)
		_hit(enemy_node, battle.enemy.is_dead())
		hud.refresh()
		if h["broke"]:
			await _show_break()
		await _wait(0.12)


## Ein Verbündeter ist auf der Zeitleiste dran: seine Kugel leuchtet auf, steigt kurz
## an und schießt auf den Gegner (Schutz-Verbündete halten Wache). Der Zeiger im
## Kampfkreis bleibt auf deiner Seite – dein Verbündeter handelt für dich.
func _show_ally_turn(res: Dictionary) -> void:
	await _set_turn(true)
	var col: Color = res["color"]
	var orb: Node3D = _ally_orbs.get(res["uid"])
	var from := player_node.global_position + Vector3.UP * 1.2
	if is_instance_valid(orb):
		from = orb.global_position
		var tw := orb.create_tween()
		tw.tween_property(orb, "scale", Vector3.ONE * 1.6, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(orb, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_SINE)
	SpellVfx.ring(self, Vector3(from.x, player_node.global_position.y, from.z), col, 1)
	_pulse_circle(col)
	if _turn_circles:
		_turn_circles.flash_minion(true)
	if res["attacked"]:
		hud.show_message("%s greift an" % res["name"])
		await _wait(0.3)
		SpellVfx.burst(self, from, col, 18)
		await SpellVfx.projectile(self, from, _above(enemy_node, 1.2), col, 0.4).finished
		SpellVfx.floating_text(self, _above(enemy_node, 2.0 + randf() * 0.4), "%s −%d" % [res["name"], res["dmg"]], col.lightened(0.2), 95)
		_hit(enemy_node, res["killed"])
		hud.refresh()
		if res["broke"]:
			await _show_break()
	else:
		hud.show_message("%s hält Wache" % res["name"])
		SpellVfx.ring(self, player_node.global_position, col, 2)
		SpellVfx.floating_text(self, _above(player_node, 2.4), "%s schützt dich  −%d %%" % [res["name"], roundi(res["guard"] * 100.0)], col.lightened(0.3), 80)
		await _wait(0.5)
	if res["expired"]:
		await _wait(0.25)
		SpellVfx.floating_text(self, from + Vector3.UP * 0.6, "%s verschwindet" % res["name"], Color(0.85, 0.85, 0.85), 70)
	_sync_allies()
	hud.refresh()
	await _wait(0.55)


# ---------------------------------------------------------------- Bausteine

func _shoot(from_node: ModularCharacter, to_node: ModularCharacter, color: Color) -> void:
	var from := _above(from_node, 1.35) + from_node.global_basis.z * 0.7
	await SpellVfx.projectile(self, from, _above(to_node, 1.2), color).finished


func _play_spell_scene(id: StringName, target: ModularCharacter) -> void:
	var vfx: Node3D = SPELL_SCENES[id].instantiate()
	add_child(vfx)
	vfx.global_position = target.global_position
	vfx.play(0.8)
	await _wait(1.0)   # Schaden zeigt sich, während der Effekt noch läuft


func _hit(node: ModularCharacter, killed: bool) -> void:
	if killed:
		node.play("Death01", 0.1)
		return
	await node.play_once("Hit_Chest", 0.05)
	if not battle.is_over():
		node.play(IDLE)


## Zug-Anzeige: der Stundenzeiger der Uhr dreht sich zu dem, der dran ist.
## Gehandelt wird erst, wenn er angekommen ist (darum mit await aufrufen).
func _set_turn(player_turn: bool) -> void:
	if _turn_circles:
		_turn_circles.set_turn(player_turn)
		await _turn_circles.wait_hand()


## Grundfarbe des Kampfkreises für Effekte (der Kreis selbst ist Gold, Elfenbein
## und Weinrot, siehe battle_circle.gdshader).
const CIRCLE_COLOR := Color(1.0, 0.74, 0.28)

## Kampfkreis kurz aufleuchten lassen. Seine Farbe bleibt immer gleich (CIRCLE_COLOR).
func _pulse_circle(_color: Color = CIRCLE_COLOR) -> void:
	var mat := circle.get_active_material(0) as ShaderMaterial
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void: mat.set_shader_parameter("pulse", v), 0.0, 1.0, 0.15)
	tw.tween_method(func(v: float) -> void: mat.set_shader_parameter("pulse", v), 1.0, 0.0, 1.0)


# ---------------------------------------------------------------- Testhilfen

func _shot(suffix: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s.png" % [shot_path, suffix])


func _capture_series() -> void:
	# Spielt den Kampf automatisch und speichert Bilder: pfad_0.png, pfad_1.png, …
	for i in 24:
		await _wait(1.6)
		await _shot(str(i))
	while not battle.is_over() and battle.round_no < 60:
		await _wait(0.5)
	await _wait(2.5)
	await _shot("end")
	get_tree().quit()
