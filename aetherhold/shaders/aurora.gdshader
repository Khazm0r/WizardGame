shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Nordlicht über dem Frostschleier
uniform vec3 color_a : source_color = vec3(0.45, 1.0, 0.8);
uniform vec3 color_b : source_color = vec3(0.7, 0.55, 1.0);
uniform float intensity = 1.4;

void fragment() {
	float wave = sin(UV.x * 12.0 + TIME * 0.4) * 0.08 + sin(UV.x * 29.0 - TIME * 0.7) * 0.03;
	float v = UV.y + wave;
	float band = smoothstep(0.05, 0.35, v) * smoothstep(1.0, 0.5, v);
	float streaks = 0.55 + 0.45 * sin(UV.x * 140.0 + TIME * 0.8);
	float edge = smoothstep(0.0, 0.15, UV.x) * smoothstep(1.0, 0.85, UV.x);
	vec3 c = mix(color_a, color_b, UV.x + wave);
	ALBEDO = c * band * streaks * edge * intensity;
}
