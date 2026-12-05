shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// Wirbelnde Portalfläche für Shard-Tor und Anker
uniform vec4 inner_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 outer_color : source_color = vec4(0.45, 0.8, 1.0, 1.0);
uniform float intensity = 1.5;
uniform float swirl_speed = 1.0;
uniform float radius = 0.9;
uniform float strength = 1.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float sw = sin(a * 4.0 + r * 12.0 - TIME * swirl_speed * 2.5) * 0.5 + 0.5;
	float sw2 = sin(a * 7.0 - r * 20.0 + TIME * swirl_speed * 1.7) * 0.5 + 0.5;
	vec3 c = mix(inner_color.rgb, outer_color.rgb, smoothstep(0.0, radius, r));
	c += (sw * 0.35 + sw2 * 0.15) * (1.0 - r);
	float mask = 1.0 - smoothstep(radius - 0.05, radius, r);
	ALBEDO = c * intensity;
	ALPHA = mask * mix(0.95, 0.55, r) * strength;
}
