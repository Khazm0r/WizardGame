shader_type spatial;
// Leuchtender Kampfkreis mit drehendem Runenring.
// Auf ein PlaneMesh legen; "pulse" (0..1) vom Skript setzen, wenn gezaubert wird.
// blend_mix statt blend_add: so bleibt die Schulfarbe auch auf hellem Boden sichtbar.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 school_color : source_color = vec4(0.45, 0.55, 1.0, 1.0);
uniform float intensity = 1.6;
uniform float rotation_speed = 0.03;
uniform float pulse : hint_range(0.0, 1.0) = 0.0;
uniform int spokes = 8;
uniform float rune_count = 48.0;

float ring(float r, float center, float width) {
	return smoothstep(width, 0.0, abs(r - center));
}

float hash(float n) {
	return fract(sin(n * 91.7) * 43758.5453);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x) / TAU; // -0.5 .. 0.5
	float t = TIME * rotation_speed;

	float m = 0.0;
	// Ringe
	m += ring(r, 0.96, 0.012);
	m += ring(r, 0.87, 0.006);
	m += ring(r, 0.56, 0.008) * 0.8;
	m += ring(r, 0.50, 0.004) * 0.5;

	// Drehender Runenring zwischen den beiden äußeren Ringen
	float ra = (a + t) * rune_count;
	float cell = floor(ra);
	float f = fract(ra);
	float band = step(0.89, r) * step(r, 0.945);
	float rh = (r - 0.89) / 0.055; // 0..1 innerhalb des Bandes
	float h = hash(cell);
	// einfache "Glyphen": senkrechter Strich + zufälliger Querstrich
	float glyph = smoothstep(0.08, 0.0, abs(f - 0.5));
	glyph += smoothstep(0.08, 0.0, abs(rh - h)) * step(0.25, f) * step(f, 0.75);
	glyph += step(0.6, h) * smoothstep(0.08, 0.0, abs(f - 0.5 - (rh - 0.5) * 0.6));
	m += clamp(glyph, 0.0, 1.0) * band * 0.9;

	// Gegenläufige Speichen zwischen innerem und äußerem Ring
	float sa = fract((a - t * 2.0) * float(spokes));
	float d = min(sa, 1.0 - sa) / float(spokes) * TAU * r;
	m += smoothstep(0.012, 0.0, d) * step(0.56, r) * step(r, 0.87) * 0.45;

	// Weiches Leuchten im Inneren
	m += smoothstep(1.0, 0.0, r) * 0.06;
	m *= step(r, 1.0);

	float glow = intensity * (1.0 + pulse * 2.5);
	ALBEDO = school_color.rgb * glow;
	ALPHA = clamp(m * 1.2, 0.0, 1.0);
}
