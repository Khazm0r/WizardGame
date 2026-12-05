class_name CardEffects
## Was eine Karte bewirkt, als kurze Symbol-Chips (Symbol + Zahl), damit man
## ohne Lesen sieht: gibt Mana, baut Stapel auf, setzt in Brand, heilt …
## effects() liefert die Chips, EffectIcon zeichnet die Symbole.

const MANA := Color(0.4, 0.72, 1.0)
const POSTURE := Color(1.0, 0.78, 0.2)
const STACK := Color(0.95, 0.85, 0.45)
const BLOOD := Color(0.95, 0.25, 0.3)
const HEALC := Color(0.45, 1.0, 0.5)
const SHIELDC := Color(0.55, 0.8, 1.0)
const DMG := Color(1.0, 0.45, 0.3)
const ENERGY := Color(0.88, 0.55, 1.0)   ## Energie für die Ultimate


static func is_ultimate(c: SpellCard) -> bool:
	return c.get_meta(&"ultimate", false)


## Ein Chip: {icon, text, color, tip}. text steht neben dem Symbol.
static func _chip(icon: StringName, text: String, col: Color, tip: String) -> Dictionary:
	return {"icon": icon, "text": text, "color": col, "tip": tip}


## Alle Chips einer Karte, wichtigste zuerst.
static func effects(c: SpellCard) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if c.action_type >= 0:   # Gegnerzüge: keine Chips
		return out
	const K := SpellCard.Kind
	# Ressourcen zuerst – das will man am schnellsten sehen
	if c.mana_gain > 0:
		out.append(_chip(&"mana", "+%d" % c.mana_gain, MANA, "+%d Mana" % c.mana_gain))
	if c.momentum_gain > 0:
		var when := " (bei erfolgreicher Parade)" if c.kind == K.PARRY else ""
		out.append(_chip(&"stack", "+%d" % c.momentum_gain, STACK, "+%d Stapel deiner Klasse%s" % [c.momentum_gain, when]))
	if c.read_gain > 0:
		out.append(_chip(&"eye", "+%d" % c.read_gain, STACK, "+%d Einsicht, wenn du die Ansage richtig liest" % c.read_gain))
	if c.has_meta(&"mana_next"):
		var n: int = c.get_meta(&"mana_next")
		out.append(_chip(&"mana_later", "+%d" % n, MANA, "+%d Mana zu Beginn des nächsten Zuges" % n))
	if c.has_meta(&"mana_regen"):
		var t: int = c.get_meta(&"mana_regen")
		out.append(_chip(&"mana_later", "+1×%d" % t, MANA, "%d Züge lang +1 Mana zu Zugbeginn" % t))
	if c.has_meta(&"empower"):
		var e: int = c.get_meta(&"empower")
		out.append(_chip(&"empower", "+%d" % e, Color(1.0, 0.6, 0.25), "Dein nächster Angriff macht %d Schaden mehr" % e))
	if c.has_meta(&"regen"):
		var r: int = c.get_meta(&"regen")
		var rt: int = c.get_meta(&"regen_turns", 3)
		out.append(_chip(&"heal", "+%d×%d" % [r, rt], HEALC, "%d Züge lang +%d Leben am Zugende" % [rt, r]))
	if c.has_meta(&"ally_extend"):
		var x: int = c.get_meta(&"ally_extend")
		out.append(_chip(&"summon", "+%d" % x, Schools.color(&"befehl"), "Verbündete bleiben %d Zug/Züge länger" % x))
	if c.absorb_mana > 0:
		out.append(_chip(&"mana", "+%d" % c.absorb_mana, MANA, "+%d Mana, wenn Schaden abgefangen wird" % c.absorb_mana))
	if c.hp_cost > 0:
		out.append(_chip(&"blood", "−%d" % c.hp_cost, BLOOD, "Kostet %d Leben" % c.hp_cost))
	# Wirkung
	if c.posture > 0.0 and c.kind != K.FINISHER:
		out.append(_chip(&"posture", "+%d" % roundi(c.posture * c.hits), POSTURE, "Baut %d Haltung auf (volle Haltung = Gegner taumelt)" % roundi(c.posture * c.hits)))
	if c.ignite:
		out.append(_chip(&"burn", "%d×%d" % [Battle.BURN_TURNS, Battle.BURN_DMG], Color(1.0, 0.5, 0.15),
			"Setzt in Brand: %d Züge je %d Schaden" % [Battle.BURN_TURNS, Battle.BURN_DMG]))
	if c.frost > 0:
		out.append(_chip(&"frost", "+%d" % c.frost, Schools.color(&"eis"), "+%d Frost (bei 3 eingefroren)" % c.frost))
	if c.curse > 0:
		out.append(_chip(&"curse", "+%d" % c.curse, Schools.color(&"fluch"), "+%d Fluch (Schaden am Zugende)" % c.curse))
	if c.weaken > 0:
		out.append(_chip(&"weak", str(c.weaken), Color(0.8, 0.72, 0.6), "Gegner %d Züge geschwächt (−30 %% Schaden)" % c.weaken))
	if c.silence > 0:
		out.append(_chip(&"silence", str(c.silence), Schools.color(&"bann"), "Schweigen %d Züge: kein Setup, kein Special" % c.silence))
	if c.mark > 0:
		out.append(_chip(&"mark", str(c.mark), Schools.color(&"leere").lightened(0.2), "Leerenmal %d Züge: +50 %% Haltung" % c.mark))
	if c.trap:
		out.append(_chip(&"trap", "", Color(1.0, 0.55, 0.2), "Falle: explodiert im nächsten Zug"))
	if c.lifesteal > 0.0:
		out.append(_chip(&"blood", "+%d%%" % roundi(c.lifesteal * 100.0), HEALC, "Heilt dich um %d %% des Schadens" % roundi(c.lifesteal * 100.0)))
	if c.reflect > 0.0:
		out.append(_chip(&"reflect", "%d%%" % roundi(c.reflect * 100.0), SHIELDC, "Wirft %d %% des Angriffs zurück" % roundi(c.reflect * 100.0)))
	if c.summon:
		out.append(_chip(&"summon", "", Schools.color(c.school).lightened(0.2), "Ruft einen Verbündeten"))
	if c.ally_buff > 0:
		out.append(_chip(&"up", "+%d" % c.ally_buff, Schools.color(&"befehl"), "Verbündete machen dauerhaft +%d Schaden" % c.ally_buff))
	if c.rally:
		out.append(_chip(&"summon", "!", Schools.color(&"befehl"), "Alle Verbündeten greifen sofort an"))
	if c.foresight > 0:
		out.append(_chip(&"eye", str(c.foresight), Schools.color(&"schicksal"), "%d Züge: Finten werden durchschaut" % c.foresight))
	if c.stop_time:
		out.append(_chip(&"time", "", Schools.color(&"zeit"), "Wirft den Gegner auf der Zeitleiste zurück"))
	if c.rewind:
		out.append(_chip(&"time", "", Schools.color(&"zeit"), "Heilt den Schaden aus dem letzten Gegnerzug"))
	if c.extra_action:
		out.append(_chip(&"again", "", Color(1.0, 0.86, 0.25), "Schnellzauber: du bist auf der Zeitleiste bald wieder dran"))
	if c.pierce or c.dispel:
		out.append(_chip(&"pierce", "", Color(0.9, 0.9, 1.0), "Durchbricht die Deckung"))
	if c.gamble:
		out.append(_chip(&"dice", "", Schools.color(&"schicksal"), "Glücksspiel: doppelter oder halber Schaden"))
	# Bedingte Boni: "+8 je …"
	if c.bonus_momentum > 0:
		out.append(_chip(&"stack", "+%d/" % c.bonus_momentum, STACK, "+%d Schaden je Stapel (verbraucht alle)" % c.bonus_momentum))
	if c.bonus_frost > 0:
		out.append(_chip(&"frost", "+%d/" % c.bonus_frost, Schools.color(&"eis"), "+%d Schaden je Frost (verbraucht ihn)" % c.bonus_frost))
	if c.bonus_curse > 0:
		out.append(_chip(&"curse", "+%d/" % c.bonus_curse, Schools.color(&"fluch"), "+%d Schaden je Fluch (verbraucht sie)" % c.bonus_curse))
	if c.bonus_mana > 0:
		out.append(_chip(&"mana", "+%d/" % c.bonus_mana, MANA, "+%d Schaden je übrigem Mana (verbraucht alles)" % c.bonus_mana))
	if c.bonus_burning > 0:
		out.append(_chip(&"burn", "+%d" % c.bonus_burning, Color(1.0, 0.5, 0.15), "+%d Schaden gegen brennende Gegner" % c.bonus_burning))
	if c.bonus_counter > 0:
		out.append(_chip(&"counter", "+%d" % c.bonus_counter, Color(1.0, 0.85, 0.3), "+%d Schaden mit „Konter bereit“" % c.bonus_counter))
	if c.bonus_per_ally > 0:
		out.append(_chip(&"summon", "+%d/" % c.bonus_per_ally, Schools.color(&"befehl"), "+%d Schaden je Verbündetem" % c.bonus_per_ally))
	if c.bonus_vs_magic > 0:
		out.append(_chip(&"pierce", "+%d" % c.bonus_vs_magic, Schools.color(&"bann"), "+%d Schaden gegen Setup und Special" % c.bonus_vs_magic))
	return out


## Hauptwirkung groß auf der Karte – jede Karte macht genau eine Sache, und die
## steht hier als Symbol + Zahl: Schaden (Schwert), Heilung (Kreuz), Schild, Parade,
## Unterbrechen, Brand, Frost, Beschwörung … Leer nur bei Gegnerzügen.
static func headline(c: SpellCard) -> Dictionary:
	const K := SpellCard.Kind
	if c.action_type >= 0:   # Gegnerzug: Schaden, Heilung oder Deckung als Symbol
		if c.kind == K.DAMAGE and c.power > 0:
			var et := str(c.power) if c.hits <= 1 else "%d×%d" % [c.hits, c.power]
			return _chip(&"dmg", et, DMG, "%s Schaden" % et)
		if c.kind == K.HEAL and c.power > 0:
			return _chip(&"heal", "+%d" % c.power, HEALC, "Heilt sich um %d Leben" % c.power)
		if c.kind == K.SHIELD:
			return _chip(&"shield", "−%d%%" % roundi(c.block * 100.0), SHIELDC, "Deckung: deine Treffer machen halben Schaden")
		return {}
	if c.trap:
		return _chip(&"trap", str(Battle.TRAP_DMG), Color(1.0, 0.55, 0.2), "Falle: %d Schaden im nächsten Zug" % Battle.TRAP_DMG)
	if c.kind in [K.DAMAGE, K.INTERRUPT, K.FINISHER] and c.power > 0:
		var t := str(c.power) if c.hits <= 1 else "%d×%d" % [c.hits, c.power]
		return _chip(&"dmg", t, DMG, "%s Schaden" % t)
	if c.kind == K.DAMAGE and c.posture > 0.0:   # nur Haltung (Sog)
		return _chip(&"posture", "+%d" % roundi(c.posture), POSTURE, "Baut %d Haltung auf (kein Schaden)" % roundi(c.posture))
	if c.kind == K.HEAL and c.power > 0:
		return _chip(&"heal", "+%d" % c.power, HEALC, "Heilt %d Leben" % c.power)
	if c.kind == K.SHIELD:
		return _chip(&"shield", "−%d%%" % roundi(c.block * 100.0), SHIELDC, "Fängt %d %% des Schadens ab" % roundi(c.block * 100.0))
	if c.kind == K.PARRY:
		return _chip(&"parry", "", Color(1.0, 0.86, 0.25), "Parade: wehrt schnelle Angriffe ganz ab (Konter bereit), normale zur Hälfte")
	if c.kind == K.INTERRUPT:
		return _chip(&"stop", "", Color(0.74, 0.5, 1.0), "Unterbricht eine Vorbereitung%s" % (" oder einen Spezialzauber" if c.dispel else ""))
	if c.summon:
		var a: Dictionary = SpellLibrary.ALLIES[c.summon]
		if int(a["dmg"]) > 0:
			return _chip(&"summon", "%d×%d" % [int(a["turns"]), int(a["dmg"])], Schools.color(c.school).lightened(0.2),
				"Ruft %s: %d Züge je %d Schaden" % [a["name"], int(a["turns"]), int(a["dmg"])])
		return _chip(&"summon", "−%d%%" % roundi(float(a.get("guard", 0.0)) * 100.0), SHIELDC,
			"Ruft %s: fängt %d Züge lang %d %% ab" % [a["name"], int(a["turns"]), roundi(float(a.get("guard", 0.0)) * 100.0)])
	var all := effects(c)   # Verstärkungen: ihre eine Wirkung (Brand, Frost, Fluch …)
	for e in all:
		if e["icon"] != &"posture":
			return e
	return {}


## Die kleinen Chips unter dem Bild: alles außer der Hauptwirkung, dazu das Tempo.
static func side_effects(c: SpellCard) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if c.action_type >= 0:
		return out
	var main := headline(c)
	for e in effects(c):
		if not main.is_empty() and e["icon"] == main["icon"]:
			continue
		if e["icon"] == &"again":   # steht schon als Tempo-Chip da
			continue
		out.append(e)
	var tname := Battle.tempo_name(c)
	if tname == "Schnell":
		out.append(_chip(&"again", "", Color(1.0, 0.86, 0.25), "Schnell: du bist auf der Zeitleiste bald wieder dran"))
	elif tname != "Normal":
		out.append(_chip(&"time", "", Color(1.0, 0.55, 0.35), "%s: du wartest länger, bis du wieder dran bist" % tname))
	return out


## Erklärung aller Chips für den Tooltip (eine Zeile je Chip)
static func tip_lines(c: SpellCard) -> PackedStringArray:
	var lines: PackedStringArray = []
	var main := headline(c)
	if not main.is_empty():
		lines.append("• " + main["tip"])
	for e in side_effects(c):
		lines.append("• " + e["tip"])
	return lines
