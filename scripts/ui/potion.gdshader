shader_type canvas_item;
// Trank: unterhalb des Flüssigkeitsspiegels die volle Flasche, darüber die leere.
// fill 1 = voll, 0 = leer. Der Spiegel wackelt leicht und leuchtet.
// Ein schwarzer Rand um die Flasche hebt sie vom Hintergrund ab (kein Panel dahinter).

uniform sampler2D full_tex : source_color, filter_linear_mipmap;
uniform sampler2D outline_tex : filter_linear_mipmap;   // r = schwarzer Rand, g = weicher Schein
uniform float fill : hint_range(0.0, 1.0) = 1.0;
uniform float slosh = 0.0;          // Wellen beim Trinken
uniform float top = 0.49;           // Spiegel bei voller Flasche (Bildhöhe)
uniform float bottom = 0.84;        // Boden der Flüssigkeit
uniform float dim = 0.0;            // ausgegraut, wenn nicht anklickbar
uniform float view = 0.92;          // gezeigter Bildausschnitt (1 = ganzes Bild)
uniform vec4 outline_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec4 glow_color : source_color = vec4(0.4, 0.9, 0.5, 0.0);   // Leuchten außen (Hover)

// Alpha der Flasche (voll oder leer) an einer Stelle; außerhalb des Bildes 0.
float shape(sampler2D tex, vec2 uv) {
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) return 0.0;
	return max(texture(tex, uv).a, texture(full_tex, uv).a);
}

void fragment() {
	// Ausschnitt um die Flasche (sie füllt etwa x 0.26–0.74, y 0.11–0.89 des Bildes),
	// mit Platz für den Rand
	vec2 uv = (UV - 0.5) * view + vec2(0.5, 0.51);
	bool inside = uv.x >= 0.0 && uv.y >= 0.0 && uv.x <= 1.0 && uv.y <= 1.0;
	vec4 empty = inside ? texture(TEXTURE, uv) : vec4(0.0);
	vec4 full = inside ? texture(full_tex, uv) : vec4(0.0);
	float wave = sin(uv.x * 18.0 + TIME * 7.0) * 0.012 * slosh + sin(uv.x * 7.0 - TIME * 3.0) * 0.004;
	float line = mix(bottom, top, fill) + wave;
	float below = smoothstep(line - 0.006, line + 0.006, uv.y) * step(0.001, fill);
	vec4 c = mix(empty, full, below);
	// heller Saum am Flüssigkeitsspiegel
	float rim = exp(-abs(uv.y - line) * 160.0) * step(0.001, fill) * full.a;
	c.rgb += vec3(0.5, 1.0, 0.55) * rim * 0.6;
	float l = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	c.rgb = mix(c.rgb, vec3(l) * 0.7, dim);

	// schwarzer Rand und Schein: vorberechnet (potion_outline_ui.png, r = Rand, g = Schein)
	vec2 ot = inside ? texture(outline_tex, uv).rg : vec2(0.0);
	float edge = ot.r;
	float halo = ot.g;
	vec4 o = vec4(outline_color.rgb, outline_color.a * smoothstep(0.0, 1.0, edge));
	// sanftes Leuchten außerhalb des Randes (nur beim Hover / Trinken)
	vec4 g = vec4(glow_color.rgb, glow_color.a * smoothstep(0.0, 0.6, halo) * (1.0 - o.a));
	vec4 back = mix(g, o, o.a);
	back.a = max(o.a, g.a);
	// Flasche über den Rand legen
	COLOR = vec4(mix(back.rgb, c.rgb, c.a), c.a + back.a * (1.0 - c.a));
}
