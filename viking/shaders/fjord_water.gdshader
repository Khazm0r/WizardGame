shader_type spatial;
// Kaltes Fjordwasser: dunkel, ruhig, spiegelt den grauen Himmel.
// Am Ufer heller und mit Eisrand, auf dem offenen Wasser treiben ein paar Eisschollen.
render_mode blend_mix, depth_draw_always, cull_back;

uniform vec3 shallow : source_color = vec3(0.22, 0.33, 0.36);
uniform vec3 deep : source_color = vec3(0.03, 0.07, 0.1);
uniform sampler2D wave_a : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D wave_b : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D floes : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear, repeat_disable;

varying vec3 w_pos;

void vertex() {
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = w_pos.xz;
	float t = TIME;
	vec3 n1 = texture(wave_a, uv * 0.045 + vec2(t * 0.006, t * 0.004)).rgb;
	vec3 n2 = texture(wave_b, uv * 0.11 - vec2(t * 0.009, -t * 0.005)).rgb;
	NORMAL_MAP = normalize(mix(n1, n2, 0.5));
	NORMAL_MAP_DEPTH = 0.55;

	float raw = texture(depth_tex, SCREEN_UV).r;
	vec4 ground = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	float thick = max(0.0, VERTEX.z - ground.z / ground.w);
	float depth = smoothstep(0.0, 6.0, thick);
	vec3 col = mix(shallow, deep, depth);

	// Eisrand am Ufer und treibende Schollen
	float rim = 1.0 - smoothstep(0.0, 0.35, thick);
	float fl = texture(floes, uv * 0.045 + vec2(t * 0.0015, 0.0)).r;
	float floe = smoothstep(0.86, 0.9, fl) * step(0.55, texture(floes, uv * 0.007 + 0.5).r) * smoothstep(1.5, 4.0, thick);
	float ice = max(rim * 0.85, floe);
	ALBEDO = mix(col, vec3(0.8, 0.86, 0.92), ice);
	ROUGHNESS = mix(0.06, 0.55, ice);
	SPECULAR = 0.55;
	ALPHA = mix(0.86, 1.0, max(depth, ice)) * smoothstep(0.0, 0.04, thick);
}
