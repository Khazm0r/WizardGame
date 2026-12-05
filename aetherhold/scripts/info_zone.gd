extends Area3D
## Bereich, in dem der Spieler mit E eine Info bekommt (Hallen, Markt, Archiv ...).

@export var prompt := "[E] Ansehen"
@export var title := ""
@export_multiline var text := ""


func _ready() -> void:
	add_to_group("interactable")
	body_entered.connect(func(b): if b.is_in_group("player"): _hub().set_focus(self))
	body_exited.connect(func(b): if b.is_in_group("player"): _hub().clear_focus(self))


func _hub() -> Node:
	return get_tree().get_first_node_in_group("hub")


func get_prompt() -> String:
	return prompt


func interact(hub: Node) -> void:
	hub.ui.show_title(title, text)
