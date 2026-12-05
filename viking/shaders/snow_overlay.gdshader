shader_type spatial;
// Schneedecke über beliebigen Modellen (als material_overlay):
// Flächen, die nach oben zeigen (Dächer, Fassdeckel, Äste), bekommen Schnee.
// Undurchsichtig mit Alpha-Schnitt, damit nichts falsch sortiert wird.
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley;

uniform sampler2D detail : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float coverage : hint_range(0.0, 1.0) = 0.55;   // wie steil darf es sein (mehr = auch steilere Flächen)
uniform float softness : hint_range(0.01, 0.5) = 0.12;
uniform vec3 snow_color : source_color = vec3(0.86, 0.9, 0.97);
uniform float detail_scale = 0.35;

varying vec3 w_pos;
varying vec3 w_nrm;

void vertex() {
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w_nrm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	float n = texture(detail, w_pos.xz * detail_scale).r;
	float n2 = texture(detail, w_pos.xz * detail_scale * 3.7 + 0.31).r;
	float up = w_nrm.y + (n - 0.5) * 0.35 + (n2 - 0.5) * 0.15;
	float edge = 1.0 - coverage;
	float a = smoothstep(edge - softness, edge + softness, up);
	ALBEDO = snow_color * (0.92 + 0.08 * n2);
	ROUGHNESS = 0.82;
	SPECULAR = 0.35;
	ALPHA = a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
