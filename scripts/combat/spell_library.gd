class_name SpellLibrary
## Alle Zauber der Spieler und die Auswahl (Loadout) je Klasse.

const K := SpellCard.Kind

## id: [Name, Schule, Mana, Art, Schaden, Haltung, große Zeile, Erklärung, Extras]
##
## Mana (nach Honkai-Vorbild): Basis-Zauber kosten 0 und laden +1 Mana,
## Skills kosten 1, starke Skills 2. Parade, Schild und Unterbrechen kosten 0
## (sie kosten dich ja schon deinen Zug). Jede Karte macht EINE Sache.
## Die Ultimate jeder Spezialisierung ist fest (nicht im Loadout) und wird
## über Energie aufgeladen (siehe Battle.ENERGY_MAX).
const CARDS := {
	# Pyromancer
	&"glutfunke": ["Glutfunke", &"feuer", 0, K.DAMAGE, 9, 10.0, "9 Schaden",
		"Basis. +1 Mana.", {"mana_gain": 1}],
	&"feuerwoge": ["Feuerwoge", &"feuer", 1, K.DAMAGE, 12, 12.0, "12 Schaden",
		"Setzt 3 Züge in Brand.", {"ignite": true}],
	&"detonation": ["Detonation", &"feuer", 2, K.DAMAGE, 16, 18.0, "16 Schaden",
		"Brennt der Gegner: +14 Schaden.", {"bonus_burning": 14, "bonus_posture": 16.0}],
	&"glutfalle": ["Glutfalle", &"feuer", 1, K.DAMAGE, 0, 0.0, "Falle: 20 Schaden",
		"Explodiert im nächsten Zug.", {"trap": true}],
	&"glut_sammeln": ["Glut sammeln", &"feuer", 1, K.BUFF, 0, 0.0, "Nächster Angriff +12",
		"Setup: Dein nächster Angriff wird stärker.", {"empower": 12}],
	&"brandmal": ["Brandmal", &"feuer", 0, K.BUFF, 0, 0.0, "Setzt in Brand",
		"Setup: Gegner brennt 3 Züge.", {"ignite": true}],
	&"glutklinge": ["Glutparade", &"feuer", 0, K.PARRY, 0, 0.0, "Parade",
		"Gegen Quick perfekt.", {}],
	&"aschenschild": ["Aschenschild", &"feuer", 0, K.SHIELD, 0, 0.0, "Schild",
		"Fängt 75 % ab.", {}],
	&"funkenstoss": ["Funkenstoß", &"feuer", 0, K.INTERRUPT, 6, 8.0, "6 Schaden",
		"Unterbricht ein Setup.", {}],
	&"flammensturm": ["Flammensturm", &"feuer", 0, K.DAMAGE, 30, 28.0, "30 Schaden",
		"Ultimate. Setzt in Brand.", {"ultimate": true, "ignite": true}],
	# Cryomancer
	&"frostsplitter": ["Frostsplitter", &"eis", 0, K.DAMAGE, 8, 10.0, "8 Schaden",
		"Basis. +1 Mana.", {"mana_gain": 1}],
	&"eislanze": ["Eislanze", &"eis", 1, K.DAMAGE, 12, 14.0, "12 Schaden",
		"+1 Frost. Bei 3 Frost friert der Gegner ein.", {"frost": 1}],
	&"frostnova": ["Frostnova", &"eis", 2, K.DAMAGE, 8, 12.0, "8 Schaden",
		"+2 Frost.", {"frost": 2}],
	&"zersplittern": ["Zersplittern", &"eis", 2, K.DAMAGE, 10, 12.0, "10 Schaden +8",
		"+8 Schaden je Frost (verbraucht ihn).", {"bonus_frost": 8, "bonus_frost_posture": 8.0}],
	&"kaelteschwur": ["Kälteschwur", &"eis", 0, K.BUFF, 0, 0.0, "Nächster Zug +2 Mana",
		"Setup: Mana für den nächsten Zug.", {"mana_next": 2}],
	&"eisspiegel": ["Eisspiegel", &"eis", 0, K.PARRY, 0, 0.0, "Parade",
		"Gegen Quick perfekt.", {}],
	&"eiswall": ["Eiswall", &"eis", 0, K.SHIELD, 0, 0.0, "Schild",
		"Fängt 75 % ab.", {}],
	&"frostbiss": ["Frostbiss", &"eis", 0, K.INTERRUPT, 6, 8.0, "6 Schaden",
		"Unterbricht ein Setup.", {}],
	&"gletscherschlag": ["Gletscherschlag", &"eis", 0, K.DAMAGE, 26, 30.0, "26 Schaden",
		"Ultimate. Friert den Gegner sofort ein.", {"ultimate": true, "frost": 3}],
	# Stormcaller
	&"funkenschlag": ["Funkenschlag", &"sturm", 0, K.DAMAGE, 7, 8.0, "7 Schaden",
		"Basis. +1 Mana.", {"mana_gain": 1}],
	&"blitzschritt": ["Blitzschritt", &"sturm", 1, K.DAMAGE, 9, 10.0, "9 Schaden",
		"Schnell: du bist bald wieder dran.", {"extra_action": true}],
	&"kettenblitz": ["Kettenblitz", &"sturm", 1, K.DAMAGE, 5, 6.0, "3 × 5 Schaden",
		"Drei Treffer. +1 Ladung.", {"hits": 3, "momentum_gain": 1}],
	&"donnerkeil": ["Donnerkeil", &"sturm", 2, K.DAMAGE, 12, 12.0, "12 Schaden +7",
		"+7 Schaden je Ladung (verbraucht alle).", {"bonus_momentum": 7, "bonus_momentum_posture": 5.0}],
	&"aufladen": ["Aufladen", &"sturm", 1, K.BUFF, 0, 0.0, "+2 Ladung",
		"Buff: Ladung für den Donnerkeil.", {"momentum_gain": 2}],
	&"statikparade": ["Statikparade", &"sturm", 0, K.PARRY, 0, 0.0, "Parade",
		"Gegen Quick perfekt. Erfolg: +1 Ladung.", {"momentum_gain": 1}],
	&"blitzableiter": ["Blitzableiter", &"sturm", 0, K.SHIELD, 0, 0.0, "Schild",
		"Fängt 75 % ab.", {}],
	&"schockstoss": ["Schockstoß", &"sturm", 0, K.INTERRUPT, 6, 8.0, "6 Schaden",
		"Unterbricht ein Setup.", {}],
	&"gewittersturm": ["Gewittersturm", &"sturm", 0, K.DAMAGE, 8, 7.0, "4 × 8 Schaden",
		"Ultimate. Vier Blitze schlagen ein.", {"ultimate": true, "hits": 4}],
	# Duelist
	&"klingenhieb": ["Klingenhieb", &"klinge", 0, K.DAMAGE, 8, 10.0, "8 Schaden",
		"Basis. +1 Mana.", {"mana_gain": 1}],
	&"ausfall": ["Ausfall", &"klinge", 1, K.DAMAGE, 12, 16.0, "12 Schaden",
		"+1 Momentum.", {"momentum_gain": 1}],
	&"riposte": ["Riposte", &"klinge", 1, K.DAMAGE, 10, 14.0, "10 Schaden",
		"Mit „Konter bereit“: +12 Schaden.", {"bonus_counter": 12}],
	&"klingenwirbel": ["Klingenwirbel", &"klinge", 2, K.DAMAGE, 18, 26.0, "18 Schaden",
		"Bricht Haltung besonders gut.", {}],
	&"meisterhieb": ["Meisterhieb", &"klinge", 2, K.DAMAGE, 12, 12.0, "12 Schaden +8",
		"+8 Schaden je Momentum (verbraucht alle).", {"bonus_momentum": 8, "bonus_momentum_posture": 6.0}],
	&"kampfhaltung": ["Kampfhaltung", &"klinge", 1, K.BUFF, 0, 0.0, "+2 Momentum",
		"Buff: Momentum für den Meisterhieb.", {"momentum_gain": 2}],
	&"klingenparade": ["Klingenparade", &"klinge", 0, K.PARRY, 0, 0.0, "Meisterparade",
		"Normal −75 %, Heavy −50 %. Erfolg: +1 Momentum.", {"parry_normal": 0.25, "parry_heavy": 0.5, "momentum_gain": 1}],
	&"abwehrhaltung": ["Abwehrhaltung", &"klinge", 0, K.SHIELD, 0, 0.0, "Schild",
		"Fängt 75 % ab.", {}],
	&"klingenbrecher": ["Klingenbrecher", &"klinge", 0, K.INTERRUPT, 7, 10.0, "7 Schaden",
		"Unterbricht ein Setup.", {}],
	&"tausend_klingen": ["Tausend Klingen", &"klinge", 0, K.DAMAGE, 7, 6.0, "5 × 7 Schaden",
		"Ultimate. Fünf blitzschnelle Hiebe.", {"ultimate": true, "hits": 5}],
	# Arcblade
	&"runenhieb": ["Runenhieb", &"arkan", 0, K.DAMAGE, 8, 10.0, "8 Schaden",
		"Basis. +1 Mana.", {"mana_gain": 1}],
	&"arkanschnitt": ["Arkanschnitt", &"arkan", 1, K.DAMAGE, 12, 14.0, "12 Schaden",
		"+1 Rune.", {"momentum_gain": 1}],
	&"runenentladung": ["Runenentladung", &"arkan", 2, K.DAMAGE, 10, 10.0, "10 Schaden +9",
		"+9 Schaden je Rune (verbraucht alle).", {"bonus_momentum": 9, "bonus_momentum_posture": 6.0}],
	&"zauberklinge": ["Zauberklinge", &"arkan", 1, K.BUFF, 0, 0.0, "+2 Runen",
		"Buff: Runen für die Entladung.", {"momentum_gain": 2}],
	&"klingenweihe": ["Klingenweihe", &"arkan", 1, K.BUFF, 0, 0.0, "Nächster Angriff +10",
		"Setup: Dein nächster Angriff wird stärker.", {"empower": 10}],
	&"spiegelparade": ["Spiegelparade", &"arkan", 0, K.PARRY, 0, 0.0, "Parade",
		"Wirft 50 % des Angriffs zurück.", {"reflect": 0.5}],
	&"runenschild": ["Runenschild", &"arkan", 0, K.SHIELD, 0, 0.0, "Schild",
		"Fängt 75 % ab.", {}],
	&"bannschnitt": ["Bannschnitt", &"arkan", 0, K.INTERRUPT, 7, 10.0, "7 Schaden",
		"Unterbricht ein Setup.", {}],
	&"arkanwelle": ["Arkanwelle", &"arkan", 0, K.DAMAGE, 30, 30.0, "30 Schaden",
		"Ultimate. Weite Klingenwelle aus Arkanfeuer.", {"ultimate": true}],
	# Spellbreaker
	&"bannhieb": ["Bannhieb", &"bann", 0, K.DAMAGE, 8, 10.0, "8 Schaden",
		"Basis. +1 Mana.", {"mana_gain": 1}],
	&"schweigesiegel": ["Schweigesiegel", &"bann", 1, K.DAMAGE, 6, 8.0, "6 Schaden",
		"Schweigen 3 Züge: kein Setup, kein Special.", {"silence": 3}],
	&"antimagie": ["Antimagie", &"bann", 2, K.DAMAGE, 14, 16.0, "14 Schaden",
		"Bei Setup- oder Special-Ansage: +14.", {"bonus_vs_magic": 14}],
	&"manaraub": ["Manaraub", &"bann", 1, K.DAMAGE, 9, 10.0, "9 Schaden",
		"+2 Mana.", {"mana_gain": 2}],
	&"konzentration": ["Konzentration", &"bann", 0, K.BUFF, 0, 0.0, "Nächster Zug +2 Mana",
		"Setup: Mana für den nächsten Zug.", {"mana_next": 2}],
	&"bannparade": ["Bannparade", &"bann", 0, K.PARRY, 0, 0.0, "Parade",
		"Gegen Quick perfekt.", {}],
	&"bannschild": ["Bannschild", &"bann", 0, K.SHIELD, 0, 0.0, "Schild",
		"Fängt 75 % ab.", {}],
	&"magiebruch": ["Magiebruch", &"bann", 0, K.INTERRUPT, 8, 12.0, "8 Schaden",
		"Unterbricht Setup und Special.", {"dispel": true}],
	&"zauberbrecher": ["Zauberbrecher", &"bann", 0, K.DAMAGE, 30, 30.0, "30 Schaden",
		"Ultimate. Durchbricht jede Deckung.", {"ultimate": true, "pierce": true}],
	# Chronomancer
	&"sekundenschlag": ["Sekundenschlag", &"zeit", 0, K.DAMAGE, 8, 10.0, "8 Schaden",
		"Basis. +1 Mana.", {"mana_gain": 1}],
	&"zeitsprung": ["Zeitsprung", &"zeit", 1, K.DAMAGE, 10, 12.0, "10 Schaden",
		"Schnell: du bist bald wieder dran.", {"extra_action": true}],
	&"echo": ["Echo", &"zeit", 1, K.DAMAGE, 10, 14.0, "Echo",
		"Wiederholt deinen letzten Treffer (mind. 10).", {"echo": true}],
	&"zeitumkehr": ["Zeitumkehr", &"zeit", 2, K.HEAL, 15, 0.0, "Rückgängig",
		"Heilt den letzten Gegnertreffer (mind. 15).", {"rewind": true}],
	&"zeitschleife": ["Zeitschleife", &"zeit", 1, K.BUFF, 0, 0.0, "Nächster Zug +3 Mana",
		"Setup: Mana für den nächsten Zug.", {"mana_next": 3}],
	&"zeitparade": ["Zeitparade", &"zeit", 0, K.PARRY, 0, 0.0, "Parade",
		"Gegen Quick perfekt.", {}],
	&"zeitblase": ["Zeitblase", &"zeit", 0, K.SHIELD, 0, 0.0, "Schild",
		"Fängt 75 % ab.", {}],
	&"zeitriss": ["Zeitriss", &"zeit", 0, K.INTERRUPT, 6, 8.0, "6 Schaden",
		"Unterbricht ein Setup.", {}],
	&"stillstand": ["Stillstand", &"zeit", 0, K.DAMAGE, 16, 16.0, "16 Schaden",
		"Ultimate. Wirft den Gegner auf der Zeitleiste zurück.", {"ultimate": true, "stop_time": true}],
	# Voidbinder
	&"leerenfunke": ["Leerenfunke", &"leere", 0, K.DAMAGE, 8, 10.0, "8 Schaden",
		"Basis. +1 Mana.", {"mana_gain": 1}],
	&"sog": ["Sog", &"leere", 1, K.DAMAGE, 4, 30.0, "Haltung +30",
		"Saugt viel Haltung ab.", {}],
	&"leerenmal": ["Leerenmal", &"leere", 1, K.DAMAGE, 6, 8.0, "6 Schaden",
		"Mal 3 Züge: Treffer bauen 50 % mehr Haltung auf.", {"mark": 3}],
	&"verschlingen": ["Verschlingen", &"leere", 2, K.DAMAGE, 14, 14.0, "14 Schaden",
		"Heilt dich um 50 % des Schadens.", {"lifesteal": 0.5}],
	&"leerenbund": ["Leerenbund", &"leere", 1, K.BUFF, 0, 0.0, "Schwäche 3 Züge",
		"Buff: Gegner macht 30 % weniger Schaden.", {"weaken": 3}],
	&"leerenparade": ["Leerenparade", &"leere", 0, K.PARRY, 0, 0.0, "Parade",
		"Gegen Quick perfekt.", {}],
	&"leerenspiegel": ["Leerenspiegel", &"leere", 1, K.SHIELD, 0, 0.0, "Zurückwerfen",
		"Halber Schaden – der volle Angriff trifft den Gegner.", {"block": 0.5, "reflect": 1.0}],
	&"leerenfessel": ["Leerenfessel", &"leere", 0, K.INTERRUPT, 6, 8.0, "6 Schaden",
		"Unterbricht ein Setup.", {}],
	&"riss": ["Leerenriss", &"leere", 0, K.DAMAGE, 22, 45.0, "22 Schaden",
		"Ultimate. Reißt die Haltung auf.", {"ultimate": true}],
	# Aethermancer
	&"aetherfunke": ["Aetherfunke", &"aether", 0, K.DAMAGE, 6, 8.0, "6 Schaden",
		"Basis. +2 Mana.", {"mana_gain": 2}],
	&"aetherlanze": ["Aetherlanze", &"aether", 1, K.DAMAGE, 13, 14.0, "13 Schaden",
		"Gebündelte Aether-Energie.", {}],
	&"aetherstrahl": ["Aetherstrahl", &"aether", 2, K.DAMAGE, 6, 6.0, "6 Schaden +5",
		"+5 Schaden je übrigem Mana (verbraucht alles).", {"bonus_mana": 5, "bonus_mana_posture": 5.0}],
	&"aetherquelle": ["Aetherquelle", &"aether", 1, K.BUFF, 0, 0.0, "+1 Mana je Zug",
		"Setup: 4 Züge lang +1 Mana zu Zugbeginn.", {"mana_regen": 4}],
	&"ueberladung": ["Überladung", &"aether", 1, K.BUFF, 0, 0.0, "Nächster Angriff +12",
		"Setup: Dein nächster Angriff wird stärker.", {"empower": 12}],
	&"aetherparade": ["Aetherparade", &"aether", 0, K.PARRY, 0, 0.0, "Parade",
		"Gegen Quick perfekt.", {}],
	&"aetherbarriere": ["Aetherbarriere", &"aether", 0, K.SHIELD, 0, 0.0, "Schild",
		"Fängt 75 % ab. Dabei +1 Mana.", {"absorb_mana": 1}],
	&"aetherstoss": ["Aetherstoß", &"aether", 0, K.INTERRUPT, 6, 8.0, "6 Schaden",
		"Unterbricht ein Setup.", {}],
	&"aethernova": ["Aethernova", &"aether", 0, K.DAMAGE, 34, 30.0, "34 Schaden",
		"Ultimate. Explosion aus reinem Aether.", {"ultimate": true}],
	# Oracle
	&"sehergriff": ["Sehergriff", &"schicksal", 0, K.DAMAGE, 8, 10.0, "8 Schaden",
		"Basis. +1 Mana.", {"mana_gain": 1}],
	&"omen": ["Omen", &"schicksal", 1, K.DAMAGE, 11, 14.0, "11 Schaden",
		"Ignoriert Deckung.", {"pierce": true}],
	&"schicksalsschlag": ["Schicksalsschlag", &"schicksal", 2, K.DAMAGE, 12, 12.0, "12 Schaden +9",
		"+9 Schaden je Einsicht (verbraucht alle).", {"bonus_momentum": 9, "bonus_momentum_posture": 6.0}],
	&"vorsehung": ["Vorsehung", &"schicksal", 1, K.BUFF, 0, 0.0, "Finten durchschauen",
		"Buff: 4 Züge lang siehst du, was hinter Finten steckt.", {"foresight": 4}],
	&"meditation": ["Meditation", &"schicksal", 1, K.BUFF, 0, 0.0, "+2 Einsicht",
		"Buff: Einsicht für den Schicksalsschlag.", {"momentum_gain": 2}],
	&"vorahnung": ["Vorahnung", &"schicksal", 0, K.PARRY, 0, 0.0, "Parade",
		"Richtig gelesen (Quick): +1 Einsicht.", {"read_gain": 1}],
	&"schicksalsschild": ["Schicksalsschild", &"schicksal", 0, K.SHIELD, 0, 0.0, "Schild",
		"Richtig gelesen (Heavy, Special, Finte): +1 Einsicht.", {"read_gain": 1}],
	&"weissagung": ["Weissagung", &"schicksal", 0, K.INTERRUPT, 6, 8.0, "6 Schaden",
		"Unterbricht ein Setup: +1 Einsicht.", {"read_gain": 1}],
	&"prophezeiung": ["Prophezeiung", &"schicksal", 0, K.DAMAGE, 30, 28.0, "30 Schaden",
		"Ultimate. Was kommen muss, kommt.", {"ultimate": true}],
	# Hexer
	&"fluchfunke": ["Fluchfunke", &"fluch", 0, K.DAMAGE, 7, 8.0, "7 Schaden",
		"Basis. +1 Mana.", {"mana_gain": 1}],
	&"schwaechefluch": ["Schwächefluch", &"fluch", 1, K.DAMAGE, 6, 10.0, "6 Schaden",
		"Schwäche 3 Züge: −30 % Gegnerschaden.", {"weaken": 3}],
	&"fluchwelle": ["Fluchwelle", &"fluch", 1, K.DAMAGE, 8, 10.0, "8 Schaden",
		"+2 Fluch. Jeder Fluch: 2 Schaden am Zugende.", {"curse": 2}],
	&"seelenernte": ["Seelenernte", &"fluch", 2, K.DAMAGE, 8, 14.0, "8 Schaden +7",
		"+7 Schaden je Fluch (verbraucht alle).", {"bonus_curse": 7}],
	&"hexenzirkel": ["Hexenzirkel", &"fluch", 1, K.BUFF, 0, 0.0, "+3 Fluch",
		"Buff: Flüche schaden am Ende jedes Zuges.", {"curse": 3}],
	&"hexenparade": ["Hexenparade", &"fluch", 0, K.PARRY, 0, 0.0, "Parade",
		"Gegen Quick perfekt.", {}],
	&"knochenschild": ["Knochenschild", &"fluch", 0, K.SHIELD, 0, 0.0, "Schild",
		"Fängt 75 % ab.", {}],
	&"bannfluch": ["Bannfluch", &"fluch", 0, K.INTERRUPT, 6, 8.0, "6 Schaden",
		"Unterbricht ein Setup.", {}],
	&"verderben": ["Verderben", &"fluch", 0, K.DAMAGE, 22, 22.0, "22 Schaden",
		"Ultimate. Belegt mit 4 Flüchen.", {"ultimate": true, "curse": 4}],
	# Occultist
	&"blutfunke": ["Blutfunke", &"blut", 0, K.DAMAGE, 10, 11.0, "10 Schaden",
		"Basis. +1 Mana.", {"mana_gain": 1}],
	&"opferklinge": ["Opferklinge", &"blut", 1, K.DAMAGE, 24, 22.0, "24 Schaden",
		"Kostet 6 Leben.", {"hp_cost": 6}],
	&"schicksalswurf": ["Schicksalswurf", &"blut", 1, K.DAMAGE, 16, 16.0, "16 Schaden?",
		"50 %: doppelter Schaden, sonst halber.", {"gamble": true}],
	&"blutrausch": ["Blutrausch", &"blut", 2, K.DAMAGE, 16, 14.0, "16 Schaden",
		"Heilt dich um 60 % des Schadens.", {"lifesteal": 0.6}],
	&"blutpakt": ["Blutpakt", &"blut", 0, K.BUFF, 0, 0.0, "+3 Mana",
		"Kostet 8 Leben.", {"mana_gain": 3, "hp_cost": 8}],
	&"blutopfer": ["Blutopfer", &"blut", 0, K.BUFF, 0, 0.0, "Nächster Angriff +16",
		"Setup. Kostet 6 Leben.", {"empower": 16, "hp_cost": 6}],
	&"blutparade": ["Blutparade", &"blut", 0, K.PARRY, 0, 0.0, "Parade",
		"Gegen Quick perfekt.", {}],
	&"blutschild": ["Blutschild", &"blut", 0, K.SHIELD, 0, 0.0, "Schild",
		"Fängt 75 % ab.", {}],
	&"blutbann": ["Blutbann", &"blut", 0, K.INTERRUPT, 6, 8.0, "6 Schaden",
		"Unterbricht ein Setup.", {}],
	&"dunkles_ritual": ["Dunkles Ritual", &"blut", 0, K.DAMAGE, 44, 38.0, "44 Schaden",
		"Ultimate. Kostet 10 Leben.", {"ultimate": true, "hp_cost": 10}],
	# Beastcaller
	&"krallenhieb": ["Krallenhieb", &"wildnis", 0, K.DAMAGE, 8, 10.0, "8 Schaden",
		"Basis. +1 Mana.", {"mana_gain": 1}],
	&"wolfsruf": ["Wolfsruf", &"wildnis", 1, K.SUMMON, 0, 0.0, "Wolf: 7 je Zug",
		"Handelt 3-mal selbst auf der Zeitleiste.", {"summon": &"wolf"}],
	&"baerenruf": ["Bärenruf", &"wildnis", 2, K.SUMMON, 0, 0.0, "Bär: 8 je Zug",
		"3 eigene Züge, fängt 30 % Schaden ab.", {"summon": &"baer"}],
	&"falkenruf": ["Falkenruf", &"wildnis", 1, K.SUMMON, 0, 0.0, "Falke: Haltung",
		"3 eigene Züge: 5 Schaden, viel Haltung.", {"summon": &"falke"}],
	&"rudelangriff": ["Rudelangriff", &"wildnis", 2, K.DAMAGE, 12, 14.0, "12 Schaden +8",
		"+8 Schaden je Kreatur an deiner Seite.", {"bonus_per_ally": 8}],
	&"instinkt": ["Instinkt", &"wildnis", 1, K.BUFF, 0, 0.0, "Kreaturen +3",
		"Buff: Kreaturen machen dauerhaft mehr Schaden.", {"ally_buff": 3}],
	&"wildparade": ["Wildparade", &"wildnis", 0, K.PARRY, 0, 0.0, "Parade",
		"Gegen Quick perfekt.", {}],
	&"rindenhaut": ["Rindenhaut", &"wildnis", 0, K.SHIELD, 0, 0.0, "Schild",
		"Fängt 75 % ab.", {}],
	&"fauchen": ["Fauchen", &"wildnis", 0, K.INTERRUPT, 6, 8.0, "6 Schaden",
		"Unterbricht ein Setup.", {}],
	&"urgewalt": ["Urgewalt", &"wildnis", 0, K.DAMAGE, 24, 24.0, "24 Schaden",
		"Ultimate. Alle Kreaturen greifen mit an.", {"ultimate": true, "rally": true}],
	# Necromancer
	&"grabeskaelte": ["Grabeskälte", &"tod", 0, K.DAMAGE, 9, 10.0, "9 Schaden",
		"Basis. +1 Mana.", {"mana_gain": 1}],
	&"skelett": ["Skelett erheben", &"tod", 1, K.SUMMON, 0, 0.0, "Skelett: 8 je Zug",
		"Handelt 4-mal selbst auf der Zeitleiste.", {"summon": &"skelett"}],
	&"knochenwall": ["Knochenwall", &"tod", 2, K.SUMMON, 0, 0.0, "−50 % Schaden",
		"Fängt die Hälfte ab, hält 3 eigene Züge.", {"summon": &"knochenwall"}],
	&"lebensentzug": ["Lebensentzug", &"tod", 1, K.DAMAGE, 12, 12.0, "12 Schaden",
		"Heilt dich um 60 % des Schadens.", {"lifesteal": 0.6}],
	&"seelenfeuer": ["Seelenfeuer", &"tod", 2, K.DAMAGE, 12, 14.0, "12 Schaden +9",
		"+9 Schaden je Untotem an deiner Seite.", {"bonus_per_ally": 9}],
	&"knochenmacht": ["Knochenmacht", &"tod", 1, K.BUFF, 0, 0.0, "Untote +3",
		"Buff: Untote machen dauerhaft mehr Schaden.", {"ally_buff": 3}],
	&"totenparade": ["Totenparade", &"tod", 0, K.PARRY, 0, 0.0, "Parade",
		"Gegen Quick perfekt.", {}],
	&"grabschild": ["Grabschild", &"tod", 0, K.SHIELD, 0, 0.0, "Schild",
		"Fängt 75 % ab.", {}],
	&"seelenriss": ["Seelenriss", &"tod", 0, K.INTERRUPT, 6, 8.0, "6 Schaden",
		"Unterbricht ein Setup.", {}],
	&"todeshauch": ["Todeshauch", &"tod", 0, K.DAMAGE, 26, 24.0, "26 Schaden",
		"Ultimate. Schwäche 3 Züge.", {"ultimate": true, "weaken": 3}],
	# Commander
	&"befehlshieb": ["Befehlshieb", &"befehl", 0, K.DAMAGE, 8, 10.0, "8 Schaden",
		"Basis. +1 Mana.", {"mana_gain": 1}],
	&"soldat": ["Soldat rufen", &"befehl", 1, K.SUMMON, 0, 0.0, "Soldat: 6 je Zug",
		"Handelt 3-mal selbst auf der Zeitleiste.", {"summon": &"soldat"}],
	&"schildtraeger": ["Schildträger", &"befehl", 2, K.SUMMON, 0, 0.0, "−40 % Schaden",
		"4 eigene Züge: fängt 40 % ab, greift an.", {"summon": &"schildtraeger"}],
	&"bogenschuetze": ["Bogenschütze", &"befehl", 1, K.SUMMON, 0, 0.0, "Pfeile: 8 je Zug",
		"Handelt 3-mal selbst auf der Zeitleiste.", {"summon": &"bogenschuetze"}],
	&"angriffsbefehl": ["Angriffsbefehl", &"befehl", 1, K.BUFF, 0, 0.0, "Alle greifen an",
		"Deine Verbündeten greifen sofort zusätzlich an.", {"rally": true}],
	&"schlachtruf": ["Schlachtruf", &"befehl", 1, K.BUFF, 0, 0.0, "Verbündete +3",
		"Buff: Verbündete machen dauerhaft mehr Schaden.", {"ally_buff": 3}],
	&"feldherrnparade": ["Feldherrnparade", &"befehl", 0, K.PARRY, 0, 0.0, "Parade",
		"Gegen Quick perfekt.", {}],
	&"feldschild": ["Feldschild", &"befehl", 0, K.SHIELD, 0, 0.0, "Schild",
		"Fängt 75 % ab.", {}],
	&"befehlsstoss": ["Befehlsstoß", &"befehl", 0, K.INTERRUPT, 6, 8.0, "6 Schaden",
		"Unterbricht ein Setup.", {}],
	&"generalangriff": ["Generalangriff", &"befehl", 0, K.DAMAGE, 20, 20.0, "20 Schaden",
		"Ultimate. Alle Verbündeten greifen mit an.", {"ultimate": true, "rally": true}],
	# für alle
	&"todesstoss": ["Todesstoß", &"feuer", 0, K.FINISHER, 45, 0.0, "45 Schaden",
		"Nur gegen taumelnde Gegner.", {}],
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

## Spezialisierungen. Spielbar ist, was einen "pool" hat. Aus dem Pool kommen
## LOADOUT_SIZE Zauber mit in den Kampf, dazu immer die "ultimate".
## "stack": Name der Stapel (Momentum, Ladung …).
const SPECS := {
	&"pyromancer": {"name": "Pyromancer", "tags": "Feuer, Ignite, Burst", "school": &"feuer", "ultimate": &"flammensturm",
		"pool": [&"glutfunke", &"feuerwoge", &"detonation", &"glutfalle", &"glut_sammeln", &"brandmal", &"glutklinge", &"aschenschild", &"funkenstoss"],
		"default": [&"glutfunke", &"feuerwoge", &"detonation", &"glutklinge", &"aschenschild"]},
	&"cryomancer": {"name": "Cryomancer", "tags": "Eis, Verlangsamung, Kontrolle", "school": &"eis", "ultimate": &"gletscherschlag",
		"pool": [&"frostsplitter", &"eislanze", &"frostnova", &"zersplittern", &"kaelteschwur", &"eisspiegel", &"eiswall", &"frostbiss"],
		"default": [&"frostsplitter", &"eislanze", &"zersplittern", &"eisspiegel", &"eiswall"]},
	&"stormcaller": {"name": "Stormcaller", "tags": "Blitz, Tempo, Ketten", "school": &"sturm", "stack": "Ladung", "ultimate": &"gewittersturm",
		"pool": [&"funkenschlag", &"blitzschritt", &"kettenblitz", &"donnerkeil", &"aufladen", &"statikparade", &"blitzableiter", &"schockstoss"],
		"default": [&"funkenschlag", &"kettenblitz", &"donnerkeil", &"statikparade", &"blitzableiter"]},
	&"duelist": {"name": "Duelist", "tags": "Paraden, Konter, Momentum", "school": &"klinge", "stack": "Momentum", "ultimate": &"tausend_klingen",
		"pool": [&"klingenhieb", &"ausfall", &"riposte", &"klingenwirbel", &"meisterhieb", &"kampfhaltung", &"klingenparade", &"abwehrhaltung", &"klingenbrecher"],
		"default": [&"klingenhieb", &"ausfall", &"meisterhieb", &"klingenparade", &"abwehrhaltung"]},
	&"arcblade": {"name": "Arcblade", "tags": "Schwert plus Arkanmagie", "school": &"arkan", "stack": "Runen", "ultimate": &"arkanwelle",
		"pool": [&"runenhieb", &"arkanschnitt", &"runenentladung", &"zauberklinge", &"klingenweihe", &"spiegelparade", &"runenschild", &"bannschnitt"],
		"default": [&"runenhieb", &"arkanschnitt", &"runenentladung", &"spiegelparade", &"runenschild"]},
	&"spellbreaker": {"name": "Spellbreaker", "tags": "Anti-Magie, Unterbrechen", "school": &"bann", "ultimate": &"zauberbrecher",
		"pool": [&"bannhieb", &"schweigesiegel", &"antimagie", &"manaraub", &"konzentration", &"bannparade", &"bannschild", &"magiebruch"],
		"default": [&"bannhieb", &"antimagie", &"magiebruch", &"bannparade", &"bannschild"]},
	&"chronomancer": {"name": "Chronomancer", "tags": "Zeit, Zugreihenfolge", "school": &"zeit", "ultimate": &"stillstand",
		"pool": [&"sekundenschlag", &"zeitsprung", &"echo", &"zeitumkehr", &"zeitschleife", &"zeitparade", &"zeitblase", &"zeitriss"],
		"default": [&"sekundenschlag", &"zeitsprung", &"echo", &"zeitparade", &"zeitblase"]},
	&"voidbinder": {"name": "Voidbinder", "tags": "Leere, ungewöhnliche Kontrolle", "school": &"leere", "ultimate": &"riss",
		"pool": [&"leerenfunke", &"sog", &"leerenmal", &"verschlingen", &"leerenbund", &"leerenparade", &"leerenspiegel", &"leerenfessel"],
		"default": [&"leerenfunke", &"sog", &"leerenmal", &"leerenparade", &"leerenspiegel"]},
	&"aethermancer": {"name": "Aethermancer", "tags": "Aether-Energie", "school": &"aether", "ultimate": &"aethernova",
		"pool": [&"aetherfunke", &"aetherlanze", &"aetherstrahl", &"aetherquelle", &"ueberladung", &"aetherparade", &"aetherbarriere", &"aetherstoss"],
		"default": [&"aetherfunke", &"aetherlanze", &"aetherstrahl", &"aetherparade", &"aetherbarriere"]},
	&"oracle": {"name": "Oracle", "tags": "Gegnerzüge vorhersehen", "school": &"schicksal", "stack": "Einsicht", "ultimate": &"prophezeiung",
		"pool": [&"sehergriff", &"omen", &"schicksalsschlag", &"vorsehung", &"meditation", &"vorahnung", &"schicksalsschild", &"weissagung"],
		"default": [&"sehergriff", &"schicksalsschlag", &"vorahnung", &"schicksalsschild", &"weissagung"]},
	&"hexer": {"name": "Hexer", "tags": "Flüche, Schwächungen", "school": &"fluch", "ultimate": &"verderben",
		"pool": [&"fluchfunke", &"schwaechefluch", &"fluchwelle", &"seelenernte", &"hexenzirkel", &"hexenparade", &"knochenschild", &"bannfluch"],
		"default": [&"fluchfunke", &"fluchwelle", &"seelenernte", &"hexenparade", &"knochenschild"]},
	&"occultist": {"name": "Occultist", "tags": "Riskante, starke Effekte", "school": &"blut", "ultimate": &"dunkles_ritual",
		"pool": [&"blutfunke", &"opferklinge", &"schicksalswurf", &"blutrausch", &"blutpakt", &"blutopfer", &"blutparade", &"blutschild", &"blutbann"],
		"default": [&"blutfunke", &"opferklinge", &"blutrausch", &"blutparade", &"blutschild"]},
	&"beastcaller": {"name": "Beastcaller", "tags": "Magische Kreaturen", "school": &"wildnis", "ultimate": &"urgewalt",
		"pool": [&"krallenhieb", &"wolfsruf", &"baerenruf", &"falkenruf", &"rudelangriff", &"instinkt", &"wildparade", &"rindenhaut", &"fauchen"],
		"default": [&"krallenhieb", &"wolfsruf", &"baerenruf", &"wildparade", &"rindenhaut"]},
	&"necromancer": {"name": "Necromancer", "tags": "Untote", "school": &"tod", "ultimate": &"todeshauch",
		"pool": [&"grabeskaelte", &"skelett", &"knochenwall", &"lebensentzug", &"seelenfeuer", &"knochenmacht", &"totenparade", &"grabschild", &"seelenriss"],
		"default": [&"grabeskaelte", &"skelett", &"lebensentzug", &"totenparade", &"grabschild"]},
	&"commander": {"name": "Commander", "tags": "Verbündete koordinieren", "school": &"befehl", "ultimate": &"generalangriff",
		"pool": [&"befehlshieb", &"soldat", &"schildtraeger", &"bogenschuetze", &"angriffsbefehl", &"schlachtruf", &"feldherrnparade", &"feldschild", &"befehlsstoss"],
		"default": [&"befehlshieb", &"soldat", &"angriffsbefehl", &"feldherrnparade", &"feldschild"]},
}

## Beschwörungen (Invoker). Greifen am Ende jedes Zuges an; "guard" fängt
## diesen Anteil des gegnerischen Schadens ab, solange sie da sind.
const ALLIES := {
	&"wolf": {"name": "Wolf", "dmg": 7, "posture": 8.0, "tempo": 85, "turns": 3, "color": Color(0.75, 0.85, 0.5)},
	&"baer": {"name": "Bär", "dmg": 8, "posture": 10.0, "tempo": 100, "turns": 3, "guard": 0.3, "color": Color(0.7, 0.5, 0.3)},
	&"falke": {"name": "Falke", "dmg": 5, "posture": 18.0, "tempo": 80, "turns": 3, "color": Color(0.9, 0.85, 0.6)},
	&"skelett": {"name": "Skelett", "dmg": 8, "posture": 8.0, "tempo": 95, "turns": 4, "color": Color(0.85, 0.9, 0.8)},
	&"knochenwall": {"name": "Knochenwall", "dmg": 0, "posture": 0.0, "tempo": 95, "turns": 3, "guard": 0.5, "color": Color(0.8, 0.8, 0.7)},
	&"soldat": {"name": "Soldat", "dmg": 6, "posture": 10.0, "tempo": 85, "turns": 3, "color": Color(0.9, 0.75, 0.45)},
	&"schildtraeger": {"name": "Schildträger", "dmg": 3, "posture": 6.0, "tempo": 100, "turns": 4, "guard": 0.4, "color": Color(0.7, 0.75, 0.85)},
	&"bogenschuetze": {"name": "Bogenschütze", "dmg": 8, "posture": 6.0, "tempo": 85, "turns": 3, "color": Color(0.6, 0.8, 0.4)},
}
const LOADOUT_SIZE := 5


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
		if key in c:
			c.set(key, extra[key])
		else:   # Vorbereitungen ohne eigenes Kartenfeld (empower, mana_next …), liest Battle
			c.set_meta(key, extra[key])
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
	c.stack_name = info.get("stack", "Momentum")
	c.portrait = spec
	c.max_hp = hp
	c.hp = hp
	c.potions = 1
	if info.has("ultimate"):   # liest Battle (feste Ultimate, nicht im Loadout)
		c.set_meta(&"ultimate", info["ultimate"])
	for id: StringName in loadout:
		if allowed_for(id, c.school):
			c.skills.append(make_card(id))
		else:
			push_error("Zauber %s ist für die Schule %s nicht erlaubt" % [id, c.school])
	return c
