class_name Battle
extends RefCounted
## Regeln des Duells – ohne Grafik, damit die Logik testbar bleibt.
##
## Prinzip: Lesen -> Antworten -> Brechen -> Todesstoß.
## Ein Zug: start_round() (Gegner sagt seinen Zug an) -> player_act() ->
## enemy_act() -> end_round(). Erst wirkt der Spieler, dann der Gegner.
## Ist die Haltung des Gegners gebrochen, fällt sein Zug aus, und im
## nächsten Zug taumelt er: der Spieler bekommt den Todesstoß.

const I := EnemyLibrary.Intent
const K := SpellCard.Kind

const MAX_MANA := 6
const START_MANA := 3
const POSTURE_MAX := 100.0
const POSTURE_DECAY := 10.0     ## pro Zug ohne Druck
const POTION_HEAL := 35
const BURN_TURNS := 3
const BURN_DMG := 3
const BURN_POSTURE := 1.5       ## brennende Gegner verlieren schneller Haltung
const GUARD_BLOCK := 0.5
const GUARD_POSTURE := 2.0      ## Treffer auf Deckung füllen die Haltung doppelt
const COUNTER_BONUS := 1.5
const SHIELD_BLOCK := 0.75
const INTERRUPT_POSTURE := 35.0
const TRAP_DMG := 20
const TRAP_POSTURE := 22.0
const PHASE2_BONUS := 1.15
const POISON_DMG := 3
const POISON_TURNS := 2
const MAX_MOMENTUM := 5

var player: Combatant
var enemy: Combatant
var enemy_def: Dictionary
var intent := {}            ## angesagter Zug dieses Zuges
var round_no := 0
var trap_timer := 0         ## 0 = keine Falle
var finisher: SpellCard
var rng := RandomNumberGenerator.new()

var _queued := {}           ## erzwungener nächster Zug (nach Setup)
var _last_id: StringName
var _defense_card: SpellCard
var _defense := -1          ## K.PARRY / K.SHIELD in diesem Zug
var _interrupted := false
var _pressure := false      ## wurde in diesem Zug Haltung aufgebaut?
var _broke_now := false


func _init(p: Combatant, def: Dictionary, rng_seed := 0) -> void:
	player = p
	player.mana = START_MANA
	enemy_def = def
	enemy = Combatant.new()
	enemy.display_name = def["name"]
	enemy.school = def["school"]
	enemy.subtitle = "Schule: " + Schools.title(enemy.school)
	enemy.portrait = def.get("portrait", &"")
	enemy.max_hp = def["hp"]
	enemy.hp = def["hp"]
	finisher = SpellLibrary.make_card(&"todesstoss")
	finisher.school = player.school
	if rng_seed != 0:
		rng.seed = rng_seed
	else:
		rng.randomize()


func is_over() -> bool:
	return player.is_dead() or enemy.is_dead()


func winner() -> Combatant:
	if enemy.is_dead():
		return player
	return enemy if player.is_dead() else null


## Aktive Verteidigung des Spielers in diesem Zug (K.PARRY / K.SHIELD), sonst -1.
func defense_kind() -> int:
	return _defense


func phase() -> int:
	return 2 if enemy.hp * 2 <= enemy.max_hp else 1


func move_damage(move: Dictionary) -> int:
	return roundi(move.get("dmg", 0) * (PHASE2_BONUS if phase() == 2 else 1.0))


func finisher_ready() -> bool:
	return intent.get("intent", -1) == I.STAGGER


## Zauber, die der Spieler in diesem Zug sieht.
func skills_now() -> Array[SpellCard]:
	var list := player.skills.duplicate()
	if finisher_ready():
		list.append(finisher)
	return list


func available(card: SpellCard) -> bool:
	if card.kind == K.FINISHER and not finisher_ready():
		return false
	return card.cost <= player.mana


# ---------------------------------------------------------------- 1 · Ansage

func start_round() -> void:
	round_no += 1
	_defense = -1
	_defense_card = null
	_interrupted = false
	_pressure = false
	_broke_now = false
	if enemy.staggered:
		intent = {"id": &"stagger", "name": "Taumelt", "intent": I.STAGGER}
	elif not _queued.is_empty():
		intent = _queued
		_queued = {}
	else:
		intent = _pick_move()


func _pick_move() -> Dictionary:
	var total := 0.0
	var pool: Array[Dictionary] = []
	for m: Dictionary in enemy_def["moves"]:
		if m["id"] == _last_id:
			continue
		if m.has("heal") and enemy.hp > enemy.max_hp * 0.8:
			continue
		pool.append(m)
		total += m["weight"]
	var roll := rng.randf() * total
	var pick := pool[0]
	for m in pool:
		roll -= m["weight"]
		if roll <= 0.0:
			pick = m
			break
	_last_id = pick["id"]
	if pick["intent"] == I.FEINT:
		pick = pick.duplicate()
		var opts: Array = pick["options"]
		pick["actual"] = EnemyLibrary.find_move(enemy_def, opts[rng.randi() % opts.size()])
	return pick


# ---------------------------------------------------------------- 2 · Antwort

## card == null bedeutet: Trank trinken.
func player_act(card: SpellCard) -> Dictionary:
	var res := {"card": card, "dmg": 0, "heal": 0, "exploded": false, "interrupted": false,
		"countered": false, "guarded": false, "momentum_spent": 0, "broke": false, "killed": false}
	if card == null:
		var heal := mini(POTION_HEAL, player.max_hp - player.hp)
		player.hp += heal
		player.potions -= 1
		res["heal"] = heal
		return res
	player.mana = clampi(player.mana - card.cost + card.mana_gain, 0, MAX_MANA)
	match card.kind:
		K.PARRY, K.SHIELD:
			_defense = card.kind
			_defense_card = card
			if card.kind == K.SHIELD:
				_gain_momentum(card.momentum_gain)
		K.HEAL:
			var heal := mini(card.power, player.max_hp - player.hp)
			player.hp += heal
			res["heal"] = heal
		_:
			if card.trap:
				trap_timer = 2
			var dmg := float(card.power)
			var post := card.posture
			if card.bonus_burning > 0 and enemy.burn > 0:
				dmg += card.bonus_burning
				post += card.bonus_posture
				enemy.burn = 0
				res["exploded"] = true
			if card.kind == K.INTERRUPT and intent["intent"] == I.SETUP:
				_interrupted = true
				post += INTERRUPT_POSTURE
				player.mana = mini(player.mana + 1, MAX_MANA)
				res["interrupted"] = true
			if card.bonus_momentum > 0 and player.momentum > 0:
				dmg += card.bonus_momentum * player.momentum
				post += card.bonus_momentum_posture * player.momentum
				res["momentum_spent"] = player.momentum
				player.momentum = 0
			if card.bonus_counter > 0 and player.counter_ready:
				dmg += card.bonus_counter
			_gain_momentum(card.momentum_gain)
			if player.counter_ready and dmg > 0.0:
				dmg *= COUNTER_BONUS
				player.counter_ready = false
				res["countered"] = true
			if enemy.burn > 0:
				post *= BURN_POSTURE
			if intent["intent"] == I.GUARD:
				dmg *= 1.0 - GUARD_BLOCK
				post *= GUARD_POSTURE
				res["guarded"] = true
			enemy.hp = maxi(enemy.hp - roundi(dmg), 0)
			res["dmg"] = roundi(dmg)
			res["broke"] = _add_posture(post)
			if card.ignite:
				enemy.burn = BURN_TURNS
	res["killed"] = enemy.is_dead()
	return res


func _gain_momentum(amount: int) -> void:
	player.momentum = mini(player.momentum + amount, MAX_MOMENTUM)


func _add_posture(amount: float) -> bool:
	if amount <= 0.0 or enemy.staggered:
		return false
	_pressure = true
	enemy.posture = minf(enemy.posture + amount, POSTURE_MAX)
	if enemy.posture >= POSTURE_MAX:
		enemy.staggered = true
		_broke_now = true
		return true
	return false


# ---------------------------------------------------------------- 3 · Ausführung

func enemy_act() -> Dictionary:
	var res := {"move": intent, "skipped": "", "dmg": 0, "heal": 0, "defense": _defense,
		"perfect": false, "setup": false, "poisoned": false, "broke": false, "killed": false}
	if enemy.staggered:
		res["skipped"] = "stagger"
		return res
	if _interrupted:
		res["skipped"] = "interrupt"
		return res
	var move := intent
	if move["intent"] == I.FEINT:
		move = move["actual"]
		res["move"] = move
	var kind: int = move["intent"]
	if kind == I.SETUP:
		_queued = move["then"]
		res["setup"] = true
	elif kind == I.GUARD:
		pass
	elif move.has("heal"):
		var heal := mini(move["heal"], enemy.max_hp - enemy.hp)
		enemy.hp += heal
		res["heal"] = heal
	else:
		var per := move_damage(move)
		var hits: int = move.get("hits", 1)
		var total := float(per * hits)
		if _defense == K.PARRY:
			var parried := true
			if hits > 1:
				total -= per
				res["broke"] = _add_posture(8.0)
			elif kind == I.QUICK:   # perfekte Parade
				total = 0.0
				player.mana = mini(player.mana + 1, MAX_MANA)
				player.counter_ready = true
				res["perfect"] = true
				res["broke"] = _add_posture(20.0)
			elif kind == I.NORMAL:
				total *= _defense_card.parry_normal
				res["broke"] = _add_posture(12.0)
			else:                   # Heavy: Parieren reicht meist nicht
				total *= _defense_card.parry_heavy
				parried = _defense_card.parry_heavy <= 0.5
			if parried:
				_gain_momentum(_defense_card.momentum_gain)
		elif _defense == K.SHIELD:
			total *= 1.0 - SHIELD_BLOCK
			res["broke"] = _add_posture(6.0)
		var dmg := roundi(total)
		player.hp = maxi(player.hp - dmg, 0)
		res["dmg"] = dmg
		if phase() == 2 and dmg > 0:
			player.poison = POISON_TURNS
			res["poisoned"] = true
	res["killed"] = player.is_dead()
	return res


# ---------------------------------------------------------------- 4 · Haltung prüfen

func end_round() -> Dictionary:
	var res := {"trap_dmg": 0, "burn_dmg": 0, "poison_dmg": 0, "broke": false, "recovered": false}
	if trap_timer > 0:
		trap_timer -= 1
		if trap_timer == 0:
			enemy.hp = maxi(enemy.hp - TRAP_DMG, 0)
			res["trap_dmg"] = TRAP_DMG
			res["broke"] = _add_posture(TRAP_POSTURE * (BURN_POSTURE if enemy.burn > 0 else 1.0))
	if enemy.burn > 0 and not enemy.is_dead():
		enemy.hp = maxi(enemy.hp - BURN_DMG, 0)
		enemy.burn -= 1
		res["burn_dmg"] = BURN_DMG
	if player.poison > 0 and not player.is_dead():
		player.hp = maxi(player.hp - POISON_DMG, 0)
		player.poison -= 1
		res["poison_dmg"] = POISON_DMG
	if enemy.staggered and not _broke_now:
		enemy.staggered = false   # Taumel-Zug ist vorbei
		enemy.posture = 0.0
		res["recovered"] = true
	elif not _pressure and not enemy.staggered:
		enemy.posture = maxf(enemy.posture - POSTURE_DECAY, 0.0)
	return res


# ---------------------------------------------------------------- Hilfen

## Der Zug des Gegners als Karte (für die Anzeige).
func move_card(move: Dictionary) -> SpellCard:
	var c := SpellCard.new()
	c.id = move.get("art", move["id"])
	c.title = move["name"]
	c.school = enemy.school
	c.cost = -1
	c.text = EnemyLibrary.INTENTS[move["intent"]]["meaning"]
	match move["intent"]:
		I.GUARD:
			c.kind = K.SHIELD
			c.kind_label = "Deckung"
			c.effect = "Halber Schaden"
		I.SETUP:
			c.kind = K.PARRY
			c.kind_label = "Vorbereitung"
			c.effect = "Holt aus"
		I.STAGGER:
			c.kind = K.PARRY
			c.kind_label = "Taumelt"
			c.effect = "Zug fällt aus"
		I.FEINT:
			var nums: PackedStringArray = []
			for id: StringName in move["options"]:
				nums.append(str(move_damage(EnemyLibrary.find_move(enemy_def, id))))
			c.effect = "%s Schaden" % " oder ".join(nums)
		_:
			if move.has("heal"):
				c.kind = K.HEAL
				c.effect = "+%d Leben" % move["heal"]
			elif move.get("hits", 1) > 1:
				c.effect = "%d × %d Schaden" % [move["hits"], move_damage(move)]
			else:
				c.effect = "%d Schaden" % move_damage(move)
	return c


## Kurzbeschreibung der Ansage für die Anzeige: {title, color, line, hint}
func intent_view() -> Dictionary:
	if intent.is_empty():
		return {}
	var kind: int = intent["intent"]
	var info: Dictionary = EnemyLibrary.INTENTS[kind]
	var line: String = intent["name"]
	var hint: String = intent.get("hint", info["answer"])
	match kind:
		I.FEINT:
			var parts: PackedStringArray = []
			for id: StringName in intent["options"]:
				var m := EnemyLibrary.find_move(enemy_def, id)
				parts.append("%s (%d)" % [m["name"], move_damage(m)])
			line = " oder ".join(parts)
		I.STAGGER:
			line = "Ihr Zug fällt aus"
			hint = "Jetzt den Todesstoß setzen!"
		I.SETUP, I.GUARD:
			pass
		_:
			if intent.has("heal"):
				line += "  ·  +%d Leben" % intent["heal"]
			elif intent.get("hits", 1) > 1:
				line += "  ·  %d × %d Schaden" % [intent["hits"], move_damage(intent)]
			else:
				line += "  ·  %d Schaden" % move_damage(intent)
	return {"title": info["name"], "color": info["color"], "line": line, "hint": hint}


func _skill(kind: int) -> SpellCard:
	for c in player.skills:
		if c.kind == kind and available(c):
			return c
	return null


func _best_attack() -> SpellCard:
	var best: SpellCard = null
	var best_score := -1.0
	for c in player.skills:
		if c.kind != K.DAMAGE or not available(c):
			continue
		var score := c.power + c.posture * 0.5 + (10.0 if c.trap and trap_timer == 0 else 0.0)
		if c.bonus_burning > 0 and enemy.burn > 0:
			score += c.bonus_burning + c.bonus_posture
		score += (c.bonus_momentum + c.bonus_momentum_posture * 0.5) * player.momentum
		if c.bonus_momentum > 0 and player.momentum < 2:
			score -= 8.0
		if c.bonus_counter > 0 and player.counter_ready:
			score += c.bonus_counter * 1.5
		score += c.momentum_gain * 3.0
		if c.ignite and enemy.burn > 0:
			score -= 4.0
		score -= c.cost * 2.0
		if score > best_score:
			best = c
			best_score = score
	return best


## Vernünftige Antwort auf die Ansage (für Tests und automatisches Spielen).
## null = Trank.
func suggest() -> SpellCard:
	if finisher_ready():
		return finisher
	var kind: int = intent["intent"]
	var incoming := move_damage(intent) * int(intent.get("hits", 1))
	if kind == I.FEINT:
		incoming = move_damage(EnemyLibrary.find_move(enemy_def, intent["options"][-1]))
	if player.potions > 0 and player.hp <= 40 and incoming < player.hp and kind != I.HEAVY:
		return null
	var pick: SpellCard = null
	match kind:
		I.QUICK:
			pick = _skill(K.PARRY)
		I.HEAVY, I.FEINT:
			pick = _skill(K.SHIELD)
			if pick == null:
				pick = _skill(K.PARRY)
		I.SPECIAL:
			if not intent.has("heal"):
				pick = _skill(K.SHIELD)
		I.SETUP:
			pick = _skill(K.INTERRUPT)
		I.NORMAL:
			if player.hp <= 35:
				pick = _skill(K.PARRY)
	if pick == null:
		pick = _best_attack()
	if pick == null:
		pick = _skill(K.PARRY)
	return pick if pick else player.skills[0]
