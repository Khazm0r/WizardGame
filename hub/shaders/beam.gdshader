// Leuchtender Lichtstrahl (Aether-Säulen, Wasserfälle aus Licht, Turmstrahl).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 color : source_color = vec4(0.65, 0.75, 1.0, 1.0);
uniform float intensity = 2.5;
uniform float fade_ends = 0.15;
uniform float flow_speed = 0.6;

void fragment() {
	float v = UV.y;
	float ends = smoothstep(0.0, fade_ends, v) * (1.0 - smoothstep(1.0 - fade_ends, 1.0, v));
	float facing = pow(clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 1.6);
	float flow = 0.75 + 0.25 * sin(v * 40.0 - TIME * flow_speed * 6.0);
	ALBEDO = color.rgb * intensity * ends * facing * flow;
}
