shader_type canvas_item;
// Kampfübergang: das eingefrorene Bild der Welt wirbelt um den Gegner,
// zersplittert in Aether-Strahlen und blendet in gleißendes Licht.

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec2 center = vec2(0.5);
uniform float aspect = 1.7778;
uniform float swirl = 1.0;          // 0 = nur Zoom/Blende (Rückweg), 1 = voller Wirbel
uniform vec4 tint : source_color = vec4(0.62, 0.78, 1.0, 1.0);

void fragment() {
	vec2 d = UV - center;
	d.x *= aspect;
	float r = length(d);
	float p = progress;
	// Wirbel: innen stärker
	float ang = swirl * p * p * 5.5 * (1.0 - smoothstep(0.0, 1.1, r));
	d = mat2(vec2(cos(ang), -sin(ang)), vec2(sin(ang), cos(ang))) * d;
	// Zoom auf den Gegner zu
	d *= 1.0 - 0.55 * p;
	d.x /= aspect;
	vec3 c = texture(TEXTURE, clamp(center + d, vec2(0.0), vec2(1.0))).rgb;

	// entsättigen und in Aetherfarbe tönen
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(c, l * tint.rgb * 1.35, smoothstep(0.1, 0.6, p) * 0.75);

	// Strahlen, die vom Gegner ausgehen
	float a = atan(d.y * aspect, d.x);
	float rays = pow(abs(sin(a * 9.0 + p * 4.0)), 18.0) * smoothstep(0.15, 0.8, p) * swirl;
	c += tint.rgb * rays * 0.9 * smoothstep(0.0, 0.5, r);

	// Lichtblitz zum Schluss
	vec3 white = mix(vec3(1.0), tint.rgb, 0.15);
	c = mix(c, white, smoothstep(0.62, 1.0, p));
	COLOR = vec4(c, 1.0);
}
