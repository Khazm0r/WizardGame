class_name Schools
## Die Zauberschulen und ihr Stärke-Dreieck: Feuer > Leben > Flut > Feuer.
##
## Sonderregel Leben: Wer nicht zur Lebensschule gehört, kann aus ihr nur
## Heilzauber lernen. Angriffe, Schilde und Klingen des Lebens gibt es nur
## für Lebensmagier (siehe SpellLibrary.allowed_for).

const INFO := {
	&"feuer": {"name": "Feuer", "color": Color(1.0, 0.42, 0.12), "beats": &"leben"},
	&"leben": {"name": "Leben", "color": Color(0.35, 0.85, 0.3), "beats": &"flut"},
	&"klinge": {"name": "Klinge", "color": Color(0.3, 0.6, 1.0), "beats": &""},
	&"flut": {"name": "Flut", "color": Color(0.3, 0.55, 1.0), "beats": &"feuer"},
	# Schulen der weiteren Spezialisierungen (noch ohne Stärke-Dreieck)
	&"eis": {"name": "Eis", "color": Color(0.55, 0.85, 1.0), "beats": &""},
	&"sturm": {"name": "Sturm", "color": Color(1.0, 0.88, 0.3), "beats": &""},
	&"arkan": {"name": "Arkan", "color": Color(0.72, 0.45, 1.0), "beats": &""},
	&"bann": {"name": "Bann", "color": Color(0.82, 0.86, 0.95), "beats": &""},
	&"zeit": {"name": "Zeit", "color": Color(0.95, 0.78, 0.45), "beats": &""},
	&"leere": {"name": "Leere", "color": Color(0.5, 0.3, 0.85), "beats": &""},
	&"aether": {"name": "Aether", "color": Color(0.35, 0.95, 0.9), "beats": &""},
	&"schicksal": {"name": "Schicksal", "color": Color(0.95, 0.6, 0.85), "beats": &""},
	&"fluch": {"name": "Fluch", "color": Color(0.6, 0.8, 0.3), "beats": &""},
	&"blut": {"name": "Blut", "color": Color(0.9, 0.15, 0.25), "beats": &""},
	&"wildnis": {"name": "Wildnis", "color": Color(0.45, 0.8, 0.35), "beats": &""},
	&"tod": {"name": "Tod", "color": Color(0.7, 0.95, 0.8), "beats": &""},
	&"befehl": {"name": "Befehl", "color": Color(0.95, 0.7, 0.3), "beats": &""},
}


static func color(school: StringName) -> Color:
	return INFO[school]["color"] if INFO.has(school) else Color.WHITE


static func title(school: StringName) -> String:
	return INFO[school]["name"] if INFO.has(school) else String(school)


## Ist "attacker" stark gegen "defender"?
static func beats(attacker: StringName, defender: StringName) -> bool:
	return INFO.has(attacker) and INFO[attacker]["beats"] == defender
