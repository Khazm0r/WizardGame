shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Lichtstrahl: Anker -> Insel, und der Strahl des Pfeilers
uniform vec4 color : source_color = vec4(1.0, 0.48, 0.18, 1.0);
uniform float intensity = 2.5;
uniform float edge_power = 2.2;
uniform float flow_speed = 1.0;
uniform float stripe_scale = 40.0;

void fragment() {
	float facing = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float core = pow(facing, edge_power);
	float stripes = 0.72 + 0.28 * sin(UV.y * stripe_scale + TIME * flow_speed * 4.0);
	float ends = smoothstep(0.0, 0.03, UV.y) * smoothstep(1.0, 0.94, UV.y);
	ALBEDO = color.rgb * intensity * stripes * core * ends;
}
