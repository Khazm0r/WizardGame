shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, depth_test_disabled;
// Sichelförmiger Klingenhieb des Todesstoßes (immer zur Kamera gedreht).
// progress 0..1: die Klinge zieht von links nach rechts durch, fade blendet aus.

uniform float progress = 0.0;
uniform float fade = 1.0;
uniform float angle = 0.6;
uniform float bend = 0.35;
uniform vec4 core_color : source_color = vec4(1.0, 0.9, 0.55, 1.0);
uniform vec4 edge_color : source_color = vec4(1.0, 0.15, 0.05, 1.0);

void vertex() {
	// Billboard: Fläche zeigt immer zur Kamera, behält aber ihre Größe
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * length(MODEL_MATRIX[0].xyz),
		INV_VIEW_MATRIX[1] * length(MODEL_MATRIX[1].xyz), INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 c = (UV - 0.5) * 2.0;
	float s = sin(angle);
	float co = cos(angle);
	c = vec2(co * c.x - s * c.y, s * c.x + co * c.y);
	float x = c.x;
	float curve = bend * x * x - bend * 0.5;
	float width = 0.075 * max(1.0 - x * x, 0.0);
	float dist = abs(c.y - curve);
	float core = smoothstep(width, 0.0, dist);
	float glow = exp(-dist * 9.0) * max(1.0 - x * x, 0.0) * 0.55;
	// Aufdecken entlang der Klinge, vorne am hellsten
	float head = -1.0 + progress * 2.4;
	float shown = smoothstep(head + 0.05, head - 0.15, x);
	float tail = smoothstep(head - 1.6, head - 0.3, x);
	float m = shown * (0.35 + 0.65 * tail) * step(abs(x), 1.0);
	vec3 col = mix(edge_color.rgb, core_color.rgb, core) + vec3(1.0) * pow(core, 3.0) * 0.8;
	ALBEDO = col * 2.6;
	ALPHA = clamp((core + glow) * m * fade, 0.0, 1.0);
}
