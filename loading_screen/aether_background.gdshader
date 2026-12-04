// Aetherwake – animierter Aether-Nebel für den Ladebildschirm
shader_type canvas_item;

uniform vec3 col_deep : source_color = vec3(0.020, 0.016, 0.060);
uniform vec3 col_violet : source_color = vec3(0.230, 0.110, 0.460);
uniform vec3 col_teal : source_color = vec3(0.040, 0.330, 0.430);
uniform vec3 col_glow : source_color = vec3(0.300, 0.450, 0.850);
uniform float speed = 0.035;
uniform vec2 aspect = vec2(1.7778, 1.0);       // wird vom Skript gesetzt
uniform vec2 circle_center = vec2(0.5, 0.36);  // Position des Magiekreises (UV)
uniform float title_y = 0.665;                 // Höhe des Titels (UV)

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
			   mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * noise(p);
		p = p * 2.03 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 uv = UV * aspect;
	float t = TIME * speed;

	// Verwirbelter Nebel (Domain Warping)
	vec2 q = vec2(fbm(uv * 1.6 + vec2(0.0, t)), fbm(uv * 1.6 + vec2(5.2, -t)));
	float n = fbm(uv * 2.2 + 2.5 * q + vec2(t * 0.7, t * 0.3));

	vec3 col = col_deep;
	col = mix(col, col_violet, smoothstep(0.35, 0.85, n) * 0.85);
	col = mix(col, col_teal, smoothstep(0.30, 0.75, q.x * n * 1.6) * 0.55);

	// Weiches Leuchten hinter Magiekreis und Titel
	vec2 d = (UV - circle_center) * aspect;
	col += col_glow * exp(-dot(d, d) * 7.0) * 0.40;
	vec2 dt = (UV - vec2(0.5, title_y)) * aspect * vec2(0.9, 4.0);
	col += col_glow * exp(-dot(dt, dt) * 6.0) * 0.18;

	// Funkelnde Sterne
	vec2 grid = UV * aspect * 180.0;
	vec2 cell = floor(grid);
	float s = hash(cell);
	float twinkle = 0.5 + 0.5 * sin(TIME * (1.0 + s * 4.0) + s * 40.0);
	float star = step(0.993, s) * twinkle * smoothstep(0.35, 0.0, length(fract(grid) - 0.5));
	col += vec3(0.80, 0.90, 1.00) * star * 0.8;

	// Vignette
	vec2 v = UV - 0.5;
	col *= 1.0 - dot(v, v) * 1.7;

	COLOR = vec4(col, 1.0);
}
