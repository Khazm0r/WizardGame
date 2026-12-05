shader_type spatial;
// Schneeboden für den Hrimfjord.
// Vertexfarbe: R = festgetretener Weg (Matsch, Kies), G = Ufer/Kiesstrand, B = Platz (Steinpflaster)
// Steile Hänge werden automatisch zu Fels.
render_mode diffuse_burley;

uniform sampler2D detail : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D coarse : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 snow_a : source_color = vec3(0.84, 0.88, 0.95);
uniform vec3 snow_b : source_color = vec3(0.72, 0.78, 0.88);
uniform vec3 mud : source_color = vec3(0.33, 0.29, 0.25);
uniform vec3 slush : source_color = vec3(0.6, 0.6, 0.62);
uniform vec3 rock_a : source_color = vec3(0.3, 0.31, 0.33);
uniform vec3 rock_b : source_color = vec3(0.18, 0.19, 0.21);
uniform vec3 gravel : source_color = vec3(0.4, 0.39, 0.37);
uniform vec3 paving : source_color = vec3(0.42, 0.42, 0.44);

varying vec3 w_pos;
varying vec3 w_nrm;

void vertex() {
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w_nrm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec2 uv = w_pos.xz;
	float d1 = texture(detail, uv * 0.21).r;
	float d2 = texture(detail, uv * 0.047 + 0.37).r;
	float c = texture(coarse, uv * 0.009).r;
	// Schnee: leichte Verwehungen (großes Rauschen) und feine Körnung
	vec3 snow = mix(snow_b, snow_a, smoothstep(0.25, 0.75, c * 0.6 + d2 * 0.4));
	snow *= 0.94 + 0.06 * d1;
	// Fels auf steilen Hängen
	float rock = 1.0 - smoothstep(0.58, 0.78, w_nrm.y + (d2 - 0.5) * 0.25);
	vec3 rockc = mix(rock_b, rock_a, d1 * 0.7 + d2 * 0.3);
	// Weg: Matsch in der Mitte, Schneematsch am Rand
	float path = COLOR.r;
	float wet = smoothstep(0.35, 0.95, path + (d1 - 0.5) * 0.5);
	vec3 pathc = mix(slush, mud * (0.85 + 0.3 * d1), wet);
	float shore = COLOR.g;
	vec3 shorec = mix(gravel * (0.8 + 0.4 * d1), rock_b, smoothstep(0.6, 1.0, shore) * 0.5);
	float plaza = COLOR.b;
	// Steinpflaster: Fugen aus einem Raster
	vec2 cell = fract(uv * vec2(1.25, 0.85) + vec2(floor(uv.y * 0.85) * 0.5, 0.0));
	float joint = smoothstep(0.0, 0.06, min(min(cell.x, 1.0 - cell.x), min(cell.y, 1.0 - cell.y)));
	vec3 pave = paving * (0.75 + 0.35 * d1) * mix(0.55, 1.0, joint);
	// Schnee bleibt in den Fugen und am Rand liegen
	pave = mix(snow * 0.95, pave, smoothstep(0.25, 0.75, plaza + (joint - 0.5) * 0.6 + (d2 - 0.5) * 0.4));

	vec3 col = snow;
	col = mix(col, shorec, smoothstep(0.15, 0.6, shore));
	col = mix(col, pathc, smoothstep(0.08, 0.5, path + (d2 - 0.5) * 0.3));
	col = mix(col, pave, smoothstep(0.05, 0.4, plaza));
	col = mix(col, rockc, rock);
	ALBEDO = col;

	float snowy = (1.0 - rock) * (1.0 - smoothstep(0.1, 0.5, path)) * (1.0 - smoothstep(0.2, 0.6, shore));
	ROUGHNESS = mix(0.95, 0.7, snowy) - wet * 0.25 * (1.0 - rock);
	SPECULAR = mix(0.3, 0.45, snowy);
	NORMAL_MAP = texture(detail_normal, uv * mix(0.35, 0.18, snowy)).rgb;
	NORMAL_MAP_DEPTH = mix(1.4, 0.45, snowy);
}
