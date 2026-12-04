shader_type canvas_item;
// Bewegtes Kartenbild in den Farben der Schule, mit einem Zeichen je Kartenart.
// Platzhalter, solange es für die Karte kein gemaltes Bild in assets/cards/ gibt.

uniform vec4 color_a : source_color = vec4(1.0, 0.45, 0.15, 1.0);
uniform vec4 color_b : source_color = vec4(0.15, 0.03, 0.02, 1.0);
uniform int kind = 0;       // 0 Angriff, 1 Heilung, 2 Schild, 3 Klinge
uniform float seed = 0.0;
uniform float aspect = 1.5;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 3; i++) {
		v += a * noise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

float sd_box(vec2 p, vec2 b) {
	vec2 d = abs(p) - b;
	return length(max(d, vec2(0.0))) + min(max(d.x, d.y), 0.0);
}

float emblem(vec2 p) {
	if (kind == 1) {   // Kreuz
		return min(sd_box(p, vec2(0.085, 0.27)), sd_box(p, vec2(0.27, 0.085))) - 0.03;
	}
	if (kind == 2) {   // Schild
		return max(-p.y - 0.27, length(vec2(abs(p.x) + 0.17, p.y + 0.27)) - 0.45);
	}
	if (kind == 3) {   // Klinge
		float blade = (abs(p.x) / 0.1 + abs(p.y + 0.04) / 0.32 - 1.0) * 0.09;
		float guard = sd_box(p - vec2(0.0, 0.17), vec2(0.17, 0.028)) - 0.01;
		return min(blade, guard);
	}
	float a = atan(p.y, p.x);   // Stern
	return length(p) - (0.13 + 0.2 * pow(abs(cos(a * 2.0)), 6.0) + 0.07 * pow(abs(sin(a * 2.0)), 6.0));
}

void fragment() {
	vec2 p = (UV - 0.5) * vec2(aspect, 1.0);
	float flow = fbm(p * 2.2 + vec2(seed * 7.0, TIME * 0.35 + seed));
	float swirl = fbm(p * 3.4 - vec2(TIME * 0.2, seed * 3.0) + flow);
	float m = smoothstep(0.2, 0.85, flow * 0.7 + swirl * 0.4 + (0.45 - length(p)) * 0.7);
	vec3 col = mix(color_b.rgb, color_a.rgb, m);
	col += color_a.rgb * pow(swirl, 4.0) * 0.9;

	float pulse = 1.0 + 0.05 * sin(TIME * 2.2 + seed * 10.0);
	float d = emblem(p / pulse);
	float fill = smoothstep(0.012, -0.012, d);
	float halo = exp(-max(d, 0.0) * 13.0);
	col += mix(color_a.rgb, vec3(1.0), 0.5) * halo * 0.55;
	col = mix(col, vec3(1.0, 0.97, 0.86), fill * 0.95);
	col *= 1.0 - 0.55 * smoothstep(0.35, 0.95, length(p));
	COLOR = vec4(col, 1.0);
}
