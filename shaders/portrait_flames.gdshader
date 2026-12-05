shader_type canvas_item;
render_mode blend_premul_alpha;   // leuchtet additiv, Alpha dunkelt hellen Hintergrund leicht ab
// Lodernde Flammen um den Rahmen des Spielerporträts (Ultimate bereit).
// Das Rechteck ist größer als der Rahmen (oben am meisten Platz, weil Flammen steigen).
// frame_pos/frame_size: Rahmen in Pixeln innerhalb des Rechtecks.

uniform vec2 rect_size = vec2(164.0, 210.0);
uniform vec2 frame_pos = vec2(26.0, 56.0);
uniform vec2 frame_size = vec2(112.0, 132.0);
uniform float radius = 7.0;
uniform float flame_len = 44.0;                 // Länge der Flammenzungen an der Seite
uniform float intensity : hint_range(0.0, 1.0) = 1.0;
uniform vec3 col_core : source_color = vec3(1.0, 0.97, 0.82);
uniform vec3 col_gold : source_color = vec3(1.0, 0.824, 0.353);   // #FFD25A
uniform vec3 col_orange : source_color = vec3(1.0, 0.42, 0.06);
uniform vec3 col_red : source_color = vec3(0.75, 0.05, 0.0);

// weiches Wertrauschen (quintische Glättung, gedrehte Oktaven -> keine Blöcke)
float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	const mat2 rot = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * vnoise(p);
		p = rot * p * 2.02 + vec2(11.3, 5.7);
		a *= 0.5;
	}
	return v;
}

float sd_round_rect(vec2 p, vec2 half_size, float r) {
	vec2 q = abs(p) - half_size + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 px = UV * rect_size;
	vec2 half_size = frame_size * 0.5;
	vec2 q = px - (frame_pos + half_size);
	float t = TIME;

	float d0 = sd_round_rect(q, half_size, radius);
	// Flammen steigen: Punkte über dem Rahmen werden „nach unten“ gezogen,
	// dadurch sind die Zungen oben lang, an den Seiten nach oben gebogen, unten kurz.
	vec2 qs = q + vec2(0.0, 0.5 * max(d0, 0.0));
	float d = sd_round_rect(qs, half_size, radius);

	// zwei Schichten Rauschen, unterschiedlich schnell nach oben, mit Domain-Warping
	vec2 uv = px * vec2(0.030, 0.018);
	vec2 w = vec2(fbm(uv * 1.3 + vec2(0.0, t * 0.9)), fbm(uv * 1.3 + vec2(5.2, t * 1.1 + 1.3)));
	float n1 = fbm(uv + 0.9 * w + vec2(0.0, t * 1.6));
	float n2 = fbm(uv * 2.1 + 0.6 * w + vec2(3.1, t * 2.7));
	float n = n1 * 0.65 + n2 * 0.35;

	// Höhe über dem Rahmen relativ zur Zungenlänge
	float h = max(d, 0.0) / flame_len;
	float fire = n * 2.1 - h * 1.15 - 0.3;
	fire = smoothstep(0.0, 0.95, fire);
	// innen (auf dem Bild) keine Flammen, nur der Leuchtsaum
	fire *= smoothstep(-1.0, 2.5, d0);

	// Farbe: weiß-gelber Kern am Rahmen -> Gold -> Orange -> tiefrote Spitzen
	vec3 col = mix(col_red, col_orange, smoothstep(0.05, 0.4, fire));
	col = mix(col, col_gold, smoothstep(0.45, 0.75, fire));
	col = mix(col, col_core, smoothstep(0.85, 1.0, fire) * exp(-h * 4.0));
	vec3 flame = col * fire * 1.35;

	// goldener Rahmen: dünne helle Linie + weicher Schein, pulsiert sanft
	float pulse = 0.8 + 0.2 * sin(t * 2.6) + 0.06 * sin(t * 7.3 + q.x * 0.08);
	float line = exp(-abs(d0) * 0.9);
	float glow = exp(-max(d0, 0.0) / 9.0) * smoothstep(-4.0, 0.0, d0);
	vec3 rim = (col_core * line * 0.9 + col_gold * glow * 0.45) * pulse;

	// an den Rändern des Rechtecks weich auslaufen
	vec2 edge = min(px, rect_size - px);
	float k = intensity * smoothstep(0.0, 8.0, min(edge.x, edge.y));
	vec3 c = (flame + rim) * k;
	// etwas Deckkraft, damit Rot und Orange auch vor hellem Hintergrund lesbar bleiben
	float a = clamp(smoothstep(0.0, 0.5, fire) * 0.6 + glow * 0.15, 0.0, 1.0) * k;
	COLOR = vec4(c, a);
}
