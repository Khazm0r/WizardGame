shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// Wolkenmeer unter dem Hub
uniform sampler2D noise_a : filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_b : filter_linear_mipmap, repeat_enable;
uniform vec3 lit_color : source_color = vec3(1.0, 0.92, 0.86);
uniform vec3 shade_color : source_color = vec3(0.62, 0.58, 0.84);
uniform float scale = 0.0035;
uniform float coverage = 0.42;
uniform float fade_radius = 750.0;
uniform float drift = 1.0;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = wpos.xz * scale;
	float n = texture(noise_a, uv + vec2(TIME * 0.0012, TIME * 0.0004) * drift).r * 0.65
		+ texture(noise_b, uv * 2.6 - vec2(TIME * 0.002, 0.0) * drift).r * 0.35;
	float a = smoothstep(coverage, coverage + 0.22, n);
	float shade = smoothstep(coverage + 0.05, coverage + 0.45, n);
	vec3 c = mix(shade_color, lit_color, shade);
	float d = length(wpos.xz) / fade_radius;
	ALBEDO = c;
	ALPHA = a * (1.0 - smoothstep(0.75, 1.0, d));
}
