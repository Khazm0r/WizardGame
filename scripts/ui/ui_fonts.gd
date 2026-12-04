class_name UiFonts
## Die Schriften des Spiels (beide frei unter der SIL Open Font License):
## Cinzel für Titel, Namen und Zahlen, Alegreya Sans für Fließtext.
## Alegreya Sans ist zusätzlich in den Projekteinstellungen als Standardschrift gesetzt.

const BODY := preload("res://assets/fonts/AlegreyaSans-Medium.ttf")
const BOLD := preload("res://assets/fonts/AlegreyaSans-Bold.ttf")
const CINZEL := preload("res://assets/fonts/Cinzel.ttf")

static var _title: FontVariation


## Cinzel in fetter Stärke.
static func title() -> Font:
	if _title == null:
		_title = FontVariation.new()
		_title.base_font = CINZEL
		var ts := TextServerManager.get_primary_interface()
		_title.variation_opentype = {ts.name_to_tag("wght"): 700}
	return _title


## Größte Schriftgröße (zwischen min_size und max_size), mit der text in width passt.
static func fit_size(font: Font, text: String, width: float, max_size: int, min_size := 9) -> int:
	var s := max_size
	while s > min_size and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x > width:
		s -= 1
	return s
