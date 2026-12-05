shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;
// Urwaldbach: durchscheinendes Türkis, sanftes Fließen, weiße Schaumstreifen.
// UV.x = Abstand zur Bachmitte in Metern (mit Vorzeichen), UV.y = Strecke entlang des Bachs.
// COLOR.r = Gefälle (1 = kleiner Wasserfall -> viel Schaum).
// Die Wassertiefe kommt aus dem Tiefenbild: flach = hell und schaumig, tief = dunkler.

uniform vec3 shallow : source_color = vec3(0.3, 0.92, 0.82);
uniform vec3 deep : source_color = vec3(0.02, 0.5, 0.62);
uniform float flow_speed = 0.55;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear, repeat_disable;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	float fall = COLOR.r;
	float t = TIME * flow_speed * (1.0 + fall * 2.5);
	// wie viel Wasser liegt zwischen Oberfläche und Grund?
	float raw = texture(depth_tex, SCREEN_UV).r;
	vec4 ground = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	float thick = max(0.0, VERTEX.z - ground.z / ground.w);
	// langgezogene Wellen, die mit der Strömung wandern
	float w1 = noise(vec2(UV.x * 1.6, UV.y * 0.45 - t));
	float w2 = noise(vec2(UV.x * 3.1 + 7.0, UV.y * 0.9 - t * 1.6));
	float wave = w1 * 0.65 + w2 * 0.35;
	float depth = smoothstep(0.05, 0.75, thick);
	vec3 col = mix(shallow, deep, depth * 0.85);
	col += (wave - 0.5) * 0.16;
	// Schaum: schmale Streifen in der Strömung, Saum am Ufer und an Steinen, viel im Gefälle
	float streak = smoothstep(0.66, 0.72, noise(vec2(UV.x * 4.5, UV.y * 0.3 - t * 1.2)));
	streak *= smoothstep(0.3, 0.55, w2) * depth;
	float rim = 1.0 - smoothstep(0.0, 0.16 + 0.14 * w2, thick);
	rim *= 0.6 + 0.4 * sin(UV.y * 2.3 - t * 3.0 + w1 * 6.0);
	float white = smoothstep(0.3, 0.6, fall * (0.55 + wave));
	float foam = clamp(max(max(streak * 0.85, rim * 0.9), white), 0.0, 1.0);
	ALBEDO = mix(col, vec3(0.95, 1.0, 1.0), foam);
	EMISSION = col * 0.2 + vec3(0.8, 0.95, 0.95) * foam * 0.6;   // leichtes Leuchten; Schaum bleibt auch im Schatten weiß
	ROUGHNESS = mix(0.08, 0.6, foam);
	METALLIC = 0.0;
	SPECULAR = 0.6;
	// am Ufer weich auslaufen
	ALPHA = mix(0.78, 0.97, max(foam, depth * 0.5)) * smoothstep(0.0, 0.05, thick);
}
