shader_type canvas_item;
render_mode blend_add;
// Rahmen der Todesstoß-Karte.
// mode 0 (hinter der Karte, größer als sie): lodernde Glut um den Rand, aufsteigende Funken.
// mode 1 (über der Karte): Lauflichter und feines Glitzern auf dem Goldrand.

uniform vec2 rect_size = vec2(220.0, 300.0);   // Größe dieses Rechtecks in Pixeln
uniform vec2 card_size = vec2(176.0, 256.0);   // Größe der Karte (mittig darin)
uniform float radius = 15.0;
uniform float intensity = 1.0;                 // gedämpft, solange man nicht dran ist
uniform int mode = 0;
uniform vec4 hot : source_color = vec4(1.0, 0.84, 0.42, 1.0);
uniform vec4 ember : source_color = vec4(1.0, 0.22, 0.06, 1.0);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float sd_box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

// Funken in einem Raster, das langsam nach oben wandert
float embers(vec2 p, float cell, float speed, float seed) {
	vec2 q = p + vec2(sin(p.y * 0.05 + TIME) * 4.0, TIME * speed);
	vec2 id = floor(q / cell);
	float r = hash(id + seed);
	vec2 off = vec2(hash(id + 3.1 + seed), hash(id + 7.7 + seed)) - 0.5;
	vec2 local = fract(q / cell) - 0.5 - off * 0.55;
	float flick = 0.5 + 0.5 * sin(TIME * (4.0 + r * 6.0) + r * 40.0);
	return smoothstep(0.13, 0.0, length(local)) * step(0.55, r) * flick;
}

void fragment() {
	vec2 p = UV * rect_size - rect_size * 0.5;
	float d = sd_box(p, card_size * 0.5, radius);
	float ang = atan(p.y, p.x);
	// zwei Lichter, die den Rahmen umrunden
	float run = pow(max(cos(ang * 2.0 - TIME * 1.7), 0.0), 14.0);
	vec3 col = vec3(0.0);
	float a = 0.0;
	if (mode == 0) {
		float out_d = max(d, 0.0);
		// Flammen steigen auf: oben höher als unten
		float up = 0.6 + 0.8 * smoothstep(card_size.y * 0.5, -card_size.y * 0.5, p.y);
		float flame = noise(vec2(p.x * 0.07, p.y * 0.05 + TIME * 2.2)) * 0.7
			+ noise(vec2(p.x * 0.16, p.y * 0.12 + TIME * 3.4)) * 0.3;
		float glow = exp(-out_d / (5.5 * up)) * (0.35 + 0.75 * flame);
		glow *= 0.8 + 0.2 * sin(TIME * 3.1);
		glow += run * exp(-out_d / 6.0) * 0.9;
		col = mix(ember.rgb, hot.rgb, exp(-out_d / 3.5) * 0.8 + run * 0.3);
		float sparks = embers(p, 15.0, 26.0, 0.0) * smoothstep(-4.0, 2.0, d) * smoothstep(24.0, 6.0, d);
		col = mix(col, hot.rgb, sparks);
		a = (glow * smoothstep(-3.0, 0.5, d) + sparks * 1.2);
	} else {
		// Goldrand liegt etwa 2..7 px innerhalb der Kante
		float band = smoothstep(-8.0, -6.0, d) * (1.0 - smoothstep(-2.5, -1.0, d));
		float glint = pow(noise(vec2(ang * 30.0, TIME * 1.5)), 6.0) * 2.0;
		col = mix(hot.rgb, vec3(1.0), run * 0.6);
		a = band * (run * 0.95 + glint * 0.25);
		// inneres Glimmen am Rand, ganz schwach (Text bleibt lesbar)
		a += smoothstep(-16.0, -7.0, d) * (1.0 - band) * step(d, -7.0) * 0.06 * (0.6 + 0.4 * sin(TIME * 2.3));
	}
	COLOR = vec4(col, clamp(a, 0.0, 1.0) * intensity);
}
