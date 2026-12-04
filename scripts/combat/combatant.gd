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
var momentum := 0            ## Duelist: 0..5, verstärkt den Meisterhieb
var poison := 0              ## Runden

# Gegner
var posture := 0.0           ## Haltung 0..100
var staggered := false       ## Haltung gebrochen: taumelt
var burn := 0                ## Runden


func is_dead() -> bool:
	return hp <= 0
