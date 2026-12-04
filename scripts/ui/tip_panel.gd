extends Panel
## Panel, dessen Tooltip im Stil des Spiels erscheint (Akzentfarbe: meta "accent").


func _make_custom_tooltip(for_text: String) -> Object:
	return ActionTypes.make_tooltip(for_text, get_meta("accent", Color(0.93, 0.74, 0.32)))
