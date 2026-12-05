shader_type spatial;

// Polierter Marmorboden mit Fugen im Kreismuster
uniform sampler2D vein_noise : filter_linear_mipmap, repeat_enable;
uniform vec3 base_a : source_color = vec3(0.95, 0.93, 0.99);
uniform vec3 base_b : source_color = vec3(0.78, 0.75, 0.91);
uniform vec3 line_color : source_color = vec3(0.66, 0.62, 0.84);
uniform float ring_spacing = 2.4;
// Fugen glimmen wie Aether-Runen (Energie 0 = aus)
uniform vec3 line_glow : source_color = vec3(0.45, 0.7, 1.0);
uniform float line_glow_energy = 0.0;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float n = texture(vein_noise, wpos.xz * 0.025).r;
	vec3 c = mix(base_a, base_b, smoothstep(0.35, 0.95, n) * 0.7);
	float r = length(wpos.xz);
	float fr = fract(r / ring_spacing);
	float ring = 1.0 - smoothstep(0.0, 0.025, min(fr, 1.0 - fr));
	float a = atan(wpos.z, wpos.x);
	float seg = PI / 16.0;
	float fa = fract(a / seg);
	float spoke = 1.0 - smoothstep(0.0, 0.05, min(fa, 1.0 - fa) * seg * r);
	float lines = max(ring, spoke) * step(9.8, r);
	c = mix(c, line_color, lines * 0.55);
	ALBEDO = c;
	ROUGHNESS = 0.12 + n * 0.12;
	SPECULAR = 0.6;
	EMISSION = line_glow * lines * line_glow_energy * (0.75 + 0.25 * sin(TIME * 0.8 + r * 0.35));
}
