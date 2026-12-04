class_name SpellLibrary
## Alle Zauber der Spieler und die Auswahl (Loadout) je Klasse.

const K := SpellCard.Kind

## id: [Name, Schule, Mana, Art, Schaden, Haltung, große Zeile, Erklärung, Extras]
const CARDS := {
	# Feuer – Pyromant: Druck durch Brand, Explosionen und Fallen
	&"glutfunke": ["Glutfunke", &"feuer", 0, K.DAMAGE, 9, 10.0, "9 Schaden",
		"Basis-Zauber. Lädt 1 Mana auf.", {"mana_gain": 1}],
	&"feuerwoge": ["Feuerwoge", &"feuer", 1, K.DAMAGE, 14, 14.0, "14 Schaden",
		"Setzt den Gegner 3 Züge in Brand.", {"ignite": true}],
	&"detonation": ["Detonation", &"feuer", 2, K.DAMAGE, 16, 18.0, "16 Schaden",
		"Brennt der Gegner: +14 Schaden und viel Haltung.", {"bonus_burning": 14, "bonus_posture": 16.0}],
	&"glutfalle": ["Glutfalle", &"feuer", 1, K.DAMAGE, 0, 0.0, "Falle: 20 Schaden",
		"Explodiert am Ende des nächsten Zuges.", {"trap": true}],
	&"flammensturm": ["Flammensturm", &"feuer", 3, K.DAMAGE, 30, 28.0, "30 Schaden",
		"Gewaltiger Schlag. Setzt in Brand.", {"ignite": true}],
	&"glutklinge": ["Glutparade", &"feuer", 0, K.PARRY, 0, 0.0, "Parade",
		"Gegen Quick perfekt, gegen Normal halber Schaden.", {}],
	&"aschenschild": ["Aschenschild", &"feuer", 1, K.SHIELD, 0, 0.0, "Schild −75 %",
		"Hält auch Heavy und Mehrfachangriffe auf.", {}],
	&"funkenstoss": ["Funkenstoß", &"feuer", 1, K.INTERRUPT, 6, 8.0, "6 Schaden",
		"Unterbricht ein Setup: viel Haltung, +1 Mana.", {}],
	# Klinge – Duelist: Paraden, Konter, Momentum
	&"klingenhieb": ["Klingenhieb", &"klinge", 0, K.DAMAGE, 8, 10.0, "8 Schaden",
		"Basis-Zauber. Lädt 1 Mana auf.", {"mana_gain": 1}],
	&"ausfall": ["Ausfall", &"klinge", 1, K.DAMAGE, 13, 16.0, "13 Schaden",
		"Schneller Stoß. +1 Momentum.", {"momentum_gain": 1}],
	&"riposte": ["Riposte", &"klinge", 1, K.DAMAGE, 10, 14.0, "10 Schaden",
		"Mit „Konter bereit“: +12 Schaden.", {"bonus_counter": 12}],
	&"klingenwirbel": ["Klingenwirbel", &"klinge", 2, K.DAMAGE, 18, 24.0, "18 Schaden",
		"Bricht Haltung besonders gut.", {}],
	&"meisterhieb": ["Meisterhieb", &"klinge", 2, K.DAMAGE, 14, 12.0, "14 Schaden +8",
		"+8 Schaden je Momentum. Verbraucht alles.", {"bonus_momentum": 8, "bonus_momentum_posture": 6.0}],
	&"klingenparade": ["Klingenparade", &"klinge", 0, K.PARRY, 0, 0.0, "Meisterparade",
		"Normal −75 %, Heavy −50 %. Erfolg: +1 Momentum.",
		{"parry_normal": 0.25, "parry_heavy": 0.5, "momentum_gain": 1}],
	&"abwehrhaltung": ["Abwehrhaltung", &"klinge", 1, K.SHIELD, 0, 0.0, "Schild −75 %",
		"Hält auch Heavy und Mehrfachangriffe auf.", {}],
	&"klingenbrecher": ["Klingenbrecher", &"klinge", 1, K.INTERRUPT, 7, 10.0, "7 Schaden",
		"Unterbricht ein Setup: viel Haltung, +1 Mana.", {}],
	&"todesstoss": ["Todesstoß", &"feuer", 0, K.FINISHER, 45, 0.0, "45 Schaden",
		"Nur gegen taumelnde Gegner.", {}],
	# Leben – Heilung (für alle Schulen lernbar)
	&"bluetensegen": ["Blütensegen", &"leben", 2, K.HEAL, 25, 0.0, "+25 Leben",
		"Heilt dich selbst.", {}],
}

## 5 Klassen mit je 3 Spezialisierungen.
const CLASSES := [
	{"id": &"elementalist", "name": "Elementalist", "desc": "Elementare Magie, Offensive, Kontrolle",
		"color": Color(0.95, 0.42, 0.2), "specs": [&"pyromancer", &"cryomancer", &"stormcaller"]},
	{"id": &"spellblade", "name": "Spellblade", "desc": "Magischer Nahkampf, reaktiv",
		"color": Color(0.3, 0.6, 1.0), "specs": [&"duelist", &"arcblade", &"spellbreaker"]},
	{"id": &"arcanist", "name": "Arcanist", "desc": "Verändert die Kampfregeln",
		"color": Color(0.6, 0.5, 0.95), "specs": [&"chronomancer", &"voidbinder", &"aethermancer"]},
	{"id": &"mystic", "name": "Mystic", "desc": "Vorhersagen, Flüche, Risiko",
		"color": Color(0.9, 0.35, 0.55), "specs": [&"oracle", &"hexer", &"occultist"]},
	{"id": &"invoker", "name": "Invoker", "desc": "Beschwörungen, zusätzliche Einheiten",
		"color": Color(0.45, 0.75, 0.2), "specs": [&"beastcaller", &"necromancer", &"commander"]},
]

## Spezialisierungen. Spielbar ist, was einen "pool" hat: 8 Zauber,
## 6 davon kommen mit in den Kampf.
const SPECS := {
	&"pyromancer": {"name": "Pyromancer", "tags": "Feuer, Ignite, Burst", "school": &"feuer",
		"pool": [&"glutfunke", &"feuerwoge", &"detonation", &"glutfalle",
			&"flammensturm", &"glutklinge", &"aschenschild", &"funkenstoss"],
		"default": [&"glutfunke", &"feuerwoge", &"detonation",
			&"glutklinge", &"aschenschild", &"funkenstoss"]},
	&"cryomancer": {"name": "Cryomancer", "tags": "Eis, Verlangsamung, Kontrolle"},
	&"stormcaller": {"name": "Stormcaller", "tags": "Blitz, Tempo, Ketten"},
	&"duelist": {"name": "Duelist", "tags": "Paraden, Konter, Momentum", "school": &"klinge",
		"pool": [&"klingenhieb", &"ausfall", &"riposte", &"klingenwirbel",
			&"meisterhieb", &"klingenparade", &"abwehrhaltung", &"klingenbrecher"],
		"default": [&"klingenhieb", &"ausfall", &"riposte",
			&"meisterhieb", &"klingenparade", &"klingenbrecher"]},
	&"arcblade": {"name": "Arcblade", "tags": "Schwert plus Arkanmagie"},
	&"spellbreaker": {"name": "Spellbreaker", "tags": "Anti-Magie, Unterbrechen"},
	&"chronomancer": {"name": "Chronomancer", "tags": "Zeit, Zugreihenfolge"},
	&"voidbinder": {"name": "Voidbinder", "tags": "Leere, ungewöhnliche Kontrolle"},
	&"aethermancer": {"name": "Aethermancer", "tags": "Aether-Energie"},
	&"oracle": {"name": "Oracle", "tags": "Gegnerzüge vorhersehen"},
	&"hexer": {"name": "Hexer", "tags": "Flüche, Schwächungen"},
	&"occultist": {"name": "Occultist", "tags": "Riskante, starke Effekte"},
	&"beastcaller": {"name": "Beastcaller", "tags": "Magische Kreaturen"},
	&"necromancer": {"name": "Necromancer", "tags": "Untote"},
	&"commander": {"name": "Commander", "tags": "Verbündete koordinieren"},
}
const LOADOUT_SIZE := 6


static func make_card(id: StringName) -> SpellCard:
	var row: Array = CARDS[id]
	var c := SpellCard.new()
	c.id = id
	c.title = row[0]
	c.school = row[1]
	c.cost = row[2]
	c.kind = row[3]
	c.power = row[4]
	c.posture = row[5]
	c.effect = row[6]
	c.text = row[7]
	var extra: Dictionary = row[8]
	for key: String in extra:
		c.set(key, extra[key])
	return c


## Darf ein Magier der Schule "wizard_school" diesen Zauber benutzen?
## Lebenszauber sind für alle außerhalb der Lebensschule immer Heilzauber.
static func allowed_for(id: StringName, wizard_school: StringName) -> bool:
	var row: Array = CARDS[id]
	if row[1] == &"leben" and wizard_school != &"leben":
		return row[3] == K.HEAL
	return true


static func is_playable(spec: StringName) -> bool:
	return SPECS[spec].has("pool")


static func make_player(display_name: String, spec: StringName, hp: int, loadout: Array) -> Combatant:
	var info: Dictionary = SPECS[spec]
	var c := Combatant.new()
	c.display_name = display_name
	c.school = info["school"]
	c.subtitle = info["name"]
	c.portrait = spec
	c.max_hp = hp
	c.hp = hp
	c.potions = 1
	for id: StringName in loadout:
		if allowed_for(id, c.school):
			c.skills.append(make_card(id))
		else:
			push_error("Zauber %s ist für die Schule %s nicht erlaubt" % [id, c.school])
	return c
