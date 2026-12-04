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
}


static func color(school: StringName) -> Color:
	return INFO[school]["color"] if INFO.has(school) else Color.WHITE


static func title(school: StringName) -> String:
	return INFO[school]["name"] if INFO.has(school) else String(school)


## Ist "attacker" stark gegen "defender"?
static func beats(attacker: StringName, defender: StringName) -> bool:
	return INFO.has(attacker) and INFO[attacker]["beats"] == defender
