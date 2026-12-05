class_name ActionTypes
## Aktionstypen: wie ein Zug zu lesen ist (Vorbereitung, Verstärkung, Abwehr,
## Schwerer und Schneller Angriff …). Eine Stelle für Farbe, Symbol, Namen und
## Erklärung, damit Zauberkarten, Ansage und Legende dieselbe Sprache sprechen.

enum Type { SETUP, BUFF, DEFENSE, HEAVY, QUICK, ATTACK, HEAL, FEINT, SPECIAL, STAGGER }

const K := SpellCard.Kind
const I := EnemyLibrary.Intent

## Die fünf Grundtypen in der Legende (in dieser Reihenfolge)
const LEGEND := [Type.SETUP, Type.BUFF, Type.DEFENSE, Type.HEAVY, Type.QUICK]

## name: Langname · short: Kurzname auf Karte/Legende · tip: was der Typ tut ·
## answer: wie man ihm als Gegnerzug begegnet
const INFO := {
	Type.SETUP: {"name": "Vorbereitung", "short": "Setup", "color": Color(0.74, 0.5, 1.0),
		"tip": "Holt aus: macht jetzt kaum etwas, aber der nächste Zug wird stark.",
		"answer": "Unterbrechen verhindert den starken Folgezug."},
	Type.BUFF: {"name": "Verstärkung", "short": "Buff", "color": Color(0.4, 0.88, 0.45),
		"tip": "Stärkt den Wirker (Mana, Verbündete, Zustände), statt direkt Schaden zu machen.",
		"answer": "Kein Schaden zu erwarten – nutze den Zug für Druck."},
	Type.DEFENSE: {"name": "Abwehr", "short": "Abwehr", "color": Color(0.45, 0.72, 1.0),
		"tip": "Fängt Schaden ab: Schild, Parade oder Deckung.",
		"answer": "Gegen Deckung: halber Schaden, aber doppelte Haltung – jetzt Haltung brechen!"},
	Type.HEAVY: {"name": "Schwerer Angriff", "short": "Schwer", "color": Color(1.0, 0.32, 0.25),
		"tip": "Langsamer, wuchtiger Treffer mit viel Schaden.",
		"answer": "Schild fängt den Großteil ab. Parieren hilft hier kaum."},
	Type.QUICK: {"name": "Schneller Angriff", "short": "Schnell", "color": Color(1.0, 0.86, 0.25),
		"tip": "Flinker Treffer mit wenig Schaden.",
		"answer": "Parade wehrt ihn perfekt ab (Konter bereit: nächster Angriff ×1,5)."},
	Type.ATTACK: {"name": "Angriff", "short": "Angriff", "color": Color(1.0, 0.58, 0.3),
		"tip": "Normaler Treffer: Schaden und Haltung.",
		"answer": "Parade halbiert den Schaden, Schild fängt mehr ab."},
	Type.HEAL: {"name": "Heilung", "short": "Heilung", "color": Color(0.55, 1.0, 0.6),
		"tip": "Stellt Leben wieder her.",
		"answer": "Kein Schaden zu erwarten – greif an, bevor sie sich erholt."},
	Type.FEINT: {"name": "Finte", "short": "Finte", "color": Color(0.8, 0.78, 0.9),
		"tip": "Einer von zwei Zügen – welcher, zeigt sich erst beim Zuschlagen.",
		"answer": "Schild deckt beide Möglichkeiten ab."},
	Type.SPECIAL: {"name": "Spezialzauber", "short": "Spezial", "color": Color(1.0, 0.45, 0.85),
		"tip": "Mächtiger Zauber mit eigener Wirkung.",
		"answer": "Schild fängt ihn ab, Bannen unterbricht ihn."},
	Type.STAGGER: {"name": "Taumelt", "short": "Taumelt", "color": Color(1.0, 0.78, 0.2),
		"tip": "Haltung gebrochen – der Zug fällt aus.",
		"answer": "Jetzt den Todesstoß setzen!"},
}


static func info(t: int) -> Dictionary:
	return INFO.get(t, INFO[Type.ATTACK])


static func color(t: int) -> Color:
	return info(t)["color"]


static func title(t: int) -> String:
	return info(t)["name"]


## Typ einer Gegner-Ansage (Zug aus EnemyLibrary)
static func of_move(move: Dictionary) -> int:
	match int(move.get("intent", -1)):
		I.SETUP: return Type.SETUP
		I.GUARD: return Type.DEFENSE
		I.HEAVY: return Type.HEAVY
		I.QUICK: return Type.QUICK
		I.FEINT: return Type.FEINT
		I.STAGGER: return Type.STAGGER
		I.SPECIAL: return Type.HEAL if move.has("heal") else Type.SPECIAL
	return Type.HEAL if move.has("heal") else Type.ATTACK


## Typ einer Zauberkarte des Spielers
static func of_card(c: SpellCard) -> int:
	if c.action_type >= 0:   # Gegnerzüge als Karte bringen ihren Typ mit
		return c.action_type
	match c.kind:
		K.SHIELD, K.PARRY, K.INTERRUPT: return Type.DEFENSE
		K.BUFF, K.SUMMON:
			for key: StringName in [&"empower", &"mana_next", &"mana_regen"]:
				if c.has_meta(key):
					return Type.SETUP   # bereitet den nächsten Zug vor
			return Type.BUFF
		K.HEAL: return Type.HEAL
	if c.trap:
		return Type.SETUP
	if c.extra_action:
		return Type.QUICK
	return Type.HEAVY if c.kind == K.FINISHER else Type.ATTACK


## Gegen welche Ansage ist diese Abwehrkarte gedacht? (-1: keine)
static func counters(c: SpellCard) -> int:
	if c.action_type >= 0:
		return -1
	match c.kind:
		K.PARRY: return Type.QUICK
		K.SHIELD: return Type.HEAVY
		K.INTERRUPT: return Type.SETUP
	return -1


## Kurzer Hilfetext für den Tooltip einer Karte
static func card_tip(c: SpellCard) -> String:
	var t := of_card(c)
	var lines: PackedStringArray = ["%s – %s" % [title(t), info(t)["tip"]]]
	if c.action_type >= 0:   # Gegnerzug: wie antworte ich?
		lines.append("Antwort: " + info(t)["answer"])
		return "\n".join(lines)
	if CardEffects.is_ultimate(c):
		lines.append("Ultimate: kostet kein Mana, braucht volle Energie (jede Karte lädt +%d)." % Battle.ENERGY_PER_CARD)
	match c.kind:
		K.PARRY:
			lines.append("Am besten gegen Schnellen Angriff: perfekte Parade (Konter bereit: nächster Angriff ×1,5). Gegen normale Angriffe halber Schaden, gegen Schwere kaum Schutz.")
		K.SHIELD:
			lines.append("Am besten gegen Schweren Angriff, Finte und Spezialzauber: fängt %d %% ab." % roundi(c.block * 100.0))
		K.INTERRUPT:
			lines.append("Am besten gegen Vorbereitung: bricht das Ausholen ab und füllt die Haltung stark.")
		K.FINISHER:
			lines.append("Nur möglich, wenn der Gegner taumelt.")
	lines.append_array(CardEffects.tip_lines(c))
	return "\n".join(lines)


## Tooltip im Stil des Spiels (für _make_custom_tooltip)
static func make_tooltip(text: String, accent := Color(0.93, 0.74, 0.32)) -> Control:
	var box := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.05, 0.09, 0.96)
	sb.border_color = accent
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(10)
	box.add_theme_stylebox_override("panel", sb)
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(300, 0)
	l.add_theme_font_size_override("font_size", 15)
	l.add_theme_color_override("font_color", Color(1, 0.97, 0.9))
	box.add_child(l)
	return box
