shader_type canvas_item;
// Öffnet die neue Szene: ein Lichtkreis weitet sich aus der Bildmitte,
// am Rand leuchtet ein Aether-Ring.

uniform float progress : hint_range(0.0, 1.0) = 0.0;   // 0 = alles hell, 1 = ganz offen
uniform float aspect = 1.7778;
uniform vec4 tint : source_color = vec4(0.62, 0.78, 1.0, 1.0);

void fragment() {
	vec2 d = UV - 0.5;
	d.x *= aspect;
	float r = length(d);
	// leicht welliger Rand
	float a = atan(d.y, d.x);
	float edge = progress * 1.25 + sin(a * 7.0 + progress * 9.0) * 0.015;
	float outside = smoothstep(edge - 0.06, edge + 0.02, r);
	float ring = exp(-abs(r - edge) * 28.0) * (1.0 - progress);
	vec3 white = mix(vec3(1.0), tint.rgb, 0.15);
	vec3 c = white + tint.rgb * ring;
	float alpha = clamp(outside + ring * 0.8, 0.0, 1.0) * (1.0 - smoothstep(0.85, 1.0, progress));
	COLOR = vec4(c, alpha);
}
