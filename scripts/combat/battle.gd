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

const MAX_MANA := 5            ## Mana nach Honkai-Vorbild: Basis lädt, Skills verbrauchen
const START_MANA := 3
const ENERGY_MAX := 100         ## Energie für die Ultimate
const ENERGY_PER_CARD := 20     ## jede gespielte Karte lädt Energie (Ultimate nach 5 Zügen)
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
const FROST_MAX := 3            ## so viele Stapel frieren den Gegner ein
const FROST_SLOW := 0.1         ## je Frost-Stapel macht der Gegner 10 % weniger Schaden
const CURSE_DMG := 2            ## Schaden je Fluch-Stapel am Zugende
const CURSE_MAX := 4
const WEAK_MULT := 0.7
const MARK_POSTURE := 1.5
const MAX_ALLIES := 3
# Zeitleiste (Kampfsystem "Alternative 4"): wer die kleinste Zeit hat, ist dran.
const TEMPO_FAST := 50          ## Schnelle Zauber: du bist bald wieder dran
const TEMPO_NORMAL := 100
const TEMPO_SLOW := 150         ## Starke Zauber schieben dich nach hinten
const ENEMY_TEMPO := 95        ## der Gegner braucht immer gleich lang
const TIME_PUSH := 100          ## Zeitstoß / Einfrieren: der Gegner rutscht einen Zug nach hinten

var player: Combatant
var enemy: Combatant
var enemy_def: Dictionary
var intent := {}            ## angesagter Zug dieses Zuges
var round_no := 0
var trap_timer := 0         ## 0 = keine Falle
var trap_name := ""
var finisher: SpellCard
var ultimate: SpellCard     ## feste Ultimate der Spezialisierung (null: keine)
var energy := 0             ## 0..ENERGY_MAX, voll = Ultimate bereit
var rng := RandomNumberGenerator.new()

var _queued := {}           ## erzwungener nächster Zug (nach Setup)
var _last_id: StringName
var _defense_card: SpellCard
var _defense := -1          ## K.PARRY / K.SHIELD in diesem Zug
var _interrupted := false
var _pressure := false      ## wurde in diesem Zug Haltung aufgebaut?
var _broke_now := false
var _extra_used := false    ## Schnellzauber in diesem Zug schon genutzt
var _skip := ""             ## "frozen" / "time": Gegnerzug fällt aus
var _last_taken := 0        ## Schaden aus dem letzten Gegnerzug (Zeitumkehr)
var _last_attack := 0       ## Schaden deines letzten Angriffs (Echo)
# Vorbereitungen des Spielers (Setup-/Buff-Zauber, Werte kommen als Karten-Meta aus SpellLibrary)
var empower := 0            ## Zusatzschaden für deinen nächsten Angriff
var mana_next := 0          ## Mana zu Beginn des nächsten Zuges
var mana_regen := 0         ## Züge mit +1 Mana zu Zugbeginn
var regen := 0              ## Heilung am Zugende …
var regen_turns := 0        ## … für so viele Züge
var round_mana_gain := 0    ## so viel Mana kam zu Beginn dieses Zuges dazu (Anzeige)
# Zeitleiste (nur wenn timeline = true; sonst klassischer Ablauf, unverändert)
var timeline := false
var time_player := 0        ## wann du wieder dran bist
var time_enemy := 50        ## wann der Gegner wieder dran ist (startet einen halben Zug später)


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
	if player.has_meta(&"ultimate"):
		ultimate = SpellLibrary.make_card(player.get_meta(&"ultimate"))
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
	return roundi(move.get("dmg", 0) * (PHASE2_BONUS if phase() == 2 else 1.0) * enemy_damage_mult())


## Frost und Schwäche verringern den Schaden des Gegners.
func enemy_damage_mult() -> float:
	var m := 1.0 - FROST_SLOW * enemy.frost
	if enemy.weak > 0:
		m *= WEAK_MULT
	return m


## Ist die Finte dieses Zuges durchschaut (Oracle)?
func feint_revealed() -> bool:
	return intent.get("intent", -1) == I.FEINT and player.foresight > 0


func finisher_ready() -> bool:
	return intent.get("intent", -1) == I.STAGGER


## Zauber, die der Spieler in diesem Zug sieht.
func skills_now() -> Array[SpellCard]:
	var list := player.skills.duplicate()
	if ultimate:
		list.append(ultimate)
	if finisher_ready():
		list.append(finisher)
	return list


func available(card: SpellCard) -> bool:
	if card.kind == K.FINISHER and not finisher_ready():
		return false
	if card.hp_cost > 0 and player.hp <= card.hp_cost:
		return false
	if card == ultimate:
		return energy >= ENERGY_MAX
	return card.cost <= player.mana


func ultimate_ready() -> bool:
	return ultimate != null and energy >= ENERGY_MAX


# ---------------------------------------------------------------- 1 · Ansage

func start_round() -> void:
	round_no += 1
	_defense = -1
	_defense_card = null
	_interrupted = false
	_pressure = false
	_broke_now = false
	_extra_used = false
	_skip = ""
	round_mana_gain = mana_next + (1 if mana_regen > 0 else 0)
	if round_mana_gain > 0:
		player.mana = mini(player.mana + round_mana_gain, MAX_MANA)
	mana_next = 0
	mana_regen = maxi(mana_regen - 1, 0)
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
		if enemy.silence > 0 and m["intent"] in [I.SETUP, I.SPECIAL]:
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
## res["again"] == true: Schnellzauber, der Spieler ist noch einmal dran
## (dann kein enemy_act dazwischen, sondern noch ein player_act).
func player_act(card: SpellCard) -> Dictionary:
	var res := {"card": card, "dmg": 0, "heal": 0, "exploded": false, "interrupted": false,
		"countered": false, "guarded": false, "momentum_spent": 0, "broke": false, "killed": false,
		"again": false, "self_dmg": 0, "frozen": false, "shattered": 0, "cursed_out": 0,
		"mana_spent": 0, "gamble": "", "pierced": false, "summoned": "", "rally": [],
		"time_stop": false, "pushed": 0, "read": false, "applied": PackedStringArray(), "empowered": 0,
		"ultimate": false}
	if card == null:
		var heal := mini(POTION_HEAL, player.max_hp - player.hp)
		player.hp += heal
		player.potions -= 1
		res["heal"] = heal
		return res
	player.mana = clampi(player.mana - card.cost + card.mana_gain, 0, MAX_MANA)
	if card == ultimate:
		energy = 0
		res["ultimate"] = true
	elif card.kind != K.FINISHER:
		energy = mini(energy + ENERGY_PER_CARD, ENERGY_MAX)
	if card.hp_cost > 0:
		player.hp = maxi(player.hp - card.hp_cost, 1)
		res["self_dmg"] = card.hp_cost
	_apply_setup(card)
	if card.read_gain > 0 and _read_correct(card):
		_gain_momentum(card.read_gain)
		res["read"] = true
	match card.kind:
		K.PARRY, K.SHIELD:
			_defense = card.kind
			_defense_card = card
			if card.kind == K.SHIELD:
				_gain_momentum(card.momentum_gain)
				_apply_effects(card, res)
		K.HEAL:
			var amount := maxi(card.power, _last_taken) if card.rewind else card.power
			var heal := mini(amount, player.max_hp - player.hp)
			player.hp += heal
			res["heal"] = heal
		K.BUFF, K.SUMMON:
			_gain_momentum(card.momentum_gain)
			if card.summon:
				res["summoned"] = _summon(card.summon)
			if card.ally_buff > 0:
				player.ally_bonus += card.ally_buff
			if card.rally:
				res["rally"] = _allies_attack(false)
			if card.foresight > 0:
				player.foresight = maxi(player.foresight, card.foresight)
			if card.stop_time and not enemy.staggered:
				if timeline:
					res["pushed"] = _push_enemy()
				else:
					_skip = "time"
				res["time_stop"] = true
			if card.ignite:
				enemy.burn = BURN_TURNS
			_apply_effects(card, res)
		_:
			if card.trap:
				trap_timer = 2
				trap_name = card.title
			var dmg := float(card.power * card.hits)
			var post := card.posture * card.hits
			if empower > 0 and card.kind != K.FINISHER and not card.trap:
				dmg += empower
				post += empower * 0.5
				res["empowered"] = empower
				empower = 0
			if card.echo:
				dmg = maxf(dmg, _last_attack)
			if card.bonus_burning > 0 and enemy.burn > 0:
				dmg += card.bonus_burning
				post += card.bonus_posture
				enemy.burn = 0
				res["exploded"] = true
			if card.kind == K.INTERRUPT and (intent["intent"] == I.SETUP
					or (card.dispel and intent["intent"] == I.SPECIAL)):
				_interrupted = true
				post += INTERRUPT_POSTURE
				res["interrupted"] = true
			if card.bonus_frost > 0 and enemy.frost > 0:
				dmg += card.bonus_frost * enemy.frost
				post += card.bonus_frost_posture * enemy.frost
				res["shattered"] = enemy.frost
				enemy.frost = 0
			if card.bonus_curse > 0 and enemy.curse > 0:
				dmg += card.bonus_curse * enemy.curse
				res["cursed_out"] = enemy.curse
				enemy.curse = 0
			if card.bonus_vs_magic > 0 and intent["intent"] in [I.SETUP, I.SPECIAL]:
				dmg += card.bonus_vs_magic
			if card.bonus_mana > 0 and player.mana > 0:
				dmg += card.bonus_mana * player.mana
				post += card.bonus_mana_posture * player.mana
				res["mana_spent"] = player.mana
				player.mana = 0
			if card.bonus_per_ally > 0:
				dmg += card.bonus_per_ally * player.allies.size()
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
			if card.gamble:
				var lucky := rng.randf() < 0.5
				dmg *= 2.0 if lucky else 0.5
				res["gamble"] = "Volltreffer" if lucky else "Fehlschlag"
			if player.dmg_bonus > 0.0:   # Ausrüstung (Stab & Co.)
				dmg *= 1.0 + player.dmg_bonus
			if enemy.burn > 0:
				post *= BURN_POSTURE
			if enemy.mark > 0:
				post *= MARK_POSTURE
			if intent["intent"] == I.GUARD:
				if card.pierce or card.dispel:
					res["pierced"] = true
				else:
					dmg *= 1.0 - GUARD_BLOCK
					res["guarded"] = true
				post *= GUARD_POSTURE
			enemy.hp = maxi(enemy.hp - roundi(dmg), 0)
			res["dmg"] = roundi(dmg)
			if card.kind != K.FINISHER:
				_last_attack = roundi(dmg)
			if card.lifesteal > 0.0 and dmg > 0.0:
				var heal := mini(roundi(dmg * card.lifesteal), player.max_hp - player.hp)
				player.hp += heal
				res["heal"] = heal
			res["broke"] = _add_posture(post)
			if card.ignite:
				enemy.burn = BURN_TURNS
			if card.rally:   # Ultimates der Invoker: alle Verbündeten schlagen mit zu
				res["rally"] = _allies_attack(false)
			if card.stop_time and not enemy.staggered and not enemy.is_dead():
				if timeline:
					res["pushed"] = _push_enemy()
				else:
					_skip = "time"
				res["time_stop"] = true
			_apply_effects(card, res)
	if timeline:   # kein "noch einmal dran" – Schnelligkeit regelt die Zeitleiste
		time_player += tempo(card)
	elif card.extra_action and not _extra_used and not enemy.is_dead():
		_extra_used = true
		res["again"] = true
	res["killed"] = enemy.is_dead()
	return res


# ---------------------------------------------------------------- Zeitleiste

## Wie lange dich dieser Zauber kostet, bis du wieder dran bist (null = Trank).
## Schnell: Schnellzauber und Unterbrechen · Langsam: 3+ Mana und Todesstoß · sonst normal.
static func tempo(card: SpellCard) -> int:
	if card == null:
		return TEMPO_NORMAL
	if card.extra_action or card.kind == K.INTERRUPT:
		return TEMPO_FAST
	if card.cost >= 3 or card.kind == K.FINISHER:
		return TEMPO_SLOW
	return TEMPO_NORMAL


static func tempo_name(card: SpellCard) -> String:
	match tempo(card):
		TEMPO_FAST: return "Schnell"
		TEMPO_SLOW: return "Langsam"
	return "Normal"


## Bist du als Nächstes dran? (Gleichstand: du zuerst)
func player_turn_next() -> bool:
	return time_player <= time_enemy


func _push_enemy() -> int:
	time_enemy += TIME_PUSH
	return TIME_PUSH


## Die nächsten n Züge als Liste {"player": bool, "pushed": bool}.
## Mit card: so sähe es aus, wenn du jetzt diesen Zauber wirkst (Vorschau beim Überfahren).
## Danach wird für dich "normal" angenommen.
func turn_order(n: int, card: SpellCard = null, with_card := false) -> Array:
	var tp := time_player
	var te := time_enemy
	var pushed := false
	var list: Array = []
	if with_card:
		list.append({"player": true, "pushed": false})
		tp += tempo(card)
		if card and not enemy.staggered and (card.stop_time
				or (card.frost > 0 and enemy.frost + card.frost >= FROST_MAX)):
			te += TIME_PUSH
			pushed = true
	while list.size() < n:
		if tp <= te:
			list.append({"player": true, "pushed": false})
			tp += TEMPO_NORMAL
		else:
			list.append({"player": false, "pushed": pushed})
			pushed = false
			te += ENEMY_TEMPO
	return list


## Vorbereitungen aus der Karte (Meta-Werte, siehe SpellLibrary.make_card):
## empower, mana_next, mana_regen, regen + regen_turns, ally_extend.
func _apply_setup(card: SpellCard) -> void:
	empower += card.get_meta(&"empower", 0)
	mana_next += card.get_meta(&"mana_next", 0)
	mana_regen = maxi(mana_regen, card.get_meta(&"mana_regen", 0))
	if card.has_meta(&"regen"):
		regen = card.get_meta(&"regen")
		regen_turns = card.get_meta(&"regen_turns", 3)
	var extend: int = card.get_meta(&"ally_extend", 0)
	for a in player.allies:
		a["turns"] += extend


## Laufende Vorbereitungen des Spielers als Abzeichen [Text, Farbe] (für die Anzeige).
func player_status() -> Array:
	var list: Array = []
	if empower > 0:
		list.append(["Verstärkt +%d" % empower, Color(1.0, 0.6, 0.25)])
	if mana_next > 0:
		list.append(["+%d Mana nächster Zug" % mana_next, Color(0.45, 0.75, 1.0)])
	if mana_regen > 0:
		list.append(["Aetherquelle %d" % mana_regen, Color(0.45, 0.75, 1.0)])
	if regen_turns > 0:
		list.append(["Regeneration %d" % regen_turns, Color(0.45, 0.95, 0.5)])
	return list


## Frost, Fluch, Schwäche, Schweigen und Leerenmal auf den Gegner legen.
func _apply_effects(card: SpellCard, res: Dictionary) -> void:
	var applied: PackedStringArray = res["applied"]
	if card.curse > 0:
		enemy.curse = mini(enemy.curse + card.curse, CURSE_MAX)
		applied.append("Fluch +%d" % card.curse)
	if card.weaken > 0:
		enemy.weak = maxi(enemy.weak, card.weaken)
		applied.append("Geschwächt")
	if card.silence > 0:
		enemy.silence = maxi(enemy.silence, card.silence)
		applied.append("Schweigen")
	if card.mark > 0:
		enemy.mark = maxi(enemy.mark, card.mark)
		applied.append("Leerenmal")
	if card.frost > 0:
		enemy.frost += card.frost
		if enemy.frost >= FROST_MAX:
			enemy.frost = 0
			if not enemy.staggered and not enemy.is_dead():
				if timeline:
					res["pushed"] = _push_enemy()
				else:
					_skip = "frozen"
				res["frozen"] = true
		else:
			applied.append("Frost %d" % enemy.frost)
	res["applied"] = applied


## Hat der Spieler die Ansage richtig beantwortet? (Oracle: Einsicht)
func _read_correct(card: SpellCard) -> bool:
	var kind: int = intent.get("intent", -1)
	if kind == I.FEINT and feint_revealed():
		kind = intent["actual"]["intent"]
	match card.kind:
		K.PARRY: return kind == I.QUICK
		K.SHIELD: return kind in [I.HEAVY, I.FEINT] or (kind == I.SPECIAL and not intent.has("heal"))
		K.INTERRUPT: return kind == I.SETUP
		K.DAMAGE: return kind == I.GUARD
	return false


## Ruft einen Verbündeten. Gibt es ihn schon, bleibt er länger.
func _summon(id: StringName) -> String:
	var def: Dictionary = SpellLibrary.ALLIES[id]
	for a in player.allies:
		if a["id"] == id:
			a["turns"] = def["turns"]
			return def["name"]
	if player.allies.size() >= MAX_ALLIES:
		player.allies.pop_front()
	var ally := def.duplicate()
	ally["id"] = id
	player.allies.append(ally)
	return def["name"]


## Alle Verbündeten greifen an. tick: danach läuft ihre Zeit ab (Zugende).
func _allies_attack(tick: bool) -> Array:
	var hits: Array = []
	for a in player.allies:
		var dmg := float(a["dmg"] + (player.ally_bonus if a["dmg"] > 0 else 0))
		var post: float = a["posture"]
		if dmg <= 0.0 and post <= 0.0:
			continue
		if intent.get("intent", -1) == I.GUARD and not _interrupted:
			dmg *= 1.0 - GUARD_BLOCK
			post *= GUARD_POSTURE
		if enemy.burn > 0:
			post *= BURN_POSTURE
		if enemy.mark > 0:
			post *= MARK_POSTURE
		if enemy.is_dead():
			break
		enemy.hp = maxi(enemy.hp - roundi(dmg), 0)
		var broke := _add_posture(post)
		hits.append({"id": a["id"], "name": a["name"], "dmg": roundi(dmg), "color": a["color"], "broke": broke})
	if tick:
		for a in player.allies:
			a["turns"] -= 1
		player.allies.assign(player.allies.filter(func(a: Dictionary) -> bool: return a["turns"] > 0))
	return hits


## Anteil des Schadens, der nach den Schutz-Verbündeten (Bär, Knochenwall …) übrig bleibt.
func _ally_guard_mult() -> float:
	var m := 1.0
	for a in player.allies:
		m *= 1.0 - a.get("guard", 0.0)
	return m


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
		"perfect": false, "setup": false, "poisoned": false, "broke": false, "killed": false,
		"reflected": 0, "absorbed": 0, "enemy_killed": false}
	_last_taken = 0
	if timeline:
		time_enemy += ENEMY_TEMPO
	if enemy.staggered:
		res["skipped"] = "stagger"
		return res
	if _interrupted:
		res["skipped"] = "interrupt"
		return res
	if _skip != "":
		res["skipped"] = _skip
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
		var incoming := total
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
			total *= 1.0 - _defense_card.block
			res["broke"] = _add_posture(6.0)
		total *= _ally_guard_mult()
		total *= 1.0 - player.armor   # Ausrüstung (Schutz)
		if _defense_card and _defense != -1:
			if _defense_card.reflect > 0.0:
				var back := roundi(incoming * _defense_card.reflect)
				enemy.hp = maxi(enemy.hp - back, 0)
				res["reflected"] = back
				res["enemy_killed"] = enemy.is_dead()
			if _defense_card.absorb_mana > 0 and total < incoming:
				player.mana = mini(player.mana + _defense_card.absorb_mana, MAX_MANA)
				res["absorbed"] = _defense_card.absorb_mana
		var dmg := roundi(total)
		player.hp = maxi(player.hp - dmg, 0)
		res["dmg"] = dmg
		_last_taken = dmg
		if phase() == 2 and dmg > 0:
			player.poison = POISON_TURNS
			res["poisoned"] = true
	res["killed"] = player.is_dead()
	return res


# ---------------------------------------------------------------- 4 · Haltung prüfen

func end_round() -> Dictionary:
	var res := {"trap_dmg": 0, "burn_dmg": 0, "poison_dmg": 0, "broke": false, "recovered": false,
		"curse_dmg": 0, "ally_hits": [], "trap_name": trap_name, "regen": 0}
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
	if enemy.curse > 0 and not enemy.is_dead():
		var cd := CURSE_DMG * enemy.curse
		enemy.hp = maxi(enemy.hp - cd, 0)
		res["curse_dmg"] = cd
	if not player.allies.is_empty() and not enemy.is_dead():
		res["ally_hits"] = _allies_attack(true)
		for h: Dictionary in res["ally_hits"]:
			if h["broke"]:
				res["broke"] = true
	for key in ["weak", "silence", "mark"]:
		if enemy.get(key) > 0:
			enemy.set(key, enemy.get(key) - 1)
	if player.foresight > 0:
		player.foresight -= 1
	if regen_turns > 0 and not player.is_dead():
		var heal := mini(regen, player.max_hp - player.hp)
		player.hp += heal
		res["regen"] = heal
		regen_turns -= 1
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
	if move.get("intent", -1) == I.FEINT and move.has("actual") and player.foresight > 0:
		var seen := move_card(move["actual"])
		seen.kind_label = "Finte durchschaut"
		return seen
	var c := SpellCard.new()
	c.id = move.get("art", move["id"])
	c.title = move["name"]
	c.school = enemy.school
	c.cost = -1
	c.text = EnemyLibrary.INTENTS[move["intent"]]["meaning"]
	c.action_type = ActionTypes.of_move(move)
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
			if feint_revealed():
				var actual: Dictionary = intent["actual"]
				line = "Durchschaut: %s (%d)" % [actual["name"], move_damage(actual)]
				hint = EnemyLibrary.INTENTS[actual["intent"]]["answer"]
			else:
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
	var shown: Dictionary = intent["actual"] if kind == I.FEINT and feint_revealed() else intent
	var type := ActionTypes.of_move(shown)
	return {"title": ActionTypes.title(type), "color": ActionTypes.color(type), "type": type,
		"line": line, "hint": hint}


func _skill(kind: int) -> SpellCard:
	for c in player.skills:
		if c.kind == kind and available(c):
			return c
	return null


## Wie lohnend ist diese Karte gerade? (nur für suggest(); Angriffe, Verstärkungen, Beschwörungen)
func _score(c: SpellCard) -> float:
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
	# weitere Spezialisierungen
	score += (c.power + c.posture * 0.5) * (c.hits - 1)
	if c.bonus_frost > 0:
		score += (c.bonus_frost + c.bonus_frost_posture * 0.5) * enemy.frost - (8.0 if enemy.frost < 2 else 0.0)
	if c.frost > 0:
		score += c.frost * 5.0 + (14.0 if enemy.frost + c.frost >= FROST_MAX and not finisher_ready() else 0.0)
	if c.bonus_curse > 0:
		score += c.bonus_curse * enemy.curse - (10.0 if enemy.curse < 3 else 0.0)
	if c.curse > 0 and enemy.curse < CURSE_MAX:
		score += c.curse * 5.0
	if c.weaken > 0 and enemy.weak <= 1:
		score += c.weaken * 3.0
	if c.silence > 0 and enemy.silence <= 1:
		score += c.silence * 2.0
	if c.mark > 0 and enemy.mark <= 1:
		score += c.mark * 4.0
	if c.bonus_vs_magic > 0 and intent["intent"] in [I.SETUP, I.SPECIAL]:
		score += c.bonus_vs_magic
	if c.bonus_mana > 0:
		var left := player.mana - c.cost
		score += (c.bonus_mana + c.bonus_mana_posture * 0.5) * left - (10.0 if left < 2 else 0.0)
	score += c.bonus_per_ally * player.allies.size()
	if c.echo:
		score += maxf(_last_attack - c.power, 0.0)
	if c.lifesteal > 0.0 and player.hp < player.max_hp - 10:
		score += c.power * c.lifesteal
	if c.hp_cost > 0:
		score -= c.hp_cost * (2.0 if player.hp < 50 else 0.6)
	if c.gamble:
		score += c.power * 0.25
	if c.pierce and intent["intent"] == I.GUARD:
		score += c.power * 0.5
	if c.extra_action and not _extra_used:
		score += 8.0
	if c.has_meta(&"empower"):
		score += c.get_meta(&"empower") * 0.8 if empower == 0 else -12.0
	if c.has_meta(&"mana_next"):
		score += c.get_meta(&"mana_next") * (3.0 if player.mana <= 3 else 0.5)
	if c.has_meta(&"mana_regen"):
		score += c.get_meta(&"mana_regen") * 2.5 if mana_regen == 0 else -12.0
	if c.has_meta(&"regen"):
		score += c.get_meta(&"regen") * c.get_meta(&"regen_turns", 3) * (0.6 if player.hp < 80 else 0.1) if regen_turns == 0 else -12.0
	if c.has_meta(&"ally_extend"):
		score += player.allies.size() * c.get_meta(&"ally_extend") * 3.0 - 3.0
	if c.kind == K.BUFF and c.ignite:
		score += 10.0 if enemy.burn == 0 else -10.0
	if c.kind == K.BUFF:
		if c.mana_gain > 0:
			score += 4.0 if player.mana <= 2 else -6.0
		if c.stop_time:
			score += 26.0 if intent["intent"] in [I.SETUP, I.HEAVY] and not enemy.staggered else -20.0
		if c.foresight > 0:
			score += 7.0 if player.foresight == 0 else -10.0
		if c.rally:
			for a in player.allies:
				score += a["dmg"] + player.ally_bonus + a["posture"] * 0.5
			if player.allies.is_empty():
				score -= 20.0
		if c.ally_buff > 0:
			score += player.allies.size() * c.ally_buff * 2.0 - 2.0
	if c.kind == K.SUMMON:
		var def: Dictionary = SpellLibrary.ALLIES[c.summon]
		var value: float = (def["dmg"] + player.ally_bonus + def["posture"] * 0.5) * 1.5 + def.get("guard", 0.0) * 40.0
		for a in player.allies:
			if a["id"] == c.summon:
				value *= 0.0 if a["turns"] > 1 else 0.6
		score += value
	return score


func _best_attack() -> SpellCard:
	var best: SpellCard = null
	var best_score := -1.0
	var cards := player.skills.duplicate()
	if ultimate:
		cards.append(ultimate)
	for c in cards:
		if c.kind not in [K.DAMAGE, K.BUFF, K.SUMMON] or not available(c):
			continue
		var score := _score(c) + (15.0 if c == ultimate else 0.0)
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
		if feint_revealed():
			kind = intent["actual"]["intent"]
			incoming = move_damage(intent["actual"])
		else:
			incoming = move_damage(EnemyLibrary.find_move(enemy_def, intent["options"][-1]))
	var rewind := _skill(K.HEAL)
	if rewind and rewind.rewind and _last_taken >= 14 and player.hp <= 70:
		return rewind
	if player.potions > 0 and player.hp <= 40 and incoming < player.hp and kind != I.HEAVY:
		return null
	var pick: SpellCard = null
	if timeline and _defense != -1:   # Abwehr steht schon bis zum Gegnerzug
		kind = -1
	match kind:
		I.QUICK:
			pick = _skill(K.PARRY)
		I.HEAVY, I.FEINT:
			pick = _skill(K.SHIELD)
			if pick == null:
				pick = _skill(K.PARRY)
		I.SPECIAL:
			var breaker := _skill(K.INTERRUPT)
			if breaker and breaker.dispel:
				pick = breaker
			elif not intent.has("heal"):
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
