class_name SpellCard
extends Resource
## Ein Zauber (Skill). Reine Daten – was er bewirkt, entscheidet Battle.

enum Kind { DAMAGE, HEAL, SHIELD, PARRY, INTERRUPT, FINISHER }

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
@export var kind_label := ""      ## ersetzt die Art-Zeile (Gegnerzüge)
@export var effect := ""          ## große Zeile auf der Karte
@export var text := ""            ## Erklärung auf der Karte


func effect_text() -> String:
	return effect


func description() -> String:
	return text
