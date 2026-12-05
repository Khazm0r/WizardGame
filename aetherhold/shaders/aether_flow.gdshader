shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Aether-Fälle: fließen nach oben
uniform vec4 color : source_color = vec4(0.75, 0.95, 1.0, 1.0);
uniform float intensity = 1.6;
uniform float speed = 0.35;

void fragment() {
	float facing = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float s = fract(UV.y * 7.0 + TIME * speed + sin(UV.x * 18.85) * 0.08);
	float streak = smoothstep(0.0, 0.25, s) * smoothstep(1.0, 0.55, s);
	float ends = smoothstep(0.0, 0.12, UV.y) * smoothstep(1.0, 0.7, UV.y);
	ALBEDO = color.rgb * intensity * (0.35 + streak) * pow(facing, 1.5) * ends;
}
