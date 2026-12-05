class_name StatusIcon
extends Control
## Rundes, gezeichnetes Symbol für Buffs und Debuffs (Abzeichen auf den
## Charakterkarten und Liste in der Tab-Legende).
## Pfeil hoch = Stärkung, Pfeil runter = Schwächung, Schild = Schutz,
## Herz = Heilung, Kristall/Tropfen = Mana, Flamme = Brand, Giftblase = Gift,
## Schneeflocke = Frost, Spirale = Fluch, durchgestrichene Sprechblase = Schweigen,
## Zielscheibe = Leerenmal, Sterne = Taumelt, Sanduhr = Zeit/Phase,
## gekreuzte Schwerter = Konter.

var kind: StringName = &"up":
	set(v):
		kind = v
		queue_redraw()
var color := Color.WHITE:
	set(v):
		color = v
		queue_redraw()


static func create(k: StringName, col: Color, px := 20.0) -> StatusIcon:
	var icon := StatusIcon.new()
	icon.kind = k
	icon.color = col
	icon.custom_minimum_size = Vector2(px, px)
	icon.size = Vector2(px, px)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon


## Symbol passend zum Abzeichen-Text. hint (3. Eintrag eines Abzeichens) hat Vorrang;
## negative = Abzeichen gehört zu einer Seite, auf der Unbekanntes eher schadet.
static func kind_for(text: String, negative := false, hint: StringName = &"") -> StringName:
	if hint != &"":
		return hint
	var t := text.to_lower()
	var table := [
		["phase", &"phase"], ["taumelt", &"stagger"], ["parade", &"parry"],
		["schild", &"shield"], ["deckung", &"shield"], ["konter", &"counter"],
		["ultimate", &"energy"], ["mana nächster", &"mana_later"], ["aetherquelle", &"mana_regen"],
		["mana", &"mana"], ["regeneration", &"heal"], ["heil", &"heal"],
		["verstärkt", &"empower"], ["brennt", &"burn"], ["brand", &"burn"], ["feuer", &"burn"],
		["gift", &"poison"], ["frost", &"frost"], ["fluch", &"curse"], ["geschwächt", &"weak"],
		["schwäche", &"weak"], ["schweigen", &"silence"], ["leerenmal", &"mark"], ["mal ", &"mark"],
		["falle", &"trap"], ["vorsehung", &"eye"], ["zeit", &"time"],
	]
	for row: Array in table:
		if t.contains(row[0]):
			return row[1]
	return &"down" if negative else &"up"


## Gehört das Symbol zu einem schädlichen Effekt (für die Einordnung in der Legende)?
static func is_debuff(k: StringName) -> bool:
	return k in [&"down", &"poison", &"burn", &"frost", &"curse", &"weak", &"silence", &"mark", &"stagger"]


## Name (ohne Zahl) und kurze Erklärung eines Abzeichens für die Tab-Legende.
static func describe(text: String, k: StringName, b: Battle) -> Dictionary:
	var name := text.split(":")[0].strip_edges()
	var d := ""
	match k:
		&"parry":
			d = "Fängt den nächsten Angriff ab: schnelle ganz, normale teilweise. Perfekt pariert: Konter (nächster Angriff ×1,5)."
		&"shield":
			d = "Blockt einen Großteil des Schadens des nächsten gegnerischen Angriffs."
		&"counter":
			d = "Dein nächster Treffer macht ×%s Schaden (nach perfekter Parade)." % _num(Battle.COUNTER_BONUS)
		&"energy":
			d = "Energie voll: deine Ultimate kann jetzt gewirkt werden."
		&"mana":
			d = "So viel zusätzliches Mana hast du zu Beginn dieses Zuges bekommen."
		&"mana_later":
			d = "Zu Beginn deines nächsten Zuges erhältst du zusätzliches Mana."
		&"mana_regen":
			d = "+1 Mana zu Beginn jedes deiner Züge, solange die Zahl läuft."
		&"heal":
			d = "Heilt dich am Rundenende um %d Leben. Zahl = verbleibende Runden." % (b.regen if b else 0)
		&"empower":
			d = "Dein nächster Angriff macht +%d Schaden und mehr Haltungsschaden." % (b.empower if b else 0)
		&"stack":
			d = "%s-Stapel (max. %d): bestimmte Zauber verbrauchen sie für Bonusschaden." % [name.rstrip("0123456789 "), Battle.MAX_MOMENTUM]
		&"trap":
			d = "Schnappt bald zu: %d Schaden und viel Haltungsschaden beim Gegner." % Battle.TRAP_DMG
		&"eye":
			d = "Du durchschaust Finten und siehst den wahren Zug des Gegners."
		&"ally":
			d = "Verbündeter kämpft an deiner Seite. Zahl = verbleibende Züge."
		&"ally_bonus":
			d = "Deine Verbündeten machen bei jedem Angriff zusätzlichen Schaden."
		&"poison":
			d = "Du verlierst am Rundenende %d Leben. Giftige Angriffe und Treffer in Phase 2 vergiften dich." % Battle.POISON_DMG
		&"stagger":
			d = "Haltung gebrochen: der Gegner ist wehrlos. Jetzt den Todesstoß setzen!"
		&"burn":
			d = "%d Schaden am Rundenende, Haltung bricht ×%s schneller. Zahl = Runden." % [Battle.BURN_DMG, _num(Battle.BURN_POSTURE)]
		&"frost":
			d = "Je Stapel %d %% weniger Gegnerschaden. Bei %d Stapeln friert er ein und verliert Zeit." % [roundi(Battle.FROST_SLOW * 100.0), Battle.FROST_MAX]
		&"curse":
			d = "%d Schaden je Stapel am Rundenende (max. %d). Manche Zauber verbrauchen ihn für Bonusschaden." % [Battle.CURSE_DMG, Battle.CURSE_MAX]
		&"weak":
			d = "Der Gegner macht %d %% weniger Schaden. Zahl = Runden." % roundi((1.0 - Battle.WEAK_MULT) * 100.0)
		&"silence":
			d = "Der Gegner kann keine Vorbereitungen und Spezialangriffe wählen. Zahl = Runden."
		&"mark":
			d = "Treffer füllen die Haltung des Gegners ×%s schneller. Zahl = Runden." % _num(Battle.MARK_POSTURE)
		&"phase":
			d = "Unter halbem Leben: der Gegner macht +%d %% Schaden, seine Treffer vergiften dich." % roundi((Battle.PHASE2_BONUS - 1.0) * 100.0)
		&"time":
			d = "Beeinflusst die Zugreihenfolge auf der Zeitleiste."
		&"down":
			d = "Schwächender Effekt."
		_:
			d = "Stärkender Effekt."
	return {"name": name, "desc": d}


static func _num(f: float) -> String:
	return ("%.1f" % f).replace(".", ",").trim_suffix(",0")


func _draw() -> void:
	var s := minf(size.x, size.y)
	var c := Vector2(s, s) * 0.5
	# kein eigener Kreis mehr: nur das Symbol, etwas größer (die Zeichnungen liegen in 0.2..0.8)
	draw_set_transform(c * (1.0 - 1.35), 0.0, Vector2(1.35, 1.35))
	var g := color.lightened(0.6)
	var dk := color.darkened(0.7)
	var lw := maxf(s * 0.09, 1.3)
	match kind:
		&"up":   # Winkel nach oben (allgemeine Stärkung)
			_line(s, [Vector2(0.3, 0.48), Vector2(0.5, 0.3), Vector2(0.7, 0.48)], g, lw * 1.3)
			_line(s, [Vector2(0.3, 0.68), Vector2(0.5, 0.5), Vector2(0.7, 0.68)], g, lw * 1.3)
		&"down":   # Winkel nach unten (allgemeine Schwächung)
			_line(s, [Vector2(0.3, 0.32), Vector2(0.5, 0.5), Vector2(0.7, 0.32)], g, lw * 1.3)
			_line(s, [Vector2(0.3, 0.52), Vector2(0.5, 0.7), Vector2(0.7, 0.52)], g, lw * 1.3)
		&"empower":   # Schwert mit Pfeil nach oben
			_poly(s, [Vector2(0.56, 0.22), Vector2(0.62, 0.28), Vector2(0.36, 0.56), Vector2(0.3, 0.5)], g)
			_poly(s, [Vector2(0.22, 0.48), Vector2(0.28, 0.42), Vector2(0.42, 0.56), Vector2(0.36, 0.62)], g)
			_poly(s, [Vector2(0.3, 0.6), Vector2(0.34, 0.64), Vector2(0.24, 0.76), Vector2(0.2, 0.72)], g)
			_poly(s, [Vector2(0.7, 0.42), Vector2(0.82, 0.58), Vector2(0.74, 0.58), Vector2(0.74, 0.8),
				Vector2(0.66, 0.8), Vector2(0.66, 0.58), Vector2(0.58, 0.58)], g)
		&"shield", &"parry":
			_poly(s, [Vector2(0.5, 0.18), Vector2(0.76, 0.28), Vector2(0.72, 0.56),
				Vector2(0.5, 0.82), Vector2(0.28, 0.56), Vector2(0.24, 0.28)], g)
			if kind == &"parry":   # Klinge quer über dem Schild
				_line(s, [Vector2(0.26, 0.74), Vector2(0.74, 0.26)], dk, lw * 1.1)
			else:
				_poly(s, [Vector2(0.5, 0.28), Vector2(0.66, 0.34), Vector2(0.63, 0.54), Vector2(0.5, 0.7)], color.darkened(0.25))
		&"heal":   # Herz mit Kreuz
			var pts: Array = []
			for i in 24:
				var t := TAU * i / 24.0
				var x := 16.0 * pow(sin(t), 3)
				var y := -(13.0 * cos(t) - 5.0 * cos(2 * t) - 2.0 * cos(3 * t) - cos(4 * t))
				pts.append(Vector2(0.5, 0.52) + Vector2(x, y) * 0.0175)
			_poly(s, pts, g)
			_rect(s, Rect2(0.465, 0.36, 0.07, 0.24), dk)
			_rect(s, Rect2(0.38, 0.445, 0.24, 0.07), dk)
		&"mana", &"mana_later":   # Kristall
			var ox := -0.06 if kind == &"mana_later" else 0.0
			_poly(s, [Vector2(0.5 + ox, 0.18), Vector2(0.7 + ox, 0.42), Vector2(0.5 + ox, 0.82), Vector2(0.3 + ox, 0.42)], g)
			_poly(s, [Vector2(0.5 + ox, 0.18), Vector2(0.58 + ox, 0.42), Vector2(0.5 + ox, 0.82), Vector2(0.42 + ox, 0.42)], color.lightened(0.25))
			if kind == &"mana_later":   # kleiner Pfeil: kommt im nächsten Zug
				_poly(s, [Vector2(0.66, 0.56), Vector2(0.84, 0.66), Vector2(0.66, 0.76)], g)
		&"mana_regen":   # Tropfen mit Kreislauf
			_poly(s, [Vector2(0.5, 0.18), Vector2(0.68, 0.46), Vector2(0.7, 0.6), Vector2(0.62, 0.74),
				Vector2(0.5, 0.79), Vector2(0.38, 0.74), Vector2(0.3, 0.6), Vector2(0.32, 0.46)], g)
			draw_arc(Vector2(0.5, 0.6) * s, s * 0.09, PI * 0.9, PI * 2.2, 10, dk, lw * 0.7, true)
		&"burn":   # Flamme
			_poly(s, [Vector2(0.5, 0.16), Vector2(0.7, 0.42), Vector2(0.74, 0.62), Vector2(0.62, 0.8),
				Vector2(0.38, 0.8), Vector2(0.26, 0.62), Vector2(0.34, 0.4), Vector2(0.42, 0.5)], g)
			_poly(s, [Vector2(0.5, 0.48), Vector2(0.6, 0.64), Vector2(0.56, 0.78), Vector2(0.44, 0.78),
				Vector2(0.4, 0.64)], Color(1.0, 0.95, 0.6))
		&"poison":   # Gifttropfen mit Blasen
			_poly(s, [Vector2(0.44, 0.22), Vector2(0.6, 0.46), Vector2(0.62, 0.6), Vector2(0.54, 0.74),
				Vector2(0.44, 0.78), Vector2(0.32, 0.72), Vector2(0.26, 0.6), Vector2(0.28, 0.46)], g)
			draw_circle(Vector2(0.68, 0.32) * s, s * 0.07, g)
			draw_circle(Vector2(0.74, 0.5) * s, s * 0.045, g)
			draw_circle(Vector2(0.38, 0.58) * s, s * 0.05, dk)
			draw_circle(Vector2(0.5, 0.58) * s, s * 0.05, dk)
		&"frost":   # Schneeflocke
			for a in 3:
				var d := Vector2.from_angle(a * PI / 3.0 + PI * 0.5)
				_line(s, [Vector2(0.5, 0.5) - d * 0.3, Vector2(0.5, 0.5) + d * 0.3], g, lw)
				for sign: float in [-1.0, 1.0]:
					var tip := Vector2(0.5, 0.5) + d * 0.2 * sign
					var side := d.orthogonal() * 0.08
					_line(s, [tip - side + d * 0.08 * sign, tip, tip + side + d * 0.08 * sign], g, lw * 0.7)
		&"curse":   # Spirale
			var pts: Array = []
			for i in 30:
				var t := i / 29.0
				var a := t * TAU * 2.2
				pts.append(Vector2(0.5, 0.5) + Vector2(cos(a), sin(a)) * (0.03 + 0.28 * t))
			_line(s, pts, g, lw)
		&"weak":   # Pfeil nach unten
			_poly(s, [Vector2(0.42, 0.2), Vector2(0.58, 0.2), Vector2(0.58, 0.5), Vector2(0.74, 0.5),
				Vector2(0.5, 0.8), Vector2(0.26, 0.5), Vector2(0.42, 0.5)], g)
		&"silence":   # Sprechblase, durchgestrichen
			_poly(s, [Vector2(0.24, 0.3), Vector2(0.76, 0.3), Vector2(0.76, 0.6), Vector2(0.46, 0.6),
				Vector2(0.34, 0.74), Vector2(0.36, 0.6), Vector2(0.24, 0.6)], g)
			_line(s, [Vector2(0.24, 0.22), Vector2(0.78, 0.76)], Color(0.95, 0.25, 0.25), lw * 1.1)
		&"mark":   # Zielscheibe
			draw_arc(c, s * 0.28, 0.0, TAU, 20, g, lw * 0.9, true)
			draw_arc(c, s * 0.15, 0.0, TAU, 16, g, lw * 0.9, true)
			draw_circle(c, s * 0.05, g)
			for v: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				_line(s, [Vector2(0.5, 0.5) + v * 0.3, Vector2(0.5, 0.5) + v * 0.4], g, lw * 0.8)
		&"stagger":   # gebrochenes Schild (Haltung gebrochen)
			_poly(s, [Vector2(0.46, 0.2), Vector2(0.5, 0.3), Vector2(0.43, 0.44), Vector2(0.5, 0.58),
				Vector2(0.44, 0.8), Vector2(0.28, 0.58), Vector2(0.24, 0.28)], g)
			_poly(s, [Vector2(0.54, 0.2), Vector2(0.76, 0.28), Vector2(0.72, 0.58), Vector2(0.56, 0.82),
				Vector2(0.57, 0.6), Vector2(0.5, 0.44), Vector2(0.57, 0.3)], g)
		&"time", &"phase":   # Sanduhr
			_rect(s, Rect2(0.3, 0.2, 0.4, 0.06), g)
			_rect(s, Rect2(0.3, 0.74, 0.4, 0.06), g)
			_poly(s, [Vector2(0.34, 0.26), Vector2(0.66, 0.26), Vector2(0.5, 0.5)], g)
			_poly(s, [Vector2(0.5, 0.5), Vector2(0.66, 0.74), Vector2(0.34, 0.74)], g)
			if kind == &"phase":   # roter Sand: der Gegner wird gefährlicher
				_poly(s, [Vector2(0.5, 0.56), Vector2(0.61, 0.72), Vector2(0.39, 0.72)], Color(1.0, 0.3, 0.25))
		&"counter":   # gekreuzte Schwerter
			for flip: float in [0.0, 1.0]:
				var f := func(v: Vector2) -> Vector2: return Vector2(lerpf(v.x, 1.0 - v.x, flip), v.y)
				_poly(s, [f.call(Vector2(0.7, 0.2)), f.call(Vector2(0.76, 0.26)), f.call(Vector2(0.4, 0.62)), f.call(Vector2(0.34, 0.56))], g)
				_poly(s, [f.call(Vector2(0.26, 0.54)), f.call(Vector2(0.32, 0.48)), f.call(Vector2(0.46, 0.62)), f.call(Vector2(0.4, 0.68))], g)
				_poly(s, [f.call(Vector2(0.34, 0.64)), f.call(Vector2(0.38, 0.68)), f.call(Vector2(0.28, 0.8)), f.call(Vector2(0.24, 0.76))], g)
		&"energy":   # vierzackiger Stern
			var pts: Array = []
			for i in 8:
				var a := -PI * 0.5 + i * PI / 4.0
				pts.append(Vector2(0.5, 0.5) + Vector2(cos(a), sin(a)) * (0.32 if i % 2 == 0 else 0.1))
			_poly(s, pts, g)
		&"stack":   # drei Stapel-Winkel
			for dy: float in [0.0, 0.16, 0.32]:
				_line(s, [Vector2(0.3, 0.42 + dy), Vector2(0.5, 0.26 + dy), Vector2(0.7, 0.42 + dy)], g, lw)
		&"trap":   # Zacken
			_poly(s, [Vector2(0.22, 0.72), Vector2(0.32, 0.38), Vector2(0.42, 0.72)], g)
			_poly(s, [Vector2(0.38, 0.72), Vector2(0.5, 0.26), Vector2(0.62, 0.72)], g)
			_poly(s, [Vector2(0.58, 0.72), Vector2(0.68, 0.38), Vector2(0.78, 0.72)], g)
		&"eye":
			_poly(s, [Vector2(0.2, 0.5), Vector2(0.36, 0.34), Vector2(0.64, 0.34), Vector2(0.8, 0.5),
				Vector2(0.64, 0.66), Vector2(0.36, 0.66)], g)
			draw_circle(c, s * 0.1, dk)
		&"ally":   # Figur
			draw_circle(Vector2(0.5, 0.36) * s, s * 0.11, g)
			_poly(s, [Vector2(0.3, 0.78), Vector2(0.35, 0.52), Vector2(0.65, 0.52), Vector2(0.7, 0.78)], g)
		&"ally_bonus":   # Figur mit Plus
			draw_circle(Vector2(0.42, 0.38) * s, s * 0.1, g)
			_poly(s, [Vector2(0.24, 0.78), Vector2(0.28, 0.54), Vector2(0.56, 0.54), Vector2(0.6, 0.78)], g)
			_rect(s, Rect2(0.68, 0.26, 0.06, 0.2), g)
			_rect(s, Rect2(0.61, 0.33, 0.2, 0.06), g)
		_:
			draw_circle(c, s * 0.18, g)


func _poly(s: float, pts: Array, col: Color) -> void:
	var p := PackedVector2Array()
	for v: Vector2 in pts:
		p.append(v * s)
	draw_colored_polygon(p, col)


func _line(s: float, pts: Array, col: Color, w: float) -> void:
	var p := PackedVector2Array()
	for v: Vector2 in pts:
		p.append(v * s)
	draw_polyline(p, col, w, true)


func _rect(s: float, r: Rect2, col: Color) -> void:
	draw_rect(Rect2(r.position * s, r.size * s), col)


func _star(s: float, c: Vector2, outer: float, inner: float, col: Color) -> void:
	var pts: Array = []
	for i in 10:
		var a := -PI * 0.5 + i * PI / 5.0
		pts.append(c + Vector2(cos(a), sin(a)) * (outer if i % 2 == 0 else inner))
	_poly(s, pts, col)
