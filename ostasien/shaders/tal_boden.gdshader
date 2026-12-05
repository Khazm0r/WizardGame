shader_type spatial;
// Boden für das Tal von Shenlan: Gras mit Moos, Erdwege, Kies am Bach, Fels an steilen Hängen.
// CC0-Fototexturen von ambientCG (Grass004, Ground048, Rock030; Albedo + Normal Map), Koordinaten = Weltposition.
// Vertexfarbe: R = Weg (Erde), G = Bachufer (Kies und Fels), B = Tempelhof (kurz gehaltenes Moos)
render_mode diffuse_burley;

uniform sampler2D gras_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gras_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D erde_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D erde_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D fels_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D fels_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D coarse : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 gras_tint : source_color = vec3(0.86, 0.9, 0.78);
uniform vec3 moos_tint : source_color = vec3(0.62, 0.72, 0.5);
uniform vec3 trocken_tint : source_color = vec3(1.0, 0.88, 0.62);

varying vec3 w_pos;
varying vec3 w_nrm;

void vertex() {
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w_nrm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec2 uv = w_pos.xz;
	float c = texture(coarse, uv * 0.011).r;
	float c2 = texture(coarse, uv * 0.043 + 0.31).r;
	// Gras in zwei Maßstäben gemischt (keine sichtbaren Kacheln), große Flecken heller/trockener
	vec3 g1 = texture(gras_alb, uv * 0.62).rgb;
	vec3 g2 = texture(gras_alb, uv * 0.17 + 0.5).rgb;
	vec3 gras = mix(g1, g2, 0.4) * gras_tint;
	gras *= mix(vec3(1.0), trocken_tint, smoothstep(0.55, 0.8, c) * 0.55);
	gras = mix(gras * moos_tint * 1.25, gras, smoothstep(0.25, 0.6, c2));
	vec3 erde = texture(erde_alb, uv * 0.6).rgb;
	vec3 fels = mix(texture(fels_alb, uv * 0.3).rgb, texture(fels_alb, w_pos.xy * 0.3).rgb, 0.4);

	float rock = 1.0 - smoothstep(0.62, 0.8, w_nrm.y + (c2 - 0.5) * 0.25);
	float path = smoothstep(0.1, 0.55, COLOR.r + (c2 - 0.5) * 0.35);
	float bank = smoothstep(0.15, 0.6, COLOR.g + (c2 - 0.5) * 0.3);
	float hof = smoothstep(0.1, 0.5, COLOR.b);

	vec3 col = gras;
	col = mix(col, gras * moos_tint * 1.1, hof * 0.6);
	col = mix(col, mix(erde, fels * 0.85, 0.35), bank);
	col = mix(col, erde * vec3(1.02, 0.97, 0.9), path);
	col = mix(col, fels, rock);
	ALBEDO = col;

	vec3 ng = texture(gras_nrm, uv * 0.62).rgb;
	vec3 ne = texture(erde_nrm, uv * 0.6).rgb;
	vec3 nf = texture(fels_nrm, uv * 0.3).rgb;
	vec3 n = mix(ng, ne, max(path, bank));
	NORMAL_MAP = mix(n, nf, rock);
	NORMAL_MAP_DEPTH = mix(0.9, 1.3, max(rock, path));
	ROUGHNESS = mix(0.92, 0.85, rock);
	SPECULAR = 0.3;
}
