shader_type spatial;
// Standkreis unter einer Figur (Spieler- bzw. Gegnerkreis): doppelter Ring mit
// Runen-Strichen dazwischen, weichem Leuchten und dunklem Saum. Liegt flach auf
// dem Boden, wird aber normal von Füßen und Beinen verdeckt (Tiefentest an).
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 ring_color : source_color = vec4(1.0, 0.8, 0.35, 1.0);
uniform float intensity = 1.0;      // 1 = am Zug, kleiner = gedämpft
uniform float pulse : hint_range(0.0, 1.0) = 0.0;
uniform float rotation_speed = 0.02;
uniform float ticks = 28.0;

float band(float r, float c, float w) {
	return 1.0 - smoothstep(w * 0.5, w * 0.5 + 0.012, abs(r - c));
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;          // -1..1
	float r = length(p);
	float ang = atan(p.y, p.x) + TIME * rotation_speed * TAU;

	float outer = band(r, 0.93, 0.045);
	float inner = band(r, 0.78, 0.022);
	float inner2 = band(r, 0.70, 0.012) * 0.7;
	// Runen-Striche zwischen den Ringen
	float seg = fract(ang / TAU * ticks);
	float tick = (1.0 - smoothstep(0.08, 0.14, abs(seg - 0.5))) * band(r, 0.855, 0.06);
	tick *= 0.85;
	float line = clamp(max(max(outer, inner), max(inner2, tick)), 0.0, 1.0);

	// weiches Leuchten innen und um die Ringe
	float fill = smoothstep(0.95, 0.2, r) * 0.18 * (0.6 + pulse * 0.6);
	float halo = exp(-abs(r - 0.93) * 14.0) * 0.55 + exp(-abs(r - 0.78) * 20.0) * 0.3;
	halo *= step(r, 1.0) + (1.0 - step(r, 1.0)) * smoothstep(1.0, 0.97, r);

	vec3 col = ring_color.rgb;
	float grey = dot(col, vec3(0.299, 0.587, 0.114));
	col = clamp(mix(vec3(grey), col, 1.4), 0.0, 1.0);
	vec3 lit = (col + vec3(0.3) * (0.4 + pulse * 0.6)) * (0.75 + 0.25 * intensity);
	ALBEDO = mix(col * mix(0.25, 0.7, fill * 3.0), lit, line);
	float a = max(line, max(halo, fill));
	ALPHA = clamp(a * mix(0.45, 1.0, intensity) * smoothstep(1.0, 0.985, r), 0.0, 1.0);
}
