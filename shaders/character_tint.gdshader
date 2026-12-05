shader_type spatial;
// Farbschleier ?ber einer Figur (material_overlay), z. B. Raureif: am Rand kr?ftiger und leicht leuchtend.
render_mode blend_mix, depth_draw_never, cull_back;

uniform vec4 tint : source_color = vec4(0.6, 0.85, 1.0, 0.5);

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = tint.rgb;
	EMISSION = tint.rgb * rim * 0.9 * tint.a;
	ROUGHNESS = 0.5;
	ALPHA = tint.a * (0.25 + 0.75 * rim);
}
