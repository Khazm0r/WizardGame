class_name SpellCard
extends Resource
## Ein Zauber (Skill). Reine Daten – was er bewirkt, entscheidet Battle.

enum Kind { DAMAGE, HEAL, SHIELD, PARRY, INTERRUPT, FINISHER, BUFF, SUMMON }

@export var id: StringName
@export var title := ""
@export var school: StringName
@export var cost := 0             ## Mana (unter 0: keine Anzeige, z. B. Gegnerzüge)
@export var kind := Kind.DAMAGE
@export var power := 0            ## Schaden bzw. Heilung
@export var posture := 0.0        ## füllt die Haltung des Gegners
@export var mana_gain := 0        ## Basis-Zauber laden Mana auf
@export var ignite := false       ## setzt den Gegner in Brand
@export var trap := false         ## Falle: explodiert erst im nächsten Zug
@export var bonus_burning := 0    ## Zusatzschaden gegen brennende Gegner (löscht den Brand)
@export var bonus_posture := 0.0
@export var bonus_counter := 0    ## Zusatzschaden, wenn "Konter bereit" ist
@export var momentum_gain := 0    ## baut Momentum auf (Parade: nur bei Erfolg)
@export var bonus_momentum := 0   ## Zusatzschaden je Momentum (verbraucht alles)
@export var bonus_momentum_posture := 0.0
@export var parry_normal := 0.5   ## Anteil des Schadens, der bei einer Parade durchkommt
@export var parry_heavy := 0.75
# --- Mechaniken der weiteren Spezialisierungen (alle optional)
@export var hits := 1             ## Mehrfachtreffer: power und posture gelten je Treffer
@export var extra_action := false ## Schnellzauber: auf der Zeitleiste bist du schneller wieder dran
@export var frost := 0            ## Frost-Stapel (3 = Gegner eingefroren, Zug fällt aus)
@export var bonus_frost := 0      ## Zusatzschaden je Frost (verbraucht Frost)
@export var bonus_frost_posture := 0.0
@export var curse := 0            ## Fluch-Stapel (Schaden am Zugende)
@export var bonus_curse := 0      ## Zusatzschaden je Fluch (verbraucht Flüche)
@export var weaken := 0           ## Züge: Gegner macht 30 % weniger Schaden
@export var silence := 0          ## Züge: Gegner kann kein Setup und kein Special wählen
@export var mark := 0             ## Züge: Treffer bauen 50 % mehr Haltung auf
@export var dispel := false       ## Unterbrechen wirkt auch gegen Special; durchbricht Deckung
@export var pierce := false       ## ignoriert die Deckung des Gegners
@export var bonus_vs_magic := 0   ## Zusatzschaden, wenn der Gegner Setup oder Special ansagt
@export var stop_time := false    ## der Zug des Gegners fällt aus
@export var rewind := false       ## heilt den Schaden aus dem letzten Gegnerzug
@export var echo := false         ## wiederholt den Schaden deines letzten Angriffs
@export var lifesteal := 0.0      ## heilt dich um diesen Anteil des Schadens
@export var bonus_mana := 0       ## Zusatzschaden je übrigem Mana (verbraucht alles)
@export var bonus_mana_posture := 0.0
@export var hp_cost := 0          ## kostet Leben
@export var gamble := false       ## Glücksspiel: doppelter oder halber Schaden
@export var block := 0.75         ## Schild: Anteil, der abgefangen wird
@export var reflect := 0.0        ## Parade/Schild: Anteil des Angriffs, der zurückgeht
@export var absorb_mana := 0      ## Schild/Parade: Mana, wenn Schaden abgefangen wird
@export var read_gain := 0        ## Stapel bei richtig gelesener Ansage (Oracle)
@export var foresight := 0        ## Züge: Finten werden durchschaut
@export var summon: StringName    ## ruft einen Verbündeten (SpellLibrary.ALLIES)
@export var bonus_per_ally := 0   ## Zusatzschaden je Verbündetem
@export var rally := false        ## alle Verbündeten greifen sofort an
@export var ally_buff := 0        ## Verbündete machen dauerhaft mehr Schaden
@export var kind_label := ""      ## ersetzt die Art-Zeile (Gegnerzüge)
@export var action_type := -1     ## Aktionstyp für die Anzeige (Gegnerzüge; sonst aus kind abgeleitet)
@export var effect := ""          ## große Zeile auf der Karte
@export var text := ""            ## Erklärung auf der Karte


func effect_text() -> String:
	return effect


func description() -> String:
	return text
