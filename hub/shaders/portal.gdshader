// Wirbelnde Portalfläche im Shard-Tor.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 color : source_color = vec4(0.55, 0.7, 1.0, 1.0);
uniform float intensity = 1.8;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float swirl = 0.5 + 0.5 * sin(a * 5.0 + r * 9.0 - TIME * 2.0);
	float edge = smoothstep(1.0, 0.75, r);
	ALBEDO = color.rgb * intensity * edge * (0.35 + 0.65 * swirl) * (0.4 + r);
}
