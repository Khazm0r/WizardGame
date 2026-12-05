class_name Combatant
extends RefCounted
## Ein Kämpfer im Duell (Spieler oder Gegner) – nur Zahlen, keine Grafik.

var display_name := ""
var school: StringName
var portrait: StringName      ## Bild aus assets/portraits/
var subtitle := ""            ## Spezialisierung bzw. Schule, für die Anzeige
var max_hp := 100
var hp := 100

# Spieler
var mana := 0
var skills: Array[SpellCard] = []
var potions := 0
var counter_ready := false   ## nach perfekter Parade: nächster Angriff stärker
var momentum := 0            ## Stapel der Spezialisierung (Momentum, Ladung, Runen …): 0..5
var stack_name := "Momentum" ## wie die Stapel heißen (Anzeige)
var poison := 0              ## Runden
var allies: Array[Dictionary] = []   ## Beschwörungen: {id, name, dmg, posture, guard, tempo, turns, time, color} – eigene Züge auf der Zeitleiste
var ally_bonus := 0          ## Commander: Zusatzschaden aller Verbündeten
var foresight := 0           ## Oracle: Runden, in denen Finten durchschaut sind
var dmg_bonus := 0.0         ## Ausrüstung: +Anteil Schaden deiner Angriffszauber (0.1 = +10 %)
var armor := 0.0             ## Ausrüstung: Anteil weniger Schaden, den du nimmst (0.1 = 10 %)
var base_speed := 100        ## Tempo der Klasse (100 = normal, Duelist 118 …): höher = öfter dran
var speed := 0.0             ## Ausrüstung: +Anteil Tempo (0.1 = 10 % mehr Tempo)

# Gegner
var posture := 0.0           ## Haltung 0..100
var staggered := false       ## Haltung gebrochen: taumelt
var burn := 0                ## Runden
var frost := 0               ## Stapel 0..3, je Stapel 10 % weniger Schaden
var curse := 0               ## Stapel, je Stapel Schaden am Zugende
var weak := 0                ## Runden: 30 % weniger Schaden
var silence := 0             ## Runden: kein Setup, kein Special
var mark := 0                ## Runden: Treffer bauen mehr Haltung auf


func is_dead() -> bool:
	return hp <= 0
