shader_type canvas_item;
// Minimap: runder Ausschnitt der von oben fotografierten Welt rund um die Spielfigur.
// Außerhalb des Fotos wird ein gemalter Wald (Baumkronen und Wiesen) erzeugt,
// damit die Karte nie schwarz wird.

uniform sampler2D map_tex : source_color, filter_linear, repeat_disable;
uniform vec2 center = vec2(0.5);   // Spielfigur in der Kartentextur (0..1)
uniform float span = 0.5;          // wie viel der Karte der Kreis zeigt (Anteil)
uniform float world_size = 170.0;  // Kantenlänge des Fotos in Metern

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x),
		mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

// Baumkronen von oben: Zellen mit runden Kronen, dazwischen Wiese
vec3 forest(vec2 m) {
	float meadow = noise(m * 0.035);
	vec3 grass = mix(vec3(0.33, 0.52, 0.22), vec3(0.42, 0.6, 0.27), noise(m * 0.2));
	vec2 cell = floor(m / 4.0);
	vec2 local = fract(m / 4.0) - 0.5;
	float crown = 0.0;
	float shade = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 o = vec2(float(x), float(y));
			vec2 h = vec2(hash(cell + o), hash(cell + o + 7.3));
			if (hash(cell + o + 3.1) < 0.25 + meadow * 0.5) {
				continue;   // hier steht kein Baum
			}
			vec2 p = o + (h - 0.5) * 0.6 - local;
			float r = 0.42 + h.x * 0.25;
			float d = length(p) / r;
			crown = max(crown, 1.0 - smoothstep(0.85, 1.0, d));
			shade = max(shade, (1.0 - smoothstep(0.0, 1.0, d)) * (0.5 + 0.5 * dot(normalize(p + 0.001), vec2(0.6, 0.8))));
		}
	}
	vec3 leaf = mix(vec3(0.16, 0.34, 0.16), vec3(0.3, 0.52, 0.22), shade);
	leaf *= 0.85 + 0.3 * noise(m * 1.3);
	return mix(grass, leaf, crown);
}

void fragment() {
	vec2 d = UV - 0.5;
	float r = length(d);
	vec2 uv = center + d * span;
	vec4 shot = texture(map_tex, clamp(uv, vec2(0.0), vec2(1.0)));
	vec3 photo = shot.rgb;
	vec3 fill = forest((uv - 0.5) * world_size);
	// weich vom Foto in den gemalten Wald überblenden
	vec2 edge = min(uv, 1.0 - uv);
	float inside = smoothstep(0.0, 0.03, min(edge.x, edge.y)) * smoothstep(0.2, 0.9, shot.a);
	vec3 c = mix(fill, photo, inside);
	// etwas gemalter: leicht entsättigt, warm getönt, Rand abgedunkelt
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(c, vec3(l) * vec3(1.05, 1.0, 0.85), 0.2);
	c *= 1.0 - smoothstep(0.32, 0.5, r) * 0.4;
	float alpha = 1.0 - smoothstep(0.49, 0.5, r);
	COLOR = vec4(c, alpha);
}
