shader_type spatial;
// Klarer Bergbach: am Ufer durchsichtig, in der Mitte jadegrün, mit ziehenden Wellen.
render_mode blend_mix, depth_draw_always, cull_back;

uniform vec3 shallow : source_color = vec3(0.32, 0.5, 0.46);
uniform vec3 deep : source_color = vec3(0.04, 0.16, 0.17);
uniform sampler2D wave_a : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D wave_b : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear, repeat_disable;
uniform vec2 flow = vec2(0.09, -0.02);   // Fließrichtung (Weltkoordinaten pro Sekunde, grob)

varying vec3 w_pos;

void vertex() {
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = w_pos.xz;
	float t = TIME;
	vec3 n1 = texture(wave_a, uv * 0.09 + flow * t * 0.6).rgb;
	vec3 n2 = texture(wave_b, uv * 0.21 + flow * t * 1.1 + vec2(0.3, 0.7)).rgb;
	NORMAL_MAP = normalize(mix(n1, n2, 0.5));
	NORMAL_MAP_DEPTH = 0.7;

	float raw = texture(depth_tex, SCREEN_UV).r;
	vec4 ground = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	float thick = max(0.0, VERTEX.z - ground.z / ground.w);
	float depth = smoothstep(0.0, 1.4, thick);
	ALBEDO = mix(shallow, deep, depth);
	// heller Schaum dort, wo das Wasser flach über Steine läuft
	float foam = (1.0 - smoothstep(0.0, 0.12, thick)) * 0.5;
	ALBEDO = mix(ALBEDO, vec3(0.85, 0.9, 0.88), foam);
	ROUGHNESS = 0.05;
	SPECULAR = 0.6;
	ALPHA = mix(0.55, 0.95, depth) * smoothstep(0.0, 0.03, thick);
}
