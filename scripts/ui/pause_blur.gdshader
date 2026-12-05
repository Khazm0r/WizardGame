shader_type canvas_item;
// Pausemenü: verschwommener, abgedunkelter Hintergrund.

uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
uniform float amount : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	float lod = 3.2 * amount;
	vec3 c = textureLod(screen, SCREEN_UV, lod).rgb;
	// leichte Vignette, kühler Ton
	vec2 d = SCREEN_UV - 0.5;
	float v = 1.0 - dot(d, d) * 1.4;
	c = mix(c, c * vec3(0.55, 0.55, 0.75) * v, 0.75 * amount);
	COLOR = vec4(c, 1.0);
}
