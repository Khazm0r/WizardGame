extends SceneTree
## Erzeugt bessere Texturen für das Ostasien-Kit (ersetzt die verrauschten Originale in
## res://ostasien/models/textures/; die Originale liegen weiter im Ordner Ostasien_Kit).
##  * Holz (rot lackiert, dunkel, hell): echte Maserung entlang V, Abnutzung am Lack
##  * Stein, Putz: weiche Flecken in mehreren Größen statt Pixelrauschen
##  * Normal-Maps aus geglätteten Höhenfeldern, Stärke automatisch begrenzt
##  * Übrige Normal-Maps (Ziegel, Fels, Erde, Gras, Bambus, Bronze, Papier, Rinde) werden
##    aus der Helligkeit der vorhandenen Albedo neu berechnet
## godot --headless --path . -s res://tools/ostasien_texturen.gd

const OUT := "res://ostasien/models/textures/"
const N := 1024


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	_wood("holz_rot", Color("8e2219"), Color("b8352a"), Color("cf4c38"), 0.07, 20, true)
	_wood("holz_dunkel", Color("3a2419"), Color("5b3b2b"), Color("7d5638"), 0.0, 30, false)
	_wood("holz_hell", Color("7a5a3e"), Color("a07a55"), Color("c49c6e"), 0.0, 40, false)
	_stone()
	_plaster()
	for k in ["dachziegel", "fels", "erde", "gras", "bambus", "bronze", "papier", "papier_rot", "rinde"]:
		_normal_from_albedo(k)
	print("Texturen fertig in %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	quit()


# ---------------------------------------------------------------- Felder

## Nahtloses Rauschen 0..1 (Float). ax/ay strecken (klein = lang gezogen in dieser Richtung).
func _field(freq: float, octaves: int, seed: int, ax := 1.0, ay := 1.0, kind := FastNoiseLite.TYPE_SIMPLEX_SMOOTH) -> PackedFloat32Array:
	var n := FastNoiseLite.new()
	n.seed = seed
	n.noise_type = kind
	n.frequency = freq
	n.fractal_octaves = octaves
	var f := PackedFloat32Array()
	f.resize(N * N)
	var w := float(N)
	for y in N:
		var fy := y / w
		for x in N:
			var fx := x / w
			# vier versetzte Abfragen gemischt -> nahtlos in beide Richtungen
			var a := n.get_noise_2d(x * ax, y * ay)
			var b := n.get_noise_2d((x - N) * ax, y * ay)
			var c := n.get_noise_2d(x * ax, (y - N) * ay)
			var d := n.get_noise_2d((x - N) * ax, (y - N) * ay)
			f[y * N + x] = lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fy)
	return _normalize(f)


func _normalize(f: PackedFloat32Array) -> PackedFloat32Array:
	var s := f.duplicate()
	s.sort()
	var lo := s[int(s.size() * 0.005)]
	var hi := s[int(s.size() * 0.995)]
	var k := 1.0 / maxf(hi - lo, 0.0001)
	for i in f.size():
		f[i] = clampf((f[i] - lo) * k, 0.0, 1.0)
	return f


## Kastenunschärfe mit Umbruch an den Rändern (nahtlos bleibt nahtlos)
func _blur(f: PackedFloat32Array, r: int) -> PackedFloat32Array:
	if r <= 0:
		return f
	var tmp := PackedFloat32Array()
	tmp.resize(N * N)
	var inv := 1.0 / (2 * r + 1)
	for y in N:
		var row := y * N
		var acc := 0.0
		for k in range(-r, r + 1):
			acc += f[row + posmod(k, N)]
		for x in N:
			tmp[row + x] = acc * inv
			acc += f[row + posmod(x + r + 1, N)] - f[row + posmod(x - r, N)]
	var out := PackedFloat32Array()
	out.resize(N * N)
	for x in N:
		var acc := 0.0
		for k in range(-r, r + 1):
			acc += tmp[posmod(k, N) * N + x]
		for y in N:
			out[y * N + x] = acc * inv
			acc += tmp[posmod(y + r + 1, N) * N + x] - tmp[posmod(y - r, N) * N + x]
	return out


func _ramp(t: float, stops: Array) -> Color:
	t = clampf(t, 0.0, 1.0)
	for i in stops.size() - 1:
		var a: Array = stops[i]
		var b: Array = stops[i + 1]
		if t <= b[0]:
			return (a[1] as Color).lerp(b[1], (t - a[0]) / maxf(b[0] - a[0], 0.0001))
	return stops[-1][1]


# ---------------------------------------------------------------- Speichern

func _save_albedo(name: String, cols: PackedColorArray) -> void:
	var img := Image.create(N, N, false, Image.FORMAT_RGB8)
	for y in N:
		for x in N:
			img.set_pixel(x, y, cols[y * N + x])
	img.save_jpg(ProjectSettings.globalize_path(OUT + name + "_albedo.jpg"), 0.94)
	print("ok ", name, "_albedo")


## Normal-Map aus Höhe: die Neigung wird so skaliert, dass die steilsten 2 % etwa "tilt" erreichen.
func _save_normal(name: String, h: PackedFloat32Array, tilt := 0.35) -> void:
	var dxs := PackedFloat32Array()
	var dys := PackedFloat32Array()
	dxs.resize(N * N)
	dys.resize(N * N)
	var mags := PackedFloat32Array()
	mags.resize(N * N)
	for y in N:
		for x in N:
			var dx := (h[y * N + posmod(x + 1, N)] - h[y * N + posmod(x - 1, N)]) * 0.5
			var dy := (h[posmod(y - 1, N) * N + x] - h[posmod(y + 1, N) * N + x]) * 0.5   # v zeigt nach oben
			dxs[y * N + x] = dx
			dys[y * N + x] = dy
			mags[y * N + x] = sqrt(dx * dx + dy * dy)
	mags.sort()
	var k := tilt / maxf(mags[int(mags.size() * 0.98)], 0.00001)
	var img := Image.create(N, N, false, Image.FORMAT_RGB8)
	for y in N:
		for x in N:
			var v := Vector3(-dxs[y * N + x] * k, -dys[y * N + x] * k, 1.0).normalized()
			img.set_pixel(x, y, Color(v.x * 0.5 + 0.5, v.y * 0.5 + 0.5, v.z * 0.5 + 0.5))
	img.save_jpg(ProjectSettings.globalize_path(OUT + name + "_normal.jpg"), 0.95)
	print("ok ", name, "_normal")


# ---------------------------------------------------------------- Materialien

## Holz mit Jahresringen entlang V (Bild senkrecht), dazu feine Fasern und große Tonflecken.
## wear > 0: Lack an einigen Stellen abgerieben (dunkles Holz darunter).
func _wood(name: String, dark: Color, base: Color, light: Color, wear: float, seed: int, lacquer: bool) -> void:
	var warp := _field(0.004, 4, seed, 1.0, 0.08)        # lang gezogen entlang V
	var fibers := _field(0.05, 3, seed + 1, 1.0, 0.05)
	var tone := _field(0.003, 3, seed + 2)
	var wmask := _field(0.012, 4, seed + 3) if wear > 0.0 else PackedFloat32Array()
	var cols := PackedColorArray()
	cols.resize(N * N)
	var h := PackedFloat32Array()
	h.resize(N * N)
	var ring_amt := 0.35 if lacquer else 1.0   # unter dem Lack sieht man die Maserung nur schwach
	for i in N * N:
		var x := i % N
		var rings := sin((x / float(N) * 22.0 + warp[i] * 3.0) * TAU) * 0.5 + 0.5
		rings = pow(rings, 2.4)
		var t := 0.5 + (rings - 0.35) * 0.55 * ring_amt + (fibers[i] - 0.5) * 0.25 * ring_amt + (tone[i] - 0.5) * 0.35
		var c := _ramp(t, [[0.0, dark], [0.5, base], [1.0, light]])
		var hh := rings * 0.5 + fibers[i] * 0.3 + tone[i] * 0.2
		if wear > 0.0:
			var w := clampf((wmask[i] - (1.0 - wear)) * 8.0, 0.0, 1.0)
			c = c.lerp(Color("4a2c22").lerp(Color("6b4330"), fibers[i]), w * 0.85)
			hh -= w * 0.25
		cols[i] = c
		h[i] = hh
	_save_albedo(name, cols)
	_save_normal(name, _blur(h, 1), 0.22 if lacquer else 0.35)


## Granit: große helle/dunkle Wolken, mittlere Körnung, wenige Risse, etwas Moos.
func _stone() -> void:
	var big := _field(0.003, 4, 1)
	var mid := _field(0.02, 4, 2)
	var grain := _blur(_field(0.12, 2, 3), 1)
	var crack := _field(0.008, 5, 4, 1.0, 1.0, FastNoiseLite.TYPE_PERLIN)
	var moss := _field(0.006, 4, 7)
	var cols := PackedColorArray()
	cols.resize(N * N)
	var h := PackedFloat32Array()
	h.resize(N * N)
	for i in N * N:
		var cr := clampf(1.0 - absf(crack[i] - 0.5) * 90.0, 0.0, 1.0) * clampf((mid[i] - 0.68) * 8.0, 0.0, 1.0)
		var t := big[i] * 0.55 + mid[i] * 0.3 + grain[i] * 0.15
		var c := _ramp(t, [[0.0, Color("6d717d")], [0.45, Color("8c909b")], [0.8, Color("a7a8b0")], [1.0, Color("bdbbbd")]])
		c = c.darkened(cr * 0.35)
		var m := clampf((moss[i] - 0.66) * 4.0, 0.0, 1.0) * clampf((0.6 - big[i]) * 3.0, 0.0, 1.0)
		c = c.lerp(Color("66804a"), m * 0.5)
		cols[i] = c
		h[i] = big[i] * 0.3 + mid[i] * 0.45 + grain[i] * 0.25 - cr * 0.3
	_save_albedo("stein", cols)
	_save_normal("stein", _blur(h, 1), 0.4)


## Kalkputz: warmes Weiß, weiche Flecken, etwas Schmutz, feine Kellenstruktur.
func _plaster() -> void:
	var big := _field(0.004, 4, 50)
	var mid := _field(0.025, 3, 51)
	var stain := _field(0.006, 4, 52)
	var cols := PackedColorArray()
	cols.resize(N * N)
	var h := PackedFloat32Array()
	h.resize(N * N)
	for i in N * N:
		var c := _ramp(big[i] * 0.7 + mid[i] * 0.3, [[0.0, Color("d3c7ae")], [0.5, Color("e5dbc5")], [1.0, Color("f0e9da")]])
		var s := clampf((stain[i] - 0.62) * 3.0, 0.0, 1.0)
		c = c.lerp(Color("b4a486"), s * 0.22)
		cols[i] = c
		h[i] = big[i] * 0.3 + mid[i] * 0.7
	_save_albedo("putz", cols)
	_save_normal("putz", _blur(h, 2), 0.18)


## Neue Normal-Map aus der Helligkeit der vorhandenen Albedo (geglättet, Stärke begrenzt).
func _normal_from_albedo(name: String) -> void:
	var path := ProjectSettings.globalize_path(OUT + name + "_albedo.jpg")
	if not FileAccess.file_exists(path):
		return
	var img := Image.load_from_file(path)
	if img.get_width() != N:
		img.resize(N, N, Image.INTERPOLATE_LANCZOS)
	var h := PackedFloat32Array()
	h.resize(N * N)
	for y in N:
		for x in N:
			h[y * N + x] = img.get_pixel(x, y).get_luminance()
	var tilt := 0.45 if name in ["dachziegel", "fels", "rinde"] else 0.28
	_save_normal(name, _blur(h, 2 if name != "dachziegel" else 1), tilt)
