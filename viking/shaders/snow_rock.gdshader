shader_type spatial;
// Fels mit Schneekappe (für Felsbrocken und Runensteine).
// Fels: Rauschen in Weltkoordinaten (dreifach projiziert), oben Schnee.
render_mode diffuse_burley;

uniform sampler2D detail : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D detail_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 rock_a : source_color = vec3(0.36, 0.37, 0.39);
uniform vec3 rock_b : source_color = vec3(0.17, 0.18, 0.2);
uniform vec3 snow_color : source_color = vec3(0.85, 0.89, 0.96);
uniform float snow_amount : hint_range(0.0, 1.0) = 0.5;
uniform float scale = 0.6;
// Runen: leuchtende Linien (nur für Runensteine, sonst 0)
uniform float rune_glow = 0.0;
uniform vec3 rune_color : source_color = vec3(0.45, 0.8, 1.0);

varying vec3 w_pos;
varying vec3 w_nrm;
varying vec3 l_pos;

void vertex() {
	l_pos = VERTEX;
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w_nrm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

float tri(vec3 p, vec3 n, float s) {
	vec3 b = pow(abs(n), vec3(4.0));
	b /= (b.x + b.y + b.z);
	return texture(detail, p.yz * s).r * b.x + texture(detail, p.xz * s).r * b.y + texture(detail, p.xy * s).r * b.z;
}

void fragment() {
	float d1 = tri(w_pos, w_nrm, scale);
	float d2 = tri(w_pos + 3.1, w_nrm, scale * 3.3);
	vec3 rock = mix(rock_b, rock_a, d1 * 0.75 + d2 * 0.25);
	// Risse
	rock *= mix(0.55, 1.0, smoothstep(0.18, 0.32, d2));
	float up = w_nrm.y + (d1 - 0.5) * 0.5;
	float s = smoothstep(1.0 - snow_amount - 0.08, 1.0 - snow_amount + 0.08, up);
	ALBEDO = mix(rock, snow_color * (0.93 + 0.07 * d2), s);
	ROUGHNESS = mix(0.88, 0.75, s);
	vec3 b = pow(abs(w_nrm), vec3(4.0));
	b /= (b.x + b.y + b.z);
	NORMAL_MAP = texture(detail_normal, w_pos.yz * scale).rgb * b.x + texture(detail_normal, w_pos.xz * scale).rgb * b.y + texture(detail_normal, w_pos.xy * scale).rgb * b.z;
	NORMAL_MAP_DEPTH = mix(1.6, 0.4, s);
	if (rune_glow > 0.0) {
		// einfache Runenzeichen: senkrechte und schräge Striche in Bändern
		vec2 r = vec2(l_pos.x + l_pos.z, l_pos.y) * vec2(4.0, 2.6);
		vec2 cell = fract(r);
		vec2 id = floor(r);
		float h = fract(sin(dot(id, vec2(12.9898, 78.233))) * 43758.5453);
		float line1 = 1.0 - smoothstep(0.02, 0.045, abs(cell.x - 0.5));
		float line2 = 1.0 - smoothstep(0.02, 0.045, abs(cell.x - cell.y * (h > 0.5 ? 1.0 : -1.0) - (h > 0.5 ? 0.0 : 1.0)));
		float rune = max(line1, line2 * step(0.3, h)) * step(0.25, h) * (1.0 - s);
		rune *= step(0.25, l_pos.y / max(0.001, 1.0)) * step(l_pos.y, 1.6);
		EMISSION = rune_color * rune * rune_glow;
	}
}
