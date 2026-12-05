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

## ---------------------------------------------------------------- Urwald der vier Lichtungen
## Zusätzliche Felder der Urwald-Züge:
##   "poison": n  – ein Treffer, der Schaden macht, vergiftet dich n Runden lang
##   "leech": f   – der Gegner heilt sich um den Anteil f des angerichteten Schadens
##   "phase": 2   – den Zug gibt es erst in Phase 2 (unter 50 % Leben)
## "male": true – Anrede in den Meldungen ("sein Zug", "Der … ist besiegt").

## Puglins: wild und körperlich – Hauer, Knüppel, Gift und Fallen.
const PUGLIN := {
	"name": "Puglin", "portrait": &"puglin_spaeher", "school": &"wildnis", "hp": 100, "male": true,
	"moves": [
		{"id": &"hauerstoss", "art": &"ausfall", "name": "Hauerstoß", "intent": Intent.QUICK, "dmg": 8, "weight": 3.0},
		{"id": &"knueppelhieb", "art": &"klingenhieb", "name": "Knüppelhieb", "intent": Intent.NORMAL, "dmg": 14, "weight": 3.0},
		{"id": &"giftpfeil", "art": &"dornenstich", "name": "Giftpfeil", "intent": Intent.QUICK, "dmg": 6, "poison": 3,
			"hint": "vergiftet bei Treffer – Parade wehrt ihn ganz ab", "weight": 2.5},
		{"id": &"schaedelspalter", "art": &"meisterhieb", "name": "Schädelspalter", "intent": Intent.HEAVY, "dmg": 25, "weight": 2.0},
		{"id": &"fallgrube", "art": &"wildwuchs", "name": "Fallgrube", "intent": Intent.SETUP, "weight": 2.0,
			"then": {"id": &"fangeisen", "art": &"wurzelzorn", "name": "Fangeisen schnappt zu",
				"intent": Intent.HEAVY, "dmg": 34, "poison": 2}},
		{"id": &"borstenfell", "art": &"rindenschild", "name": "Borstenfell", "intent": Intent.GUARD, "weight": 2.0},
		{"id": &"stampfen", "art": &"klingenwirbel", "name": "Wildes Stampfen", "intent": Intent.SPECIAL,
			"dmg": 7, "hits": 3, "hint": "3 Treffer – Parade hält nur den ersten auf", "weight": 1.5},
		{"id": &"kraeutersud", "art": &"bluetensegen", "name": "Kräutersud", "intent": Intent.SPECIAL, "heal": 15,
			"hint": "heilt sich – jetzt Druck machen", "weight": 1.2},
		{"id": &"geisterruf", "art": &"wildwuchs", "name": "Geisterruf", "intent": Intent.SETUP, "weight": 2.0,
			"then": {"id": &"ahnenzorn", "art": &"rankenhieb", "name": "Zorn der Ahnen",
				"intent": Intent.SPECIAL, "dmg": 13, "hits": 3, "hint": "3 Treffer – Schild fängt alle ab"}},
		{"id": &"hinterhalt", "art": &"riposte", "name": "Hinterhalt", "intent": Intent.FEINT,
			"options": [&"hauerstoss", &"schaedelspalter"], "weight": 1.5},
	],
}

## Imps: Feuer, Flüche und Tricks – Sprengsätze, Trugbilder, Lebensraub.
const IMP := {
	"name": "Imp", "portrait": &"imp_zuendler", "school": &"feuer", "hp": 100, "male": true,
	"moves": [
		{"id": &"krallenhieb", "art": &"glutklinge", "name": "Krallenhieb", "intent": Intent.QUICK, "dmg": 8, "weight": 3.0},
		{"id": &"stachelkeule", "art": &"funkenstoss", "name": "Stachelkeule", "intent": Intent.NORMAL, "dmg": 14, "weight": 3.0},
		{"id": &"hoellenhieb", "art": &"feuerwoge", "name": "Höllenhieb", "intent": Intent.HEAVY, "dmg": 26, "weight": 2.0},
		{"id": &"funkenregen", "art": &"glutfunke", "name": "Funkenregen", "intent": Intent.SPECIAL,
			"dmg": 5, "hits": 4, "hint": "4 Treffer – Parade hält nur den ersten auf", "weight": 1.8},
		{"id": &"schwefelbombe", "art": &"glutfalle", "name": "Lunte legen", "intent": Intent.SETUP, "weight": 2.2,
			"then": {"id": &"schwefelexplosion", "art": &"detonation", "name": "Schwefelbombe",
				"intent": Intent.HEAVY, "dmg": 38}},
		{"id": &"rauchschleier", "art": &"aschenschild", "name": "Rauchschleier", "intent": Intent.GUARD, "weight": 2.0},
		{"id": &"seelenraub", "art": &"glutklinge", "name": "Seelenraub", "intent": Intent.NORMAL, "dmg": 12, "leech": 1.0,
			"hint": "raubt Leben – Parade oder Schild schmälert den Raub", "weight": 1.6},
		{"id": &"truggestalt", "art": &"funkenstoss", "name": "Truggestalt", "intent": Intent.FEINT,
			"options": [&"krallenhieb", &"hoellenhieb"], "weight": 1.8},
		{"id": &"hoellenpforte", "art": &"glutfalle", "name": "Höllenpforte", "intent": Intent.SETUP, "phase": 2, "weight": 2.0,
			"then": {"id": &"inferno", "art": &"flammensturm", "name": "Inferno des Fürsten",
				"intent": Intent.SPECIAL, "dmg": 14, "hits": 3, "hint": "3 Treffer – Schild fängt alle ab"}},
	],
}

## ---------------------------------------------------------------- Hrimfjord
## Nordleute des Frostjarls: Äxte, Schildwall, Berserkerwut und Eisrunen.
const NORDMANN := {
	"name": "Nordmann", "portrait": &"fjordspaeher", "school": &"eis", "hp": 100, "male": true,
	"moves": [
		{"id": &"wurfaxt", "art": &"ausfall", "name": "Wurfaxt", "intent": Intent.QUICK, "dmg": 8, "weight": 3.0},
		{"id": &"schwerthieb", "art": &"klingenhieb", "name": "Schwerthieb", "intent": Intent.NORMAL, "dmg": 14, "weight": 3.0},
		{"id": &"schildbrecher", "art": &"meisterhieb", "name": "Schildbrecher", "intent": Intent.HEAVY, "dmg": 25, "weight": 2.0},
		{"id": &"schildwall", "art": &"abwehrhaltung", "name": "Schildwall", "intent": Intent.GUARD, "weight": 2.0},
		{"id": &"berserkerwut", "art": &"klingenwirbel", "name": "Berserkerwut", "intent": Intent.SPECIAL,
			"dmg": 7, "hits": 3, "hint": "3 Treffer – Parade hält nur den ersten auf", "weight": 1.5},
		{"id": &"eisrune", "art": &"klingenparade", "name": "Eisrune ritzen", "intent": Intent.SETUP, "weight": 2.0,
			"then": {"id": &"frostbann", "art": &"klingenbrecher", "name": "Frostbann",
				"intent": Intent.HEAVY, "dmg": 35}},
		{"id": &"methorn", "art": &"bluetensegen", "name": "Methorn", "intent": Intent.SPECIAL, "heal": 15,
			"hint": "trinkt Met und heilt sich – jetzt Druck machen", "weight": 1.0},
		{"id": &"taeuschung", "art": &"riposte", "name": "Täuschung", "intent": Intent.FEINT,
			"options": [&"wurfaxt", &"schildbrecher"], "weight": 1.5},
		{"id": &"frostbiss", "art": &"todesstoss", "name": "Frostbiss", "intent": Intent.NORMAL, "dmg": 12, "leech": 0.6,
			"hint": "die Kälte nährt ihn – Parade oder Schild schmälert den Raub", "weight": 1.4},
		{"id": &"walhallruf", "art": &"klingenwirbel", "name": "Ruf nach Walhall", "intent": Intent.SETUP, "phase": 2, "weight": 2.0,
			"then": {"id": &"jarlszorn", "art": &"meisterhieb", "name": "Zorn des Frostjarls",
				"intent": Intent.SPECIAL, "dmg": 14, "hits": 3, "hint": "3 Treffer – Schild fängt alle ab"}},
	],
}

## ---------------------------------------------------------------- Tempel von Shenlan
## Tempelkrieger des Donnerabts: Stab und Faust, Chi, Gewitterzauber.
const MOENCH := {
	"name": "Tempelkrieger", "portrait": &"bambuswaechter", "school": &"sturm", "hp": 100, "male": true,
	"moves": [
		{"id": &"stabstoss", "art": &"ausfall", "name": "Stabstoß", "intent": Intent.QUICK, "dmg": 8, "weight": 3.0},
		{"id": &"bambusstab", "art": &"klingenhieb", "name": "Bambusstab", "intent": Intent.NORMAL, "dmg": 14, "weight": 3.0},
		{"id": &"kranichtritt", "art": &"funkenstoss", "name": "Kranichtritt", "intent": Intent.NORMAL, "dmg": 13, "weight": 2.5},
		{"id": &"bergsturz", "art": &"meisterhieb", "name": "Bergsturz", "intent": Intent.HEAVY, "dmg": 25, "weight": 2.0},
		{"id": &"eiserne_haut", "art": &"abwehrhaltung", "name": "Eiserne Haut", "intent": Intent.GUARD, "weight": 2.0},
		{"id": &"hundert_schlaege", "art": &"klingenwirbel", "name": "Hundert Schläge", "intent": Intent.SPECIAL,
			"dmg": 5, "hits": 4, "hint": "4 Treffer – Parade hält nur den ersten auf", "weight": 1.6},
		{"id": &"chi_sammeln", "art": &"klingenparade", "name": "Chi sammeln", "intent": Intent.SETUP, "weight": 2.0,
			"then": {"id": &"donnerfaust", "art": &"klingenbrecher", "name": "Donnerfaust",
				"intent": Intent.HEAVY, "dmg": 35}},
		{"id": &"lotus", "art": &"bluetensegen", "name": "Lotusmeditation", "intent": Intent.SPECIAL, "heal": 15,
			"hint": "meditiert und heilt sich – jetzt Druck machen", "weight": 1.0},
		{"id": &"schattenschritt", "art": &"riposte", "name": "Schattenschritt", "intent": Intent.FEINT,
			"options": [&"stabstoss", &"bergsturz"], "weight": 1.5},
		{"id": &"donnerkuss", "art": &"glutklinge", "name": "Donnerkuss", "intent": Intent.NORMAL, "dmg": 12, "leech": 0.7,
			"hint": "der Blitz nährt sie – Parade oder Schild schmälert den Raub", "weight": 1.4},
		{"id": &"unsterblichenruf", "art": &"glutfunke", "name": "Ruf der Unsterblichen", "intent": Intent.SETUP, "phase": 2, "weight": 2.0,
			"then": {"id": &"himmelsdonner", "art": &"detonation", "name": "Himmelsdonner",
				"intent": Intent.SPECIAL, "dmg": 14, "hits": 3, "hint": "3 Treffer – Schild fängt alle ab"}},
	],
}

## Grunddaten nach Kennung ("base" in Expedition.ENEMIES_*).
const BASES := {&"lebenshexe": LEBENSHEXE, &"puglin": PUGLIN, &"imp": IMP, &"nordmann": NORDMANN, &"moench": MOENCH}


static func base(id: StringName) -> Dictionary:
	return BASES.get(id, LEBENSHEXE)


static func find_move(def: Dictionary, id: StringName) -> Dictionary:
	for m: Dictionary in def["moves"]:
		if m["id"] == id:
			return m
	return {}


static func intent_name(kind: int) -> String:
	return INTENTS[kind]["name"]


static func intent_color(kind: int) -> Color:
	return INTENTS[kind]["color"]
