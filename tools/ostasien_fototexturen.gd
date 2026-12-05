extends SceneTree
## Übernimmt CC0-Fototexturen von ambientCG (2K-JPG) in das Ostasien-Kit.
## Schreibt je Material _albedo.jpg, _normal.jpg und _rough.jpg nach res://ostasien/models/textures/
## (die Kit-Modelle greifen über die Dateinamen darauf zu; Maßstab regelt shenlan_arena.gd).
##
##   godot --headless --path . -s res://tools/ostasien_fototexturen.gd -- --src=<Ordner mit den entpackten Paketen>
##
## Erwartet im Ordner die entpackten Pakete Wood049, Wood051, Plaster001, Rock030, Grass004, Ground048.
## Holz wird um 90° gedreht (Maserung entlang V wie im Kit). Rot lackiertes Holz entsteht aus der
## Maserung von Wood049 (eingefärbt, Normal-Map abgeschwächt, weil der Lack die Poren füllt).
## Stein und Dachziegel bleiben bei tools/ostasien_texturen.gd. Läuft dieses Skript danach noch
## einmal, nicht ostasien_texturen.gd hinterher starten: das würde Holz und Putz wieder überschreiben.

const OUT := "res://ostasien/models/textures/"
const N := 2048
## Mittlere Farbe je Material (aus den vorherigen Kit-Texturen): die Fotos werden kanalweise darauf
## gebracht, damit Abendstimmung und Farbabstimmung der Welt bleiben und nur die Details neu sind.
const TARGET := {
	"gras": Color8(97, 126, 57),
	"erde": Color8(138, 114, 90),
	"fels": Color8(121, 118, 123),
	"putz": Color8(227, 217, 195),
	"holz_dunkel": Color8(91, 59, 42),
	"holz_hell": Color8(159, 122, 85),
}

var src := ""


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--src="):
			src = a.trim_prefix("--src=")
	if src == "" or not DirAccess.dir_exists_absolute(src):
		push_error("--src=<Ordner> fehlt oder existiert nicht")
		quit(1)
		return
	var t0 := Time.get_ticks_msec()
	_copy("Wood051", "holz_dunkel", true)
	_copy("Wood049", "holz_hell", true)
	_copy("Plaster001", "putz", false)
	_copy("Rock030", "fels", false)
	_copy("Grass004", "gras", false)
	_copy("Ground048", "erde", false)
	_lacquer("Wood049", "holz_rot")
	print("Fototexturen fertig in %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	quit()


func _load(id: String, map: String) -> Image:
	var img := Image.load_from_file("%s/%s/%s_2K-JPG_%s.jpg" % [src, id, id, map])
	img.convert(Image.FORMAT_RGB8)
	if img.get_width() != N:
		img.resize(N, N, Image.INTERPOLATE_LANCZOS)
	return img


func _save(img: Image, name: String) -> void:
	img.save_jpg(ProjectSettings.globalize_path(OUT + name + ".jpg"), 0.92)
	print("ok ", name)


## Normal-Map um 90° im Uhrzeigersinn drehen: Bild drehen und die Neigung mitdrehen (GL: x rechts, y oben).
func _rotate_normal(img: Image) -> void:
	img.rotate_90(CLOCKWISE)
	for y in N:
		for x in N:
			var c := img.get_pixel(x, y)
			img.set_pixel(x, y, Color(c.g, 1.0 - c.r, c.b))


func _copy(id: String, name: String, rotate: bool) -> void:
	var col := _load(id, "Color")
	var nrm := _load(id, "NormalGL")
	var rgh := _load(id, "Roughness")
	if TARGET.has(name):
		_match(col, TARGET[name])
	if rotate:
		col.rotate_90(CLOCKWISE)
		rgh.rotate_90(CLOCKWISE)
		_rotate_normal(nrm)
	_save(col, name + "_albedo")
	_save(nrm, name + "_normal")
	_save(rgh, name + "_rough")


## Rot lackiertes Holz: Helligkeit der Maserung -> Rotverlauf, Normal-Map zu 40 %, Lack glatt.
func _lacquer(id: String, name: String) -> void:
	var col := _load(id, "Color")
	var nrm := _load(id, "NormalGL")
	col.rotate_90(CLOCKWISE)
	_rotate_normal(nrm)
	var mean := 0.0
	for y in range(0, N, 8):
		for x in range(0, N, 8):
			mean += col.get_pixel(x, y).get_luminance()
	mean /= float((N / 8) * (N / 8))
	var dark := Color("7e1d16")
	var base := Color("b02f24")
	var light := Color("c94634")
	var rough := Image.create(N, N, false, Image.FORMAT_RGB8)
	for y in N:
		for x in N:
			var l := col.get_pixel(x, y).get_luminance()
			var t := clampf(0.5 + (l - mean) * 2.2, 0.0, 1.0)
			var c := dark.lerp(base, t * 2.0) if t < 0.5 else base.lerp(light, t * 2.0 - 1.0)
			col.set_pixel(x, y, c)
			var n := nrm.get_pixel(x, y)
			var v := Vector3((n.r - 0.5) * 0.4, (n.g - 0.5) * 0.4, n.b - 0.5).normalized()
			nrm.set_pixel(x, y, Color(v.x * 0.5 + 0.5, v.y * 0.5 + 0.5, v.z * 0.5 + 0.5))
			var r := 0.36 + (1.0 - t) * 0.12   # in den dunklen Poren etwas matter
			rough.set_pixel(x, y, Color(r, r, r))
	_save(col, name + "_albedo")
	_save(nrm, name + "_normal")
	_save(rough, name + "_rough")


## Farbe kanalweise auf den Zielmittelwert bringen (Gain in Linear-Näherung; Details bleiben).
func _match(img: Image, target: Color) -> void:
	var m := Vector3.ZERO
	var n := 0
	for y in range(0, N, 8):
		for x in range(0, N, 8):
			var c := img.get_pixel(x, y)
			m += Vector3(c.r, c.g, c.b)
			n += 1
	m /= float(n)
	var g := Vector3(target.r / maxf(m.x, 0.01), target.g / maxf(m.y, 0.01), target.b / maxf(m.z, 0.01))
	for y in N:
		for x in N:
			var c := img.get_pixel(x, y)
			img.set_pixel(x, y, Color(minf(c.r * g.x, 1.0), minf(c.g * g.y, 1.0), minf(c.b * g.z, 1.0)))