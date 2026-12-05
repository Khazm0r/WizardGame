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
// Nacht: ab welcher Höhe Sterne erscheinen, wie viele, und ein violett-blaues Nebelband (0 = aus)
uniform float star_start = 0.45;
uniform float star_amount = 1.0;
uniform float nebula = 0.0;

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
	float tw = 0.6 + 0.4 * sin(TIME * 1.7 + fract(sin(dot(sp, vec2(4.1, 7.3))) * 99.0) * 6.28);
	float star = step(0.9965, fract(sin(dot(sp, vec2(12.9898, 78.233))) * 43758.5453));
	col += star * tw * smoothstep(star_start, star_start + 0.25, y) * (0.5 + attack) * star_amount;
	// feinere, schwächere Sterne
	vec2 sp2 = floor(dir.xz / max(y, 0.05) * 320.0);
	float star2 = step(0.993, fract(sin(dot(sp2, vec2(39.34, 11.13))) * 24634.63));
	col += star2 * 0.25 * smoothstep(star_start, star_start + 0.3, y) * star_amount;
	// Nebelband quer über den Himmel
	if (nebula > 0.0 && y > 0.0) {
		vec2 nu = dir.xz / (y + 0.35) * 0.35;
		float nb = texture(cloud_noise, nu + vec2(0.13, TIME * 0.0006)).r * 0.65 + texture(cloud_noise, nu * 3.1).r * 0.35;
		float across = exp(-pow(dot(normalize(dir), normalize(vec3(0.8, 0.55, -0.25))), 2.0) * 9.0);
		float neb = smoothstep(0.38, 0.85, nb) * across * smoothstep(0.02, 0.2, y);
		col += mix(vec3(0.12, 0.05, 0.22), vec3(0.05, 0.16, 0.3), nb) * neb * 1.6 * nebula;
	}

	COLOR = col;
}
