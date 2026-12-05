shader_type sky;

// Himmel von Aetherhold: ewige goldene Stunde.
uniform vec3 top_color : source_color = vec3(0.20, 0.22, 0.50);
uniform vec3 mid_color : source_color = vec3(0.47, 0.56, 0.92);
uniform vec3 horizon_color : source_color = vec3(1.0, 0.80, 0.64);
uniform vec3 below_color : source_color = vec3(0.74, 0.70, 0.90);
uniform vec3 sun_color : source_color = vec3(1.0, 0.88, 0.66);
uniform vec3 cloud_lit : source_color = vec3(1.0, 0.93, 0.86);
uniform vec3 cloud_shade : source_color = vec3(0.62, 0.60, 0.86);
uniform sampler2D cloud_noise : filter_linear_mipmap, repeat_enable;
uniform float sun_size = 0.035;
// 0 = Ruhe, 1 = Angriff in Akt 3 (wird von hub.gd gesetzt)
uniform float attack = 0.0;

void sky() {
	vec3 dir = EYEDIR;
	float y = dir.y;
	vec3 col;
	if (y >= 0.0) {
		col = mix(horizon_color, mid_color, smoothstep(0.0, 0.22, y));
		col = mix(col, top_color, smoothstep(0.22, 0.95, y));
	} else {
		col = mix(horizon_color, below_color, smoothstep(0.0, -0.18, y));
	}
	vec3 att_top = vec3(0.07, 0.02, 0.14);
	vec3 att_mid = vec3(0.40, 0.14, 0.45);
	vec3 att_hor = vec3(1.0, 0.45, 0.65);
	vec3 att = y >= 0.0 ? mix(mix(att_hor, att_mid, smoothstep(0.0, 0.22, y)), att_top, smoothstep(0.22, 0.95, y)) : mix(att_hor, vec3(0.35, 0.16, 0.42), smoothstep(0.0, -0.18, y));
	col = mix(col, att, attack);

	// Sonne und Glühen
	float d = distance(dir, LIGHT0_DIRECTION);
	vec3 sc = mix(sun_color, vec3(1.0, 0.5, 0.8), attack);
	col += sc * (smoothstep(sun_size, sun_size * 0.6, d) * 3.0 + exp(-d * 5.0) * 0.45 + exp(-d * 1.6) * 0.12);

	// Wolkenbänder
	if (y > 0.0) {
		vec2 uv = dir.xz / (y + 0.12) * 0.22 + vec2(TIME * 0.0015, 0.0);
		float n = texture(cloud_noise, uv).r * 0.7 + texture(cloud_noise, uv * 2.3 + 0.37).r * 0.3;
		float band = smoothstep(0.03, 0.12, y) * (1.0 - smoothstep(0.35, 0.75, y));
		float m = smoothstep(0.52, 0.78, n) * band;
		float lit = clamp(exp(-d * 2.2) * 1.2 + 0.35, 0.0, 1.0);
		vec3 cc = mix(cloud_shade, cloud_lit, lit);
		cc = mix(cc, vec3(0.55, 0.22, 0.55), attack);
		col = mix(col, cc, m * 0.75);
	}

	// Sterne oben
	vec2 sp = floor(dir.xz / max(y, 0.05) * 140.0);
	float star = step(0.9965, fract(sin(dot(sp, vec2(12.9898, 78.233))) * 43758.5453));
	col += star * smoothstep(0.45, 0.9, y) * (0.5 + attack);

	COLOR = col;
}
