class_name SpellLibrary
## Alle Zauber der Spieler und die Auswahl (Loadout) je Klasse.

const K := SpellCard.Kind

## id: [Name, Schule, Mana, Art, Schaden, Haltung, große Zeile, Erklärung, Extras]
##
## EINFACHE REGELN (Dezember 2026):
##  - Jeder Zauber macht genau EINE Sache: Schaden, ODER Brand, ODER Frost, ODER
##    Schild … Kombi-Zauber („+8 je Momentum“, „Schaden und Fluch“) sind als
##    „später erlernbar“ beiseitegelegt (SPECS[...]["later"], noch nicht wählbar).
##  - Mana: jeder deiner Züge lädt automatisch +1 Mana (siehe Battle.MANA_PER_TURN).
##    Basis-Angriff 0, Skill 1, starker Angriff 2. Parade, Schild, Unterbrechen 0.
##  - Tempo (Zeitleiste): Unterbrechen und Schnellzauber sind schnell, starke
##    Angriffe (2 Mana) schwer, Ultimate und Todesstoß langsam (siehe Battle.tempo).
## Die Ultimate jeder Spezialisierung ist fest (nicht im Loadout) und wird
## über Energie aufgeladen (siehe Battle.ENERGY_MAX).
const CARDS := {
	# Pyromancer
	&"glutfunke": ["Glutfunke", &"feuer", 0, K.DAMAGE, 9, 10.0, "9 Schaden", "Basis-Angriff.", {}],
	&"feuerwoge": ["Feuerwoge", &"feuer", 1, K.DAMAGE, 13, 13.0, "13 Schaden", "Eine Welle aus Feuer.", {}],
	&"feuerball": ["Feuerball", &"feuer", 2, K.DAMAGE, 22, 22.0, "22 Schaden", "Starker Angriff.", {}],
	&"brandmal": ["Brandmal", &"feuer", 1, K.BUFF, 0, 0.0, "Brand", "Gegner brennt 3 Züge (je 5 Schaden).", {"ignite": true}],
	&"glut_sammeln": ["Glut sammeln", &"feuer", 1, K.BUFF, 0, 0.0, "Nächster Angriff +14",
		"Dein nächster Angriff wird stärker.", {"empower": 14}],
	&"glutfalle": ["Glutfalle", &"feuer", 1, K.DAMAGE, 0, 0.0, "Falle: 20 Schaden",
		"Explodiert im nächsten Zug.", {"trap": true}],
	&"glutklinge": ["Glutparade", &"feuer", 0, K.PARRY, 0, 0.0, "Parade", "Wehrt schnelle Angriffe ab.", {}],
	&"aschenschild": ["Aschenschild", &"feuer", 0, K.SHIELD, 0, 0.0, "Schild", "Fängt 75 % ab.", {}],
	&"funkenstoss": ["Funkenstoß", &"feuer", 0, K.INTERRUPT, 0, 8.0, "Unterbrechen", "Stoppt eine Vorbereitung.", {}],
	&"flammensturm": ["Flammensturm", &"feuer", 0, K.DAMAGE, 34, 28.0, "34 Schaden", "Ultimate.", {"ultimate": true}],
	# Cryomancer
	&"frostsplitter": ["Frostsplitter", &"eis", 0, K.DAMAGE, 9, 10.0, "9 Schaden", "Basis-Angriff.", {}],
	&"eislanze": ["Eislanze", &"eis", 1, K.DAMAGE, 13, 14.0, "13 Schaden", "Ein Speer aus Eis.", {}],
	&"eissturm": ["Eissturm", &"eis", 2, K.DAMAGE, 22, 22.0, "22 Schaden", "Starker Angriff.", {}],
	&"frostnova": ["Frostnova", &"eis", 1, K.BUFF, 0, 0.0, "Frost +2", "Bei 3 Frost friert der Gegner ein.", {"frost": 2}],
	&"eisspiegel": ["Eisspiegel", &"eis", 0, K.PARRY, 0, 0.0, "Parade", "Wehrt schnelle Angriffe ab.", {}],
	&"eiswall": ["Eiswall", &"eis", 0, K.SHIELD, 0, 0.0, "Schild", "Fängt 75 % ab.", {}],
	&"frostbiss": ["Frostbiss", &"eis", 0, K.INTERRUPT, 0, 8.0, "Unterbrechen", "Stoppt eine Vorbereitung.", {}],
	&"gletscherschlag": ["Gletscherschlag", &"eis", 0, K.DAMAGE, 34, 30.0, "34 Schaden", "Ultimate.", {"ultimate": true}],
	# Stormcaller
	&"funkenschlag": ["Funkenschlag", &"sturm", 0, K.DAMAGE, 8, 9.0, "8 Schaden", "Basis-Angriff.", {}],
	&"blitzschritt": ["Blitzschritt", &"sturm", 1, K.DAMAGE, 9, 10.0, "9 Schaden", "Schnell: du bist bald wieder dran.", {"extra_action": true}],
	&"kettenblitz": ["Kettenblitz", &"sturm", 1, K.DAMAGE, 5, 5.0, "3 × 5 Schaden", "Drei Treffer.", {"hits": 3}],
	&"donnerschlag": ["Donnerschlag", &"sturm", 2, K.DAMAGE, 22, 22.0, "22 Schaden", "Starker Angriff.", {}],
	&"statikparade": ["Statikparade", &"sturm", 0, K.PARRY, 0, 0.0, "Parade", "Wehrt schnelle Angriffe ab.", {}],
	&"blitzableiter": ["Blitzableiter", &"sturm", 0, K.SHIELD, 0, 0.0, "Schild", "Fängt 75 % ab.", {}],
	&"schockstoss": ["Schockstoß", &"sturm", 0, K.INTERRUPT, 0, 8.0, "Unterbrechen", "Stoppt eine Vorbereitung.", {}],
	&"gewittersturm": ["Gewittersturm", &"sturm", 0, K.DAMAGE, 8, 7.0, "4 × 8 Schaden", "Ultimate.", {"ultimate": true, "hits": 4}],
	# Duelist
	&"klingenhieb": ["Klingenhieb", &"klinge", 0, K.DAMAGE, 7, 9.0, "7 Schaden", "Basis-Angriff.", {}],
	&"ausfall": ["Ausfall", &"klinge", 1, K.DAMAGE, 11, 15.0, "11 Schaden", "Ein schneller Vorstoß.", {}],
	&"flinkstich": ["Flinker Stich", &"klinge", 1, K.DAMAGE, 9, 10.0, "9 Schaden", "Schnell: du bist bald wieder dran.", {"extra_action": true}],
	&"klingenwirbel": ["Klingenwirbel", &"klinge", 2, K.DAMAGE, 19, 24.0, "19 Schaden", "Starker Angriff.", {}],
	&"klingenparade": ["Klingenparade", &"klinge", 0, K.PARRY, 0, 0.0, "Parade", "Wehrt schnelle Angriffe ab.", {}],
	&"abwehrhaltung": ["Abwehrhaltung", &"klinge", 0, K.SHIELD, 0, 0.0, "Schild", "Fängt 75 % ab.", {}],
	&"klingenbrecher": ["Klingenbrecher", &"klinge", 0, K.INTERRUPT, 0, 10.0, "Unterbrechen", "Stoppt eine Vorbereitung.", {}],
	&"tausend_klingen": ["Tausend Klingen", &"klinge", 0, K.DAMAGE, 6, 6.0, "5 × 6 Schaden", "Ultimate.", {"ultimate": true, "hits": 5}],
	# Arcblade
	&"runenhieb": ["Runenhieb", &"arkan", 0, K.DAMAGE, 8, 10.0, "8 Schaden", "Basis-Angriff.", {}],
	&"arkanschnitt": ["Arkanschnitt", &"arkan", 1, K.DAMAGE, 13, 14.0, "13 Schaden", "Klinge voller Arkanlicht.", {}],
	&"arkanstoss": ["Arkanstoß", &"arkan", 2, K.DAMAGE, 22, 22.0, "22 Schaden", "Starker Angriff.", {}],
	&"klingenweihe": ["Klingenweihe", &"arkan", 1, K.BUFF, 0, 0.0, "Nächster Angriff +14",
		"Dein nächster Angriff wird stärker.", {"empower": 14}],
	&"runenparade": ["Runenparade", &"arkan", 0, K.PARRY, 0, 0.0, "Parade", "Wehrt schnelle Angriffe ab.", {}],
	&"runenschild": ["Runenschild", &"arkan", 0, K.SHIELD, 0, 0.0, "Schild", "Fängt 75 % ab.", {}],
	&"bannschnitt": ["Bannschnitt", &"arkan", 0, K.INTERRUPT, 0, 10.0, "Unterbrechen", "Stoppt eine Vorbereitung.", {}],
	&"arkanwelle": ["Arkanwelle", &"arkan", 0, K.DAMAGE, 34, 30.0, "34 Schaden", "Ultimate.", {"ultimate": true}],
	# Spellbreaker
	&"bannhieb": ["Bannhieb", &"bann", 0, K.DAMAGE, 7, 9.0, "7 Schaden", "Basis-Angriff.", {}],
	&"bannstrahl": ["Bannstrahl", &"bann", 1, K.DAMAGE, 12, 13.0, "12 Schaden", "Ein Strahl aus Bannlicht.", {}],
	&"bannschlag": ["Bannschlag", &"bann", 2, K.DAMAGE, 22, 22.0, "22 Schaden", "Starker Angriff.", {}],
	&"schweigesiegel": ["Schweigesiegel", &"bann", 1, K.BUFF, 0, 0.0, "Schweigen",
		"3 Züge: Gegner kann nicht ausholen und keine Spezialzauber wirken.", {"silence": 3}],
	&"bannparade": ["Bannparade", &"bann", 0, K.PARRY, 0, 0.0, "Parade", "Wehrt schnelle Angriffe ab.", {}],
	&"bannschild": ["Bannschild", &"bann", 0, K.SHIELD, 0, 0.0, "Schild", "Fängt 75 % ab.", {}],
	&"magiebruch": ["Magiebruch", &"bann", 0, K.INTERRUPT, 0, 12.0, "Unterbrechen", "Stoppt Vorbereitung und Spezialzauber.", {"dispel": true}],
	&"zauberbrecher": ["Zauberbrecher", &"bann", 0, K.DAMAGE, 34, 30.0, "34 Schaden", "Ultimate.", {"ultimate": true}],
	# Chronomancer
	&"sekundenschlag": ["Sekundenschlag", &"zeit", 0, K.DAMAGE, 8, 10.0, "8 Schaden", "Basis-Angriff.", {}],
	&"zeitsprung": ["Zeitsprung", &"zeit", 1, K.DAMAGE, 9, 11.0, "9 Schaden", "Schnell: du bist bald wieder dran.", {"extra_action": true}],
	&"zeitbruch": ["Zeitbruch", &"zeit", 2, K.DAMAGE, 22, 22.0, "22 Schaden", "Starker Angriff.", {}],
	&"zeitstoss": ["Zeitstoß", &"zeit", 2, K.BUFF, 0, 0.0, "Zurückwerfen", "Wirft den Gegner auf der Zeitleiste zurück.", {"stop_time": true}],
	&"zeitparade": ["Zeitparade", &"zeit", 0, K.PARRY, 0, 0.0, "Parade", "Wehrt schnelle Angriffe ab.", {}],
	&"zeitblase": ["Zeitblase", &"zeit", 0, K.SHIELD, 0, 0.0, "Schild", "Fängt 75 % ab.", {}],
	&"zeitriss": ["Zeitriss", &"zeit", 0, K.INTERRUPT, 0, 8.0, "Unterbrechen", "Stoppt eine Vorbereitung.", {}],
	&"stillstand": ["Stillstand", &"zeit", 0, K.DAMAGE, 34, 28.0, "34 Schaden", "Ultimate.", {"ultimate": true}],
	# Voidbinder
	&"leerenfunke": ["Leerenfunke", &"leere", 0, K.DAMAGE, 8, 10.0, "8 Schaden", "Basis-Angriff.", {}],
	&"leerengriff": ["Leerengriff", &"leere", 1, K.DAMAGE, 13, 14.0, "13 Schaden", "Griff aus der Leere.", {}],
	&"leerenstoss": ["Leerenstoß", &"leere", 2, K.DAMAGE, 22, 22.0, "22 Schaden", "Starker Angriff.", {}],
	&"sog": ["Sog", &"leere", 1, K.DAMAGE, 0, 32.0, "Haltung +32", "Saugt viel Haltung ab (kein Schaden).", {}],
	&"leerenmal": ["Leerenmal", &"leere", 1, K.BUFF, 0, 0.0, "Leerenmal", "3 Züge: Treffer brechen die Haltung 50 % schneller.", {"mark": 3}],
	&"leerenbund": ["Leerenbund", &"leere", 1, K.BUFF, 0, 0.0, "Schwäche", "3 Züge: Gegner macht 30 % weniger Schaden.", {"weaken": 3}],
	&"leerenparade": ["Leerenparade", &"leere", 0, K.PARRY, 0, 0.0, "Parade", "Wehrt schnelle Angriffe ab.", {}],
	&"leerenschild": ["Leerenschild", &"leere", 0, K.SHIELD, 0, 0.0, "Schild", "Fängt 75 % ab.", {}],
	&"leerenfessel": ["Leerenfessel", &"leere", 0, K.INTERRUPT, 0, 8.0, "Unterbrechen", "Stoppt eine Vorbereitung.", {}],
	&"riss": ["Leerenriss", &"leere", 0, K.DAMAGE, 30, 45.0, "30 Schaden", "Ultimate.", {"ultimate": true}],
	# Aethermancer
	&"aetherfunke": ["Aetherfunke", &"aether", 0, K.DAMAGE, 8, 9.0, "8 Schaden", "Basis-Angriff.", {}],
	&"aetherlanze": ["Aetherlanze", &"aether", 1, K.DAMAGE, 13, 14.0, "13 Schaden", "Gebündelte Aether-Energie.", {}],
	&"aetherschlag": ["Aetherschlag", &"aether", 2, K.DAMAGE, 22, 22.0, "22 Schaden", "Starker Angriff.", {}],
	&"aetherquelle": ["Aetherquelle", &"aether", 1, K.BUFF, 0, 0.0, "+1 Mana je Zug", "4 Züge lang +1 Mana extra.", {"mana_regen": 4}],
	&"ueberladung": ["Überladung", &"aether", 1, K.BUFF, 0, 0.0, "Nächster Angriff +14",
		"Dein nächster Angriff wird stärker.", {"empower": 14}],
	&"aetherparade": ["Aetherparade", &"aether", 0, K.PARRY, 0, 0.0, "Parade", "Wehrt schnelle Angriffe ab.", {}],
	&"aetherschild": ["Aetherschild", &"aether", 0, K.SHIELD, 0, 0.0, "Schild", "Fängt 75 % ab.", {}],
	&"aetherstoss": ["Aetherstoß", &"aether", 0, K.INTERRUPT, 0, 8.0, "Unterbrechen", "Stoppt eine Vorbereitung.", {}],
	&"aethernova": ["Aethernova", &"aether", 0, K.DAMAGE, 36, 30.0, "36 Schaden", "Ultimate.", {"ultimate": true}],
	# Oracle
	&"sehergriff": ["Sehergriff", &"schicksal", 0, K.DAMAGE, 8, 10.0, "8 Schaden", "Basis-Angriff.", {}],
	&"omen": ["Omen", &"schicksal", 1, K.DAMAGE, 12, 14.0, "12 Schaden", "Trifft voll, auch durch Deckung.", {"pierce": true}],
	&"schicksalsstrahl": ["Schicksalsstrahl", &"schicksal", 2, K.DAMAGE, 22, 22.0, "22 Schaden", "Starker Angriff.", {}],
	&"vorsehung": ["Vorsehung", &"schicksal", 1, K.BUFF, 0, 0.0, "Finten durchschauen", "4 Züge lang siehst du, was hinter Finten steckt.", {"foresight": 4}],
	&"vorahnung": ["Vorahnung", &"schicksal", 0, K.PARRY, 0, 0.0, "Parade", "Wehrt schnelle Angriffe ab.", {}],
	&"schicksalsschild": ["Schicksalsschild", &"schicksal", 0, K.SHIELD, 0, 0.0, "Schild", "Fängt 75 % ab.", {}],
	&"weissagung": ["Weissagung", &"schicksal", 0, K.INTERRUPT, 0, 8.0, "Unterbrechen", "Stoppt eine Vorbereitung.", {}],
	&"prophezeiung": ["Prophezeiung", &"schicksal", 0, K.DAMAGE, 34, 28.0, "34 Schaden", "Ultimate.", {"ultimate": true}],
	# Hexer
	&"fluchfunke": ["Fluchfunke", &"fluch", 0, K.DAMAGE, 8, 9.0, "8 Schaden", "Basis-Angriff.", {}],
	&"fluchwelle": ["Fluchwelle", &"fluch", 1, K.DAMAGE, 13, 13.0, "13 Schaden", "Eine Welle aus Fluchmagie.", {}],
	&"fluchschlag": ["Fluchschlag", &"fluch", 2, K.DAMAGE, 22, 22.0, "22 Schaden", "Starker Angriff.", {}],
	&"hexenzirkel": ["Hexenzirkel", &"fluch", 1, K.BUFF, 0, 0.0, "Fluch +3", "Jeder Fluch: 2 Schaden am Ende jedes Zuges.", {"curse": 3}],
	&"schwaechefluch": ["Schwächefluch", &"fluch", 1, K.BUFF, 0, 0.0, "Schwäche", "3 Züge: Gegner macht 30 % weniger Schaden.", {"weaken": 3}],
	&"hexenparade": ["Hexenparade", &"fluch", 0, K.PARRY, 0, 0.0, "Parade", "Wehrt schnelle Angriffe ab.", {}],
	&"knochenschild": ["Knochenschild", &"fluch", 0, K.SHIELD, 0, 0.0, "Schild", "Fängt 75 % ab.", {}],
	&"bannfluch": ["Bannfluch", &"fluch", 0, K.INTERRUPT, 0, 8.0, "Unterbrechen", "Stoppt eine Vorbereitung.", {}],
	&"verderben": ["Verderben", &"fluch", 0, K.DAMAGE, 34, 26.0, "34 Schaden", "Ultimate.", {"ultimate": true}],
	# Occultist
	&"blutfunke": ["Blutfunke", &"blut", 0, K.DAMAGE, 9, 10.0, "9 Schaden", "Basis-Angriff.", {}],
	&"blutstrahl": ["Blutstrahl", &"blut", 1, K.DAMAGE, 13, 13.0, "13 Schaden", "Ein Strahl aus Blutmagie.", {}],
	&"opferklinge": ["Opferklinge", &"blut", 1, K.DAMAGE, 22, 20.0, "22 Schaden", "Kostet 6 Leben.", {"hp_cost": 6}],
	&"blutschlag": ["Blutschlag", &"blut", 2, K.DAMAGE, 22, 22.0, "22 Schaden", "Starker Angriff.", {}],
	&"blutparade": ["Blutparade", &"blut", 0, K.PARRY, 0, 0.0, "Parade", "Wehrt schnelle Angriffe ab.", {}],
	&"blutschild": ["Blutschild", &"blut", 0, K.SHIELD, 0, 0.0, "Schild", "Fängt 75 % ab.", {}],
	&"blutbann": ["Blutbann", &"blut", 0, K.INTERRUPT, 0, 8.0, "Unterbrechen", "Stoppt eine Vorbereitung.", {}],
	&"dunkles_ritual": ["Dunkles Ritual", &"blut", 0, K.DAMAGE, 44, 38.0, "44 Schaden", "Ultimate. Kostet 10 Leben.", {"ultimate": true, "hp_cost": 10}],
	# Beastcaller
	&"krallenhieb": ["Krallenhieb", &"wildnis", 0, K.DAMAGE, 8, 10.0, "8 Schaden", "Basis-Angriff.", {}],
	&"raubtierbiss": ["Raubtierbiss", &"wildnis", 1, K.DAMAGE, 13, 14.0, "13 Schaden", "Ein wilder Biss.", {}],
	&"wolfsruf": ["Wolfsruf", &"wildnis", 1, K.SUMMON, 0, 0.0, "Wolf: 6 je Zug", "Ein Wolf kämpft 3 Züge mit.", {"summon": &"wolf"}],
	&"baerenruf": ["Bärenruf", &"wildnis", 2, K.SUMMON, 0, 0.0, "Bär: 7 je Zug", "Ein Bär kämpft 3 Züge mit und schützt dich.", {"summon": &"baer"}],
	&"falkenruf": ["Falkenruf", &"wildnis", 1, K.SUMMON, 0, 0.0, "Falke: Haltung", "Ein Falke bricht 3 Züge lang Haltung.", {"summon": &"falke"}],
	&"wildparade": ["Wildparade", &"wildnis", 0, K.PARRY, 0, 0.0, "Parade", "Wehrt schnelle Angriffe ab.", {}],
	&"rindenhaut": ["Rindenhaut", &"wildnis", 0, K.SHIELD, 0, 0.0, "Schild", "Fängt 75 % ab.", {}],
	&"fauchen": ["Fauchen", &"wildnis", 0, K.INTERRUPT, 0, 8.0, "Unterbrechen", "Stoppt eine Vorbereitung.", {}],
	&"urgewalt": ["Urgewalt", &"wildnis", 0, K.DAMAGE, 32, 28.0, "32 Schaden", "Ultimate.", {"ultimate": true}],
	# Necromancer
	&"grabeskaelte": ["Grabeskälte", &"tod", 0, K.DAMAGE, 10, 10.0, "10 Schaden", "Basis-Angriff.", {}],
	&"seelenstoss": ["Seelenstoß", &"tod", 1, K.DAMAGE, 13, 13.0, "13 Schaden", "Ein Stoß gegen die Seele.", {}],
	&"skelett": ["Skelett erheben", &"tod", 1, K.SUMMON, 0, 0.0, "Skelett: 9 je Zug", "Ein Skelett kämpft 3 Züge mit.", {"summon": &"skelett"}],
	&"knochenwall": ["Knochenwall", &"tod", 2, K.SUMMON, 0, 0.0, "−50 % Schaden", "Ein Wall fängt 3 Züge lang die Hälfte ab.", {"summon": &"knochenwall"}],
	&"totenparade": ["Totenparade", &"tod", 0, K.PARRY, 0, 0.0, "Parade", "Wehrt schnelle Angriffe ab.", {}],
	&"grabschild": ["Grabschild", &"tod", 0, K.SHIELD, 0, 0.0, "Schild", "Fängt 75 % ab.", {}],
	&"seelenriss": ["Seelenriss", &"tod", 0, K.INTERRUPT, 0, 8.0, "Unterbrechen", "Stoppt eine Vorbereitung.", {}],
	&"todeshauch": ["Todeshauch", &"tod", 0, K.DAMAGE, 36, 28.0, "36 Schaden", "Ultimate.", {"ultimate": true}],
	# Commander
	&"befehlshieb": ["Befehlshieb", &"befehl", 0, K.DAMAGE, 8, 10.0, "8 Schaden", "Basis-Angriff.", {}],
	&"schwertstreich": ["Schwertstreich", &"befehl", 1, K.DAMAGE, 13, 14.0, "13 Schaden", "Ein sauberer Hieb.", {}],
	&"soldat": ["Soldat rufen", &"befehl", 1, K.SUMMON, 0, 0.0, "Soldat: 8 je Zug", "Ein Soldat kämpft 3 Züge mit.", {"summon": &"soldat"}],
	&"schildtraeger": ["Schildträger", &"befehl", 2, K.SUMMON, 0, 0.0, "−40 % Schaden", "4 Züge: fängt 40 % ab und greift an.", {"summon": &"schildtraeger"}],
	&"bogenschuetze": ["Bogenschütze", &"befehl", 1, K.SUMMON, 0, 0.0, "Pfeile: 8 je Zug", "Ein Bogenschütze kämpft 3 Züge mit.", {"summon": &"bogenschuetze"}],
	&"angriffsbefehl": ["Angriffsbefehl", &"befehl", 1, K.BUFF, 0, 0.0, "Alle greifen an", "Deine Verbündeten greifen sofort zusätzlich an.", {"rally": true}],
	&"feldherrnparade": ["Feldherrnparade", &"befehl", 0, K.PARRY, 0, 0.0, "Parade", "Wehrt schnelle Angriffe ab.", {}],
	&"feldschild": ["Feldschild", &"befehl", 0, K.SHIELD, 0, 0.0, "Schild", "Fängt 75 % ab.", {}],
	&"befehlsstoss": ["Befehlsstoß", &"befehl", 0, K.INTERRUPT, 0, 8.0, "Unterbrechen", "Stoppt eine Vorbereitung.", {}],
	&"generalangriff": ["Generalangriff", &"befehl", 0, K.DAMAGE, 36, 28.0, "36 Schaden", "Ultimate.", {"ultimate": true}],
	# für alle
	&"todesstoss": ["Todesstoß", &"feuer", 0, K.FINISHER, 45, 0.0, "45 Schaden",
		"Nur gegen taumelnde Gegner.", {}],
	&"bluetensegen": ["Blütensegen", &"leben", 2, K.HEAL, 25, 0.0, "+25 Leben",
		"Heilt dich selbst.", {}],

	# ------------------------------------------------------------ später erlernbar
	# Kombi-Zauber (mehrere Wirkungen, Stapel verbrauchen, Bedingungen). Funktionieren
	# im Kampf weiterhin, stehen aber noch nicht zur Wahl (SPECS[...]["later"]).
	&"detonation": ["Detonation", &"feuer", 2, K.DAMAGE, 16, 18.0, "16 Schaden",
		"Brennt der Gegner: +14 Schaden.", {"bonus_burning": 14, "bonus_posture": 16.0}],
	&"zersplittern": ["Zersplittern", &"eis", 2, K.DAMAGE, 10, 12.0, "10 Schaden +8",
		"+8 Schaden je Frost (verbraucht ihn).", {"bonus_frost": 8, "bonus_frost_posture": 8.0}],
	&"kaelteschwur": ["Kälteschwur", &"eis", 0, K.BUFF, 0, 0.0, "Nächster Zug +2 Mana",
		"Setup: Mana für den nächsten Zug.", {"mana_next": 2}],
	&"aufladen": ["Aufladen", &"sturm", 1, K.BUFF, 0, 0.0, "+2 Ladung",
		"Buff: Ladung für den Donnerkeil.", {"momentum_gain": 2}],
	&"donnerkeil": ["Donnerkeil", &"sturm", 2, K.DAMAGE, 12, 12.0, "12 Schaden +7",
		"+7 Schaden je Ladung (verbraucht alle).", {"bonus_momentum": 7, "bonus_momentum_posture": 5.0}],
	&"riposte": ["Riposte", &"klinge", 1, K.DAMAGE, 10, 14.0, "10 Schaden",
		"Mit „Konter bereit“: +12 Schaden.", {"bonus_counter": 12}],
	&"meisterhieb": ["Meisterhieb", &"klinge", 2, K.DAMAGE, 12, 12.0, "12 Schaden +8",
		"+8 Schaden je Momentum (verbraucht alle).", {"bonus_momentum": 8, "bonus_momentum_posture": 6.0}],
	&"kampfhaltung": ["Kampfhaltung", &"klinge", 1, K.BUFF, 0, 0.0, "+2 Momentum",
		"Buff: Momentum für den Meisterhieb.", {"momentum_gain": 2}],
	&"meisterparade": ["Meisterparade", &"klinge", 0, K.PARRY, 0, 0.0, "Meisterparade",
		"Normal −75 %, Heavy −50 %. Erfolg: +1 Momentum.", {"parry_normal": 0.25, "parry_heavy": 0.5, "momentum_gain": 1}],
	&"runenentladung": ["Runenentladung", &"arkan", 2, K.DAMAGE, 10, 10.0, "10 Schaden +9",
		"+9 Schaden je Rune (verbraucht alle).", {"bonus_momentum": 9, "bonus_momentum_posture": 6.0}],
	&"zauberklinge": ["Zauberklinge", &"arkan", 1, K.BUFF, 0, 0.0, "+2 Runen",
		"Buff: Runen für die Entladung.", {"momentum_gain": 2}],
	&"spiegelparade": ["Spiegelparade", &"arkan", 0, K.PARRY, 0, 0.0, "Parade",
		"Wirft 50 % des Angriffs zurück.", {"reflect": 0.5}],
	&"antimagie": ["Antimagie", &"bann", 2, K.DAMAGE, 14, 16.0, "14 Schaden",
		"Bei Setup- oder Special-Ansage: +14.", {"bonus_vs_magic": 14}],
	&"manaraub": ["Manaraub", &"bann", 1, K.DAMAGE, 9, 10.0, "9 Schaden",
		"+2 Mana.", {"mana_gain": 2}],
	&"echo": ["Echo", &"zeit", 1, K.DAMAGE, 10, 14.0, "Echo",
		"Wiederholt deinen letzten Treffer (mind. 10).", {"echo": true}],
	&"zeitumkehr": ["Zeitumkehr", &"zeit", 2, K.HEAL, 15, 0.0, "Rückgängig",
		"Heilt den letzten Gegnertreffer (mind. 15).", {"rewind": true}],
	&"verschlingen": ["Verschlingen", &"leere", 2, K.DAMAGE, 14, 14.0, "14 Schaden",
		"Heilt dich um 50 % des Schadens.", {"lifesteal": 0.5}],
	&"leerenspiegel": ["Leerenspiegel", &"leere", 1, K.SHIELD, 0, 0.0, "Zurückwerfen",
		"Halber Schaden – der volle Angriff trifft den Gegner.", {"block": 0.5, "reflect": 1.0}],
	&"aetherstrahl": ["Aetherstrahl", &"aether", 2, K.DAMAGE, 6, 6.0, "6 Schaden +5",
		"+5 Schaden je übrigem Mana (verbraucht alles).", {"bonus_mana": 5, "bonus_mana_posture": 5.0}],
	&"aetherbarriere": ["Aetherbarriere", &"aether", 0, K.SHIELD, 0, 0.0, "Schild",
		"Fängt 75 % ab. Dabei +1 Mana.", {"absorb_mana": 1}],
	&"schicksalsschlag": ["Schicksalsschlag", &"schicksal", 2, K.DAMAGE, 12, 12.0, "12 Schaden +9",
		"+9 Schaden je Einsicht (verbraucht alle).", {"bonus_momentum": 9, "bonus_momentum_posture": 6.0}],
	&"meditation": ["Meditation", &"schicksal", 1, K.BUFF, 0, 0.0, "+2 Einsicht",
		"Buff: Einsicht für den Schicksalsschlag.", {"momentum_gain": 2}],
	&"seelenernte": ["Seelenernte", &"fluch", 2, K.DAMAGE, 8, 14.0, "8 Schaden +7",
		"+7 Schaden je Fluch (verbraucht alle).", {"bonus_curse": 7}],
	&"schicksalswurf": ["Schicksalswurf", &"blut", 1, K.DAMAGE, 16, 16.0, "16 Schaden?",
		"50 %: doppelter Schaden, sonst halber.", {"gamble": true}],
	&"blutrausch": ["Blutrausch", &"blut", 2, K.DAMAGE, 16, 14.0, "16 Schaden",
		"Heilt dich um 60 % des Schadens.", {"lifesteal": 0.6}],
	&"blutpakt": ["Blutpakt", &"blut", 0, K.BUFF, 0, 0.0, "+3 Mana",
		"Kostet 8 Leben.", {"mana_gain": 3, "hp_cost": 8}],
	&"rudelangriff": ["Rudelangriff", &"wildnis", 2, K.DAMAGE, 12, 14.0, "12 Schaden +8",
		"+8 Schaden je Kreatur an deiner Seite.", {"bonus_per_ally": 8}],
	&"instinkt": ["Instinkt", &"wildnis", 1, K.BUFF, 0, 0.0, "Kreaturen +3",
		"Buff: Kreaturen machen dauerhaft mehr Schaden.", {"ally_buff": 3}],
	&"lebensentzug": ["Lebensentzug", &"tod", 1, K.DAMAGE, 12, 12.0, "12 Schaden",
		"Heilt dich um 60 % des Schadens.", {"lifesteal": 0.6}],
	&"seelenfeuer": ["Seelenfeuer", &"tod", 2, K.DAMAGE, 12, 14.0, "12 Schaden +9",
		"+9 Schaden je Untotem an deiner Seite.", {"bonus_per_ally": 9}],
	&"schlachtruf": ["Schlachtruf", &"befehl", 1, K.BUFF, 0, 0.0, "Verbündete +3",
		"Buff: Verbündete machen dauerhaft mehr Schaden.", {"ally_buff": 3}],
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
## "speed": Grund-Tempo der Klasse (100 = normal; höher = öfter dran, siehe Battle).
## "later": Kombi-Zauber, die man später erlernen kann (noch nicht wählbar).
## "stack": Name der Stapel (nur für die späteren Kombi-Zauber).
const SPECS := {
	&"pyromancer": {"name": "Pyromancer", "tags": "Feuer, Brand, Burst", "school": &"feuer", "speed": 100, "ultimate": &"flammensturm",
		"pool": [&"glutfunke", &"feuerwoge", &"feuerball", &"brandmal", &"glut_sammeln", &"glutfalle", &"glutklinge", &"aschenschild", &"funkenstoss"],
		"default": [&"glutfunke", &"feuerwoge", &"feuerball", &"glutklinge", &"aschenschild"],
		"later": [&"detonation"]},
	&"cryomancer": {"name": "Cryomancer", "tags": "Eis, Einfrieren, Kontrolle", "school": &"eis", "speed": 98, "ultimate": &"gletscherschlag",
		"pool": [&"frostsplitter", &"eislanze", &"eissturm", &"frostnova", &"eisspiegel", &"eiswall", &"frostbiss"],
		"default": [&"frostsplitter", &"eislanze", &"eissturm", &"eisspiegel", &"eiswall"],
		"later": [&"zersplittern", &"kaelteschwur"]},
	&"stormcaller": {"name": "Stormcaller", "tags": "Blitz, Tempo, Ketten", "school": &"sturm", "speed": 105, "stack": "Ladung", "ultimate": &"gewittersturm",
		"pool": [&"funkenschlag", &"blitzschritt", &"kettenblitz", &"donnerschlag", &"statikparade", &"blitzableiter", &"schockstoss"],
		"default": [&"funkenschlag", &"blitzschritt", &"kettenblitz", &"statikparade", &"blitzableiter"],
		"later": [&"aufladen", &"donnerkeil"]},
	&"duelist": {"name": "Duelist", "tags": "Schnell, Paraden, Klingen", "school": &"klinge", "speed": 106, "stack": "Momentum", "ultimate": &"tausend_klingen",
		"pool": [&"klingenhieb", &"ausfall", &"flinkstich", &"klingenwirbel", &"klingenparade", &"abwehrhaltung", &"klingenbrecher"],
		"default": [&"klingenhieb", &"ausfall", &"klingenwirbel", &"klingenparade", &"abwehrhaltung"],
		"later": [&"riposte", &"meisterhieb", &"kampfhaltung", &"meisterparade"]},
	&"arcblade": {"name": "Arcblade", "tags": "Schwert plus Arkanmagie", "school": &"arkan", "speed": 102, "stack": "Runen", "ultimate": &"arkanwelle",
		"pool": [&"runenhieb", &"arkanschnitt", &"arkanstoss", &"klingenweihe", &"runenparade", &"runenschild", &"bannschnitt"],
		"default": [&"runenhieb", &"arkanschnitt", &"arkanstoss", &"runenparade", &"runenschild"],
		"later": [&"runenentladung", &"zauberklinge", &"spiegelparade"]},
	&"spellbreaker": {"name": "Spellbreaker", "tags": "Anti-Magie, Unterbrechen", "school": &"bann", "speed": 100, "ultimate": &"zauberbrecher",
		"pool": [&"bannhieb", &"bannstrahl", &"bannschlag", &"schweigesiegel", &"bannparade", &"bannschild", &"magiebruch"],
		"default": [&"bannhieb", &"bannstrahl", &"bannschlag", &"bannparade", &"bannschild"],
		"later": [&"antimagie", &"manaraub"]},
	&"chronomancer": {"name": "Chronomancer", "tags": "Zeit, Zugreihenfolge", "school": &"zeit", "speed": 100, "ultimate": &"stillstand",
		"pool": [&"sekundenschlag", &"zeitsprung", &"zeitbruch", &"zeitstoss", &"zeitparade", &"zeitblase", &"zeitriss"],
		"default": [&"sekundenschlag", &"zeitsprung", &"zeitstoss", &"zeitparade", &"zeitblase"],
		"later": [&"echo", &"zeitumkehr"]},
	&"voidbinder": {"name": "Voidbinder", "tags": "Leere, Haltung brechen", "school": &"leere", "speed": 100, "ultimate": &"riss",
		"pool": [&"leerenfunke", &"leerengriff", &"leerenstoss", &"sog", &"leerenmal", &"leerenbund", &"leerenparade", &"leerenschild", &"leerenfessel"],
		"default": [&"leerenfunke", &"leerengriff", &"sog", &"leerenparade", &"leerenschild"],
		"later": [&"verschlingen", &"leerenspiegel"]},
	&"aethermancer": {"name": "Aethermancer", "tags": "Aether-Energie, Mana", "school": &"aether", "speed": 98, "ultimate": &"aethernova",
		"pool": [&"aetherfunke", &"aetherlanze", &"aetherschlag", &"aetherquelle", &"ueberladung", &"aetherparade", &"aetherschild", &"aetherstoss"],
		"default": [&"aetherfunke", &"aetherlanze", &"aetherschlag", &"aetherparade", &"aetherschild"],
		"later": [&"aetherstrahl", &"aetherbarriere"]},
	&"oracle": {"name": "Oracle", "tags": "Gegnerzüge vorhersehen", "school": &"schicksal", "speed": 102, "stack": "Einsicht", "ultimate": &"prophezeiung",
		"pool": [&"sehergriff", &"omen", &"schicksalsstrahl", &"vorsehung", &"vorahnung", &"schicksalsschild", &"weissagung"],
		"default": [&"sehergriff", &"omen", &"schicksalsstrahl", &"vorahnung", &"schicksalsschild"],
		"later": [&"schicksalsschlag", &"meditation"]},
	&"hexer": {"name": "Hexer", "tags": "Flüche, Schwächungen", "school": &"fluch", "speed": 100, "ultimate": &"verderben",
		"pool": [&"fluchfunke", &"fluchwelle", &"fluchschlag", &"hexenzirkel", &"schwaechefluch", &"hexenparade", &"knochenschild", &"bannfluch"],
		"default": [&"fluchfunke", &"fluchwelle", &"hexenzirkel", &"hexenparade", &"knochenschild"],
		"later": [&"seelenernte"]},
	&"occultist": {"name": "Occultist", "tags": "Riskante, starke Zauber", "school": &"blut", "speed": 102, "ultimate": &"dunkles_ritual",
		"pool": [&"blutfunke", &"blutstrahl", &"opferklinge", &"blutschlag", &"blutparade", &"blutschild", &"blutbann"],
		"default": [&"blutfunke", &"opferklinge", &"blutschlag", &"blutparade", &"blutschild"],
		"later": [&"schicksalswurf", &"blutrausch", &"blutpakt"]},
	&"beastcaller": {"name": "Beastcaller", "tags": "Magische Kreaturen", "school": &"wildnis", "speed": 94, "ultimate": &"urgewalt",
		"pool": [&"krallenhieb", &"raubtierbiss", &"wolfsruf", &"baerenruf", &"falkenruf", &"wildparade", &"rindenhaut", &"fauchen"],
		"default": [&"krallenhieb", &"wolfsruf", &"baerenruf", &"wildparade", &"rindenhaut"],
		"later": [&"rudelangriff", &"instinkt"]},
	&"necromancer": {"name": "Necromancer", "tags": "Untote, langsam, zäh", "school": &"tod", "speed": 96, "ultimate": &"todeshauch",
		"pool": [&"grabeskaelte", &"seelenstoss", &"skelett", &"knochenwall", &"totenparade", &"grabschild", &"seelenriss"],
		"default": [&"grabeskaelte", &"skelett", &"seelenstoss", &"totenparade", &"grabschild"],
		"later": [&"lebensentzug", &"seelenfeuer"]},
	&"commander": {"name": "Commander", "tags": "Verbündete koordinieren", "school": &"befehl", "speed": 98, "ultimate": &"generalangriff",
		"pool": [&"befehlshieb", &"schwertstreich", &"soldat", &"schildtraeger", &"bogenschuetze", &"angriffsbefehl", &"feldherrnparade", &"feldschild", &"befehlsstoss"],
		"default": [&"befehlshieb", &"soldat", &"schwertstreich", &"feldherrnparade", &"feldschild"],
		"later": [&"schlachtruf"]},
}

## Beschwörungen (Invoker). Greifen am Ende jedes Zuges an; "guard" fängt
## diesen Anteil des gegnerischen Schadens ab, solange sie da sind.
const ALLIES := {
	&"wolf": {"name": "Wolf", "dmg": 6, "posture": 8.0, "tempo": 85, "turns": 3, "color": Color(0.75, 0.85, 0.5)},
	&"baer": {"name": "Bär", "dmg": 7, "posture": 10.0, "tempo": 100, "turns": 3, "guard": 0.3, "color": Color(0.7, 0.5, 0.3)},
	&"falke": {"name": "Falke", "dmg": 5, "posture": 18.0, "tempo": 80, "turns": 3, "color": Color(0.9, 0.85, 0.6)},
	&"skelett": {"name": "Skelett", "dmg": 9, "posture": 8.0, "tempo": 95, "turns": 3, "color": Color(0.85, 0.9, 0.8)},
	&"knochenwall": {"name": "Knochenwall", "dmg": 0, "posture": 0.0, "tempo": 95, "turns": 3, "guard": 0.5, "color": Color(0.8, 0.8, 0.7)},
	&"soldat": {"name": "Soldat", "dmg": 8, "posture": 10.0, "tempo": 85, "turns": 3, "color": Color(0.9, 0.75, 0.45)},
	&"schildtraeger": {"name": "Schildträger", "dmg": 3, "posture": 6.0, "tempo": 100, "turns": 4, "guard": 0.4, "color": Color(0.7, 0.75, 0.85)},
	&"bogenschuetze": {"name": "Bogenschütze", "dmg": 8, "posture": 6.0, "tempo": 85, "turns": 3, "color": Color(0.6, 0.8, 0.4)},
}
const LOADOUT_SIZE := 5
const BASE_SPEED := 100   ## Tempo einer Klasse ohne eigenen Wert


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


## Grund-Tempo einer Spezialisierung (100 = normal).
static func spec_speed(spec: StringName) -> int:
	return int(SPECS.get(spec, {}).get("speed", BASE_SPEED))


static func make_player(display_name: String, spec: StringName, hp: int, loadout: Array) -> Combatant:
	var info: Dictionary = SPECS[spec]
	var c := Combatant.new()
	c.display_name = display_name
	c.school = info["school"]
	c.subtitle = info["name"]
	c.stack_name = info.get("stack", "Momentum")
	c.portrait = spec
	c.base_speed = spec_speed(spec)
	c.max_hp = hp
	c.hp = hp
	c.potions = 1
	if info.has("ultimate"):   # liest Battle (feste Ultimate, nicht im Loadout)
		c.set_meta(&"ultimate", info["ultimate"])
	for id: StringName in loadout:
		if not CARDS.has(id):   # alter Spielstand mit inzwischen umbenanntem Zauber
			continue
		if allowed_for(id, c.school):
			c.skills.append(make_card(id))
		else:
			push_error("Zauber %s ist für die Schule %s nicht erlaubt" % [id, c.school])
	return c
