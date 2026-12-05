extends CanvasLayer
## Autoload „PauseMenu“: Esc öffnet das Menü (Fortsetzen, Einstellungen, Zum Hub, Spiel beenden).
## Das Spiel steht still, solange es offen ist. Esc schließt es wieder.

const HUB_SCENE := "res://aetherhold/scenes/aetherhold.tscn"
const EMBLEM_PATH := "res://assets/ui/pause_emblem.png"
const BLUR := preload("res://scripts/ui/pause_blur.gdshader")
const GOLD := GearScreen.GOLD

var _open := false
var _mouse_before := Input.MOUSE_MODE_VISIBLE
var _root: Control
var _blur_mat: ShaderMaterial
var _pages := {}         ## Name -> Control
var _hub_button: Button
var _fullscreen: CheckButton
var _vsync: CheckButton
var _motion_blur: CheckButton
var _bloom: CheckButton
var _fps_buttons := {}   ## FPS-Grenze -> Button


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameSettings.apply()
	# Grafik-Einstellungen (Bloom, Nebel) auch auf alles anwenden, was später in den Baum kommt.
	get_tree().node_added.connect(GameSettings.apply_to_node)
	_build()
	_root.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE):
		return
	if _open:
		get_viewport().set_input_as_handled()
		if _pages["main"].visible:
			close()
		else:
			_show_page("main")
	elif _can_open():
		get_viewport().set_input_as_handled()
		open()


func _can_open() -> bool:
	var scene := get_tree().current_scene
	if scene == null or SceneLoader.is_loading():
		return false
	return scene.scene_file_path != "res://scenes/boot.tscn"


func open() -> void:
	_open = true
	_mouse_before = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
	_hub_button.visible = get_tree().current_scene.scene_file_path != HUB_SCENE
	_fullscreen.set_pressed_no_signal(GameSettings.fullscreen)
	_vsync.set_pressed_no_signal(GameSettings.vsync)
	_motion_blur.set_pressed_no_signal(GameSettings.motion_blur)
	_bloom.set_pressed_no_signal(GameSettings.bloom)
	_sync_fps_buttons()
	_show_page("main")
	_root.visible = true
	_root.modulate.a = 0.0
	var tw := create_tween().set_parallel()
	tw.tween_property(_root, "modulate:a", 1.0, 0.15)
	tw.tween_method(func(v: float) -> void: _blur_mat.set_shader_parameter("amount", v), 0.0, 1.0, 0.2)


func close() -> void:
	_open = false
	get_tree().paused = false
	Input.mouse_mode = _mouse_before
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 0.0, 0.12)
	tw.tween_callback(func() -> void:
		if not _open:
			_root.visible = false)


func is_open() -> bool:
	return _open


# ---------------------------------------------------------------- Aufbau

func _build() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var blur := ColorRect.new()
	blur.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_blur_mat = ShaderMaterial.new()
	_blur_mat.shader = BLUR
	blur.material = _blur_mat
	_root.add_child(blur)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var stack := Control.new()
	stack.custom_minimum_size = Vector2(420, 640)
	center.add_child(stack)

	_pages["main"] = _page(stack, "Pause", _main_buttons)
	_pages["settings"] = _page(stack, "Einstellungen", _settings_rows)
	_pages["hub"] = _page(stack, "Zum Hub?", _confirm_hub)
	_pages["quit"] = _page(stack, "Spiel beenden?", _confirm_quit)


## Eine Seite: Emblem, Titel, Zierlinie, Inhalt.
func _page(parent: Control, title: String, fill: Callable) -> Control:
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 12)
	parent.add_child(col)
	var emblem := TextureRect.new()
	emblem.texture = load(EMBLEM_PATH)
	emblem.custom_minimum_size = Vector2(150, 150)
	emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	emblem.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(emblem)
	var t := GearScreen.label(title, 38, Color(1.0, 0.94, 0.8), true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(t)
	var line := GearScreen.ornament_line(320)
	line.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(line)
	fill.call(col)
	col.visible = false
	return col


func _menu_button(col: Control, text: String, main: bool, action: Callable) -> Button:
	var b := GearScreen.button(text, main)
	b.custom_minimum_size = Vector2(320, 50)
	b.add_theme_font_size_override("font_size", 19)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(action)
	col.add_child(b)
	return b


func _main_buttons(col: Control) -> void:
	_menu_button(col, "Fortsetzen", true, close)
	_menu_button(col, "Einstellungen", false, _show_page.bind("settings"))
	_hub_button = _menu_button(col, "Zum Hub zurückkehren", false, _show_page.bind("hub"))
	_menu_button(col, "Spiel beenden", false, _show_page.bind("quit"))
	var hint := GearScreen.label("Esc – weiterspielen", 14, Color(1, 1, 1, 0.45))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(hint)


func _settings_rows(col: Control) -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", GearScreen.fancy_style(GOLD.darkened(0.3)))
	panel.custom_minimum_size = Vector2(400, 0)
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(panel)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 14)
	panel.add_child(rows)

	var set_volume := func(v: float) -> void:
		GameSettings.volume = v
		GameSettings.apply()
	var set_sens := func(v: float) -> void:
		GameSettings.mouse_sens = v
	var set_full := func(on: bool) -> void:
		GameSettings.fullscreen = on
		GameSettings.apply()
	var set_vsync := func(on: bool) -> void:
		GameSettings.vsync = on
		GameSettings.apply()
	var set_fps := func(v: int) -> void:
		GameSettings.max_fps = v
		GameSettings.apply()
		_sync_fps_buttons()
	var set_blur := func(on: bool) -> void:
		GameSettings.motion_blur = on
		GameSettings.apply()
	var set_bloom := func(on: bool) -> void:
		GameSettings.bloom = on
		GameSettings.apply()
	var pct := func(v: float) -> String: return "%d %%" % roundi(v * 100.0)
	var times := func(v: float) -> String: return "%.1f×" % v
	_slider_row(rows, "Lautstärke", GameSettings.volume, 0.0, 1.0, set_volume, pct)
	_slider_row(rows, "Mausempfindlichkeit", GameSettings.mouse_sens, 0.3, 2.5, set_sens, times)
	_fullscreen = _toggle_row(rows, "Vollbild", GameSettings.fullscreen, set_full)
	_vsync = _toggle_row(rows, "VSync", GameSettings.vsync, set_vsync)
	_choice_row(rows, "Bildrate", [["60", 60], ["120", 120], ["Unbegrenzt", 0]], set_fps)
	_motion_blur = _toggle_row(rows, "Bewegungsunschärfe", GameSettings.motion_blur, set_blur)
	_bloom = _toggle_row(rows, "Bloom", GameSettings.bloom, set_bloom)

	_menu_button(col, "Zurück", true, func() -> void:
		GameSettings.save()
		_show_page("main"))


func _slider_row(parent: Control, text: String, value: float, lo: float, hi: float, changed: Callable, fmt: Callable) -> void:
	var box := VBoxContainer.new()
	var head := HBoxContainer.new()
	var name_l := GearScreen.label(text, 17, Color(1, 1, 1, 0.85))
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_l)
	var val := GearScreen.label(fmt.call(value), 17, GOLD, true)
	head.add_child(val)
	box.add_child(head)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 0.01
	s.value = value
	s.focus_mode = Control.FOCUS_NONE
	_style_slider(s)
	s.value_changed.connect(func(v: float) -> void:
		val.text = fmt.call(v)
		changed.call(v))
	box.add_child(s)
	parent.add_child(box)


func _toggle_row(parent: Control, text: String, on: bool, changed: Callable) -> CheckButton:
	var row := HBoxContainer.new()
	var name_l := GearScreen.label(text, 17, Color(1, 1, 1, 0.85))
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_l)
	var cb := CheckButton.new()
	cb.button_pressed = on
	cb.focus_mode = Control.FOCUS_NONE
	cb.toggled.connect(changed)
	row.add_child(cb)
	parent.add_child(row)
	return cb


## Zeile mit mehreren Auswahlknöpfen (z. B. Bildrate 60 / 120 / Unbegrenzt).
func _choice_row(parent: Control, text: String, options: Array, changed: Callable) -> void:
	var row := HBoxContainer.new()
	var name_l := GearScreen.label(text, 17, Color(1, 1, 1, 0.85))
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_l)
	var group := ButtonGroup.new()
	for opt: Array in options:
		var b := GearScreen.button(opt[0], false)
		b.custom_minimum_size = Vector2(0, 32)
		b.add_theme_font_size_override("font_size", 14)
		b.toggle_mode = true
		b.button_group = group
		var on := GearScreen.box_style(Color(0.2, 0.14, 0.06, 0.96), GOLD, 8, 6)
		b.add_theme_stylebox_override("pressed", on)
		b.add_theme_stylebox_override("hover_pressed", on)
		b.add_theme_color_override("font_pressed_color", Color(1.0, 0.94, 0.8))
		b.add_theme_color_override("font_hover_pressed_color", Color.WHITE)
		var value: int = opt[1]
		b.pressed.connect(func() -> void: changed.call(value))
		row.add_child(b)
		_fps_buttons[value] = b
	parent.add_child(row)
	_sync_fps_buttons()


func _sync_fps_buttons() -> void:
	for v: int in _fps_buttons:
		(_fps_buttons[v] as Button).set_pressed_no_signal(v == GameSettings.max_fps)


func _style_slider(s: HSlider) -> void:
	var track := GearScreen.box_style(Color(0.15, 0.13, 0.2), Color(1, 1, 1, 0.15), 4, 0, 1)
	track.content_margin_top = 3
	track.content_margin_bottom = 3
	s.add_theme_stylebox_override("slider", track)
	var fill := GearScreen.box_style(GOLD.darkened(0.2), GOLD, 4, 0, 1)
	fill.content_margin_top = 3
	fill.content_margin_bottom = 3
	s.add_theme_stylebox_override("grabber_area", fill)
	s.add_theme_stylebox_override("grabber_area_highlight", fill)


func _confirm_hub(col: Control) -> void:
	var l := GearScreen.label("Der Fortschritt dieser Expedition geht verloren.\nDeine Ausrüstung bleibt erhalten.", 17, Color(1, 1, 1, 0.75))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(l)
	_menu_button(col, "Ja, zum Hub", true, func() -> void:
		close()
		Expedition.reset()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		SceneLoader.change_scene(HUB_SCENE))
	_menu_button(col, "Abbrechen", false, _show_page.bind("main"))


func _confirm_quit(col: Control) -> void:
	var l := GearScreen.label("Deine Ausrüstung ist gespeichert.", 17, Color(1, 1, 1, 0.75))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(l)
	_menu_button(col, "Beenden", true, func() -> void: get_tree().quit())
	_menu_button(col, "Abbrechen", false, _show_page.bind("main"))


func _show_page(name: String) -> void:
	for key: String in _pages:
		(_pages[key] as Control).visible = key == name
