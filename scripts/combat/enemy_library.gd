class_name EnemyLibrary
## Gegner und ihre Züge. Jeder Zug hat eine Ansage (Intent), die der Spieler
## vor seiner Antwort sieht.

enum Intent { QUICK, NORMAL, HEAVY, SETUP, GUARD, SPECIAL, FEINT, STAGGER }

const INTENTS := {
	Intent.QUICK: {"name": "Quick", "answer": "Antwort: Parade", "meaning": "schnell, schwach", "color": Color(0.25, 0.5, 1.0)},
	Intent.NORMAL: {"name": "Normal", "answer": "Antwort: Parade oder Schild", "meaning": "regulärer Angriff", "color": Color(0.3, 0.75, 0.35)},
	Intent.HEAVY: {"name": "Heavy", "answer": "Antwort: Schild", "meaning": "wuchtiger Schlag", "color": Color(0.9, 0.25, 0.2)},
	Intent.SETUP: {"name": "Setup", "answer": "Antwort: Unterbrechen", "meaning": "holt zu etwas Großem aus", "color": Color(0.6, 0.4, 1.0)},
	Intent.GUARD: {"name": "Guard", "answer": "Antwort: Haltung angreifen", "meaning": "blockt die Hälfte des Schadens", "color": Color(0.7, 0.72, 0.78)},
	Intent.SPECIAL: {"name": "Special", "answer": "Antwort: Schild", "meaning": "eigener Zug", "color": Color(0.95, 0.45, 0.3)},
	Intent.FEINT: {"name": "Finte", "answer": "Antwort: Schild ist sicher", "meaning": "unsicher, was genau kommt", "color": Color(0.95, 0.75, 0.25)},
	Intent.STAGGER: {"name": "Taumelt", "answer": "Jetzt den Todesstoß setzen!", "meaning": "Haltung gebrochen", "color": Color(1.0, 0.85, 0.3)},
}

## "art" = Kartenbild aus assets/cards/. Unter 50 % Leben beginnt Phase 2:
## 15 % mehr Schaden, und ihre Treffer vergiften.
const LEBENSHEXE := {
	"name": "Lebenshexe", "portrait": &"lebenshexe", "school": &"leben", "hp": 150,
	"moves": [
		{"id": &"dornenstich", "name": "Dornenstich", "intent": Intent.QUICK, "dmg": 7, "weight": 3.0},
		{"id": &"rankenhieb", "name": "Rankenhieb", "intent": Intent.NORMAL, "dmg": 13, "weight": 3.0},
		{"id": &"wurzelzorn", "name": "Wurzelzorn", "intent": Intent.HEAVY, "dmg": 24, "weight": 2.0},
		{"id": &"wildwuchs", "name": "Wildwuchs", "intent": Intent.SETUP, "weight": 2.0,
			"then": {"id": &"wurzelzorn_plus", "art": &"wurzelzorn", "name": "Entfesselter Wurzelzorn",
				"intent": Intent.HEAVY, "dmg": 36}},
		{"id": &"rindenschild", "name": "Rindenschild", "intent": Intent.GUARD, "weight": 2.0},
		{"id": &"dornenhagel", "art": &"dornenstich", "name": "Dornenhagel", "intent": Intent.SPECIAL,
			"dmg": 6, "hits": 3, "hint": "3 Treffer – Parade hält nur den ersten auf", "weight": 1.5},
		{"id": &"bluetensegen", "name": "Blütensegen", "intent": Intent.SPECIAL, "heal": 16,
			"hint": "heilt sich – jetzt Druck machen", "weight": 1.0},
		{"id": &"finte", "art": &"rankenhieb", "name": "Finte", "intent": Intent.FEINT,
			"options": [&"dornenstich", &"wurzelzorn"], "weight": 1.5},
	],
}


static func find_move(def: Dictionary, id: StringName) -> Dictionary:
	for m: Dictionary in def["moves"]:
		if m["id"] == id:
			return m
	return {}


static func intent_name(kind: int) -> String:
	return INTENTS[kind]["name"]


static func intent_color(kind: int) -> Color:
	return INTENTS[kind]["color"]
