// Wolkenmeer unter der schwebenden Stadt.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec4 cloud_color : source_color = vec4(0.93, 0.91, 1.0, 1.0);
uniform vec4 shadow_color : source_color = vec4(0.62, 0.6, 0.82, 1.0);
uniform float scale = 0.004;
uniform float speed = 0.004;

void fragment() {
	vec3 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 uv = w.xz * scale;
	float n = texture(noise_tex, uv + vec2(TIME * speed, TIME * speed * 0.6)).r;
	n += 0.5 * texture(noise_tex, uv * 2.7 - vec2(TIME * speed * 1.3, 0.0)).r;
	n /= 1.5;
	float d = length(w.xz);
	ALBEDO = mix(shadow_color.rgb, cloud_color.rgb, smoothstep(0.35, 0.8, n));
	ALPHA = smoothstep(0.32, 0.62, n) * 0.95 * (1.0 - smoothstep(900.0, 1200.0, d));
}
