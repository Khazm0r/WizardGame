shader_type spatial;
// Kampfkreis aus einem Bild (weiße Linien auf Schwarz). Die Helligkeit wird
// zur Deckkraft, die Farbe kommt von der Schule. Dreht sich langsam.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D circle_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 school_color : source_color = vec4(0.45, 0.55, 1.0, 1.0);
uniform float intensity = 1.0;
uniform float rotation_speed = 0.012;
uniform float pulse : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 p = UV - 0.5;
	float a = TIME * rotation_speed * TAU;
	p = mat2(vec2(cos(a), -sin(a)), vec2(sin(a), cos(a))) * p;
	vec2 uv = p + 0.5;
	vec3 tex = texture(circle_tex, uv).rgb;
	float lum = max(tex.r, max(tex.g, tex.b));
	lum *= step(length(p), 0.5);
	float line = smoothstep(0.06, 0.75, lum);
	// kräftige, gesättigte Schulfarbe mit dunklem Saum, damit der Kreis
	// auch auf hellem Boden gut zu sehen ist
	vec3 col = school_color.rgb;
	float grey = dot(col, vec3(0.299, 0.587, 0.114));
	col = clamp(mix(vec3(grey), col, 1.6), 0.0, 1.0);
	float halo = smoothstep(0.0, 0.3, lum);
	vec3 lit = mix(col * 0.9, col + vec3(0.35), line * (0.25 + pulse * 0.5)) * intensity;
	ALBEDO = mix(col * 0.12, lit, line);
	ALPHA = clamp(max(line, halo * 0.6) * (0.95 + pulse * 0.05), 0.0, 1.0);
}
