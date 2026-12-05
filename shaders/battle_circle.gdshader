shader_type spatial;
// Kampfkreis aus einem Bild (weiße Linien auf Schwarz). Die Helligkeit wird
// zur Deckkraft. Farben: Gold, Elfenbein und Weinrot (siehe uniforms).
// - Der Runenring wird radial so gedehnt, dass die beiden Standkreise genau
//   hineinpassen (Maße in Metern, siehe uniforms).
// - Der Boden im Kreis ist dunkler Stein (grauer Wirbel unter der Uhr).
// - An den Stand- und Gehilfenkreisen verblassen die Runen (darunter nur noch schwach).
// - In der Mitte liegt eine Uhr mit römischen Ziffern. Der Stundenzeiger zeigt auf den, der am
//   Zug ist (turn_dir); Zeiger in Gold mit Rubinen.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D circle_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
// edle Farbmischung: Gold, Elfenbein, Weinrot
uniform vec4 face_color : source_color = vec4(1.0, 0.93, 0.76, 1.0);    // Zifferblatt
uniform vec4 rune_color : source_color = vec4(1.0, 0.74, 0.28, 1.0);    // Runenring
uniform vec4 rim_color : source_color = vec4(0.78, 0.14, 0.13, 1.0);    // Außenring
uniform vec4 hand_gold : source_color = vec4(1.0, 0.72, 0.22, 1.0);    // Zeiger
uniform vec4 hand_shine : source_color = vec4(1.0, 0.97, 0.86, 1.0);   // Zeiger-Glanz
uniform vec4 jewel_color : source_color = vec4(0.8, 0.06, 0.1, 1.0);   // Rubine
uniform float intensity = 1.0;
uniform float rotation_speed = 0.012;
uniform float pulse : hint_range(0.0, 1.0) = 0.0;
// Maße in Metern (Mesh-Mitte = Kreismitte)
uniform float mesh_size = 11.0;       // Kantenlänge des PlaneMesh
uniform float band_inner = 2.95;      // Innenkante des Runenrings (goldene Linie liegt bei ~2.9 m)
uniform float band_outer = 5.0;       // Außenkante des Runenrings
uniform float rim_width = 0.32;       // äußerer Doppelring
uniform float rune_center = 3.91;     // Mitte der Runen im Ring (m) = Mitte zwischen den goldenen Linien
uniform float line_inner = 2.86;      // goldene Innenlinie des Runenrings (m)
uniform float line_outer = 4.96;      // goldene Außenlinie des Runenrings (m)
uniform float rune_scale = 10.5;      // Meter je Bildeinheit für die Runen (größer = größere Runen)
uniform float rune_frame = 0.5;       // Abstand der feinen Linien um die Runen von deren Mitte (m)
// Standkreise: xz-Position und Radius, darin keine Runen
uniform vec2 stand_a = vec2(0.0, 3.9);
uniform vec2 stand_b = vec2(0.0, -3.9);
uniform float stand_radius = 0.92;
// Gehilfenkreise (a = deiner, b = Gegner): xz-Position + Radius (Radius 0 = aus)
uniform vec3 minion_a = vec3(0.0);
uniform vec3 minion_b = vec3(0.0);
uniform float floor_opacity = 0.97;   // dunkler Boden im Kreis
uniform float rune_floor = 0.0;       // Runen in den Kreisen: keine (nur in den Zwischenräumen)
// Uhr = Zug-Anzeige
uniform vec2 turn_dir = vec2(0.0, 1.0);   // xz-Richtung zum Aktiven (Stundenzeiger)
uniform float star_glow : hint_range(0.0, 1.0) = 0.0;   // kurzes Aufleuchten beim Zugwechsel
uniform sampler2D clock_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float clock_radius = 2.6;     // halbe Breite des Zifferblatt-Bildes (m)
uniform float minute_speed = 0.012;   // Umdrehungen pro Sekunde

// Teile des Bildes (Radius als Anteil der Bildbreite)
const float TEX_BAND_IN = 0.335;
const float TEX_BAND_OUT = 0.477;
const float TEX_STAR = 0.318;

mat2 rot(float a) {
	return mat2(vec2(cos(a), -sin(a)), vec2(sin(a), cos(a)));
}

// --- dunkler Steinboden -------------------------------------------------------
float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * vnoise(p);
		p = p * 2.03 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return v;
}

// Bodenfarbe in Metern: innen grauer Wirbel unter der Uhr, im Runenband dunkler
// Stein, außen fast schwarz
vec3 floor_color(vec2 w, float R) {
	// Wirbel: Koordinaten je nach Radius verdreht, dreht ganz langsam
	vec2 sw = rot(R * 0.55 - TIME * 0.015) * w;
	float n = fbm(sw * 0.75 + fbm(w * 0.6) * 1.2);
	vec3 centre = mix(vec3(0.07, 0.07, 0.08), vec3(0.24, 0.24, 0.26), n);
	float stone = fbm(w * 1.6);
	vec3 band = mix(vec3(0.035, 0.035, 0.04), vec3(0.11, 0.11, 0.12), stone);
	vec3 c = mix(centre, band, smoothstep(band_inner - 0.25, band_inner + 0.05, R));
	c = mix(c, vec3(0.02), smoothstep(band_outer - 0.05, band_outer + 0.1, R));
	// zur Kreismitte hin etwas heller, damit die Uhr gut steht
	return c * (1.0 + 0.25 * (1.0 - smoothstep(0.0, band_inner, R)));
}

// Runen blenden zu einem Kreis hin weich aus; im Kreis selbst sind keine zu sehen
// (rune_floor); auf der anderen Seite des Kreises laufen sie normal weiter.
float circle_fade(vec2 w, vec2 c, float r) {
	if (r <= 0.0) {
		return 1.0;
	}
	return mix(rune_floor, 1.0, smoothstep(r, r * 1.55, length(w - c)));
}

// --- Zeiger -------------------------------------------------------------------
// Raute entlang der Zeigerachse (t = Länge, s = Abstand zur Achse); < 0 = innen
float sd_diamond(float t, float s, float c, float L, float W) {
	return (abs(t - c) / L + s / W - 1.0) * (L * W / sqrt(L * L + W * W));
}

float sd_ring(vec2 p, float r, float th) {
	return abs(length(p) - r) - th;
}

// Goldfläche mit Schliff: Kanten satt gold, Mitte fast weiß, dunkler Rand, goldener Schein.
vec4 gold_layer(float d, float bright) {
	float inside = 1.0 - smoothstep(-0.004, 0.006, d);
	float rim = (1.0 - smoothstep(0.012, 0.03, d)) * (1.0 - inside);
	float bevel = pow(clamp(-d / 0.07, 0.0, 1.0), 0.7);
	vec3 gold = mix(hand_gold.rgb * 0.75, hand_shine.rgb, bevel) * bright;
	float glow = exp(-max(d, 0.0) * 9.0) * (0.35 + star_glow * 0.5) * (1.0 - inside);
	vec3 edge = mix(hand_gold.rgb * 1.1, vec3(0.1, 0.05, 0.02), rim / max(rim + glow, 0.001));
	vec3 rgb = mix(edge, gold, inside);
	return vec4(rgb, max(inside, max(rim, glow)));
}

// roter Edelstein mit Glanzpunkt
vec4 jewel(vec2 p, float r) {
	float d = length(p) - r;
	float inside = 1.0 - smoothstep(-0.006, 0.004, d);
	float spot = 1.0 - smoothstep(0.0, r * 0.45, length(p - vec2(-0.35, 0.35) * r));
	vec3 rgb = mix(jewel_color.rgb * 0.55, jewel_color.rgb * 1.3, clamp(1.0 - length(p) / r, 0.0, 1.0));
	rgb = mix(rgb, vec3(1.0, 0.85, 0.8), spot * 0.8);
	return vec4(rgb, inside);
}

vec4 over(vec4 top, vec4 under) {
	return vec4(mix(under.rgb, top.rgb, top.a), max(top.a, under.a));
}

// Stunden- und Minutenzeiger. Der Stundenzeiger zeigt auf den, der am Zug ist (turn_dir).
vec4 clock_hands(vec2 w) {
	// Minutenzeiger: schlank, gold, dreht langsam im Uhrzeigersinn
	float ma = TIME * minute_speed * TAU;
	vec2 md = vec2(sin(ma), -cos(ma));
	float mt = dot(w, md);
	float ms = abs(md.x * w.y - md.y * w.x);
	float mw = mix(0.04, 0.015, clamp((mt + 0.4) / 2.2, 0.0, 1.0));
	float dm = max(ms - mw, max(-0.4 - mt, mt - 1.85));
	dm = min(dm, sd_diamond(mt, ms, 1.92, 0.2, 0.085));
	dm = min(dm, sd_ring(w + md * 0.5, 0.1, 0.025));
	vec4 h = gold_layer(dm, 0.85);
	// Stundenzeiger: breite Klinge, Zierring mit Rubin, Speerspitze, Gegengewicht
	vec2 hd = normalize(turn_dir);
	float ht = dot(w, hd);
	float hs = abs(hd.x * w.y - hd.y * w.x);
	float hw = mix(0.2, 0.07, clamp((ht + 0.3) / 1.5, 0.0, 1.0));
	float dh = max(hs - hw, max(-0.3 - ht, ht - 1.2));
	vec2 orn = w - hd * 0.62;
	dh = min(dh, sd_ring(orn, 0.2, 0.045));
	dh = min(dh, sd_diamond(ht, hs, 1.45, 0.45, 0.28));
	dh = min(dh, sd_diamond(ht, hs, 0.62, 0.09, 0.34));   // Querbalken am Zierring
	vec2 back = w + hd * 0.5;
	dh = min(dh, sd_ring(back, 0.15, 0.04));
	dh = min(dh, length(w) - 0.25);                         // Nabe
	h = over(gold_layer(dh, 1.0 + star_glow * 0.3), h);
	// Rubine: im Zierring, Gegengewicht, Nabe, Spitze
	h = over(jewel(orn, 0.13), h);
	h = over(jewel(back, 0.085), h);
	h = over(jewel(w, 0.12), h);
	float dt = sd_diamond(ht, hs, 1.43, 0.2, 0.11);
	h = over(vec4(mix(jewel_color.rgb, vec3(1.0, 0.8, 0.75), 0.25), 1.0 - smoothstep(-0.004, 0.004, dt)), h);
	return h;
}

void fragment() {
	vec2 w = (UV - 0.5) * mesh_size;   // Meter, x/z
	float R = length(w);
	// Meter -> Bildradius: Stern unverändert, Runenring gedehnt, Doppelring außen
	float rt;
	if (R < band_inner) {
		rt = R / band_inner * TEX_BAND_IN;
	} else if (R < band_outer) {
		rt = TEX_BAND_IN + (R - band_inner) / (band_outer - band_inner) * (TEX_BAND_OUT - TEX_BAND_IN);
	} else {
		rt = TEX_BAND_OUT + (R - band_outer) / rim_width * (0.5 - TEX_BAND_OUT);
	}
	vec2 dir = R > 0.0001 ? w / R : vec2(0.0, 1.0);
	bool star = rt < TEX_STAR;   // innen: Uhr statt Stern
	float a = TIME * rotation_speed * TAU;
	vec2 p = rot(a) * dir * rt;
	vec3 tex = texture(circle_tex, p + 0.5).rgb;
	float lum = max(tex.r, max(tex.g, tex.b));
	lum *= step(rt, 0.5);
	// Runen im Ring kleiner und unverzerrt: gleicher Maßstab radial wie entlang des
	// Kreises (rune_scale m je Bildeinheit), mittig zwischen den goldenen Linien.
	float gold_lines = 0.0;   // Randlinien des Runenrings, werden nie ausgeblendet
	if (R >= line_inner - 0.1 && R < band_outer) {
		float rr = 0.400 + (R - rune_center) / rune_scale;
		lum = 0.0;
		gold_lines = max(1.0 - smoothstep(0.028, 0.045, abs(R - line_inner)),
			1.0 - smoothstep(0.028, 0.045, abs(R - line_outer)));
		// feine Linien innen und außen um die Runen, ganz herum
		float thin = max(1.0 - smoothstep(0.01, 0.022, abs(R - (rune_center - rune_frame))),
			1.0 - smoothstep(0.01, 0.022, abs(R - (rune_center + rune_frame))));
		float frame_lines = thin * 0.9;   // werden an den Kreisen ausgeblendet wie die Runen
		if (rr > 0.356 && rr < 0.44) {
			vec3 rtex = texture(circle_tex, rot(a) * dir * rr + 0.5).rgb;
			lum = max(rtex.r, max(rtex.g, rtex.b));
		}
		lum = max(lum, frame_lines);
	}
	vec4 hand = vec4(0.0);   // Zeiger: Farbe + Deckkraft, liegt über allem
	if (star) {
		// Uhr: Zifferblatt aus der Textur (XII zeigt zum Gegner, -z), Zeiger prozedural.
		vec2 cu = w / (2.0 * clock_radius) + 0.5;
		float face = 0.0;
		if (cu.x > 0.0 && cu.x < 1.0 && cu.y > 0.0 && cu.y < 1.0) {
			vec4 ct = texture(clock_tex, cu);
			face = ct.a * max(ct.r, max(ct.g, ct.b));
		}
		lum = face;
		hand = clock_hands(w);
	}
	// Runen verblassen an den Stand- und Gehilfenkreisen
	float mask = min(circle_fade(w, stand_a, stand_radius), circle_fade(w, stand_b, stand_radius));
	mask = min(mask, min(circle_fade(w, minion_a.xy, minion_a.z), circle_fade(w, minion_b.xy, minion_b.z)));
	// der Außenring bleibt immer ganz sichtbar, die goldenen Randlinien auch
	mask = max(mask, step(band_outer, R));
	lum = max(lum * mask, gold_lines);
	float line = smoothstep(0.06, 0.75, lum);
	// Farben: Zifferblatt elfenbein, Runenring gold, Außenring weinrot
	vec3 col = mix(face_color.rgb, rune_color.rgb, smoothstep(line_inner - 0.2, line_inner - 0.06, R));
	col = mix(col, rim_color.rgb, smoothstep(band_outer - 0.02, band_outer + 0.06, R));
	float halo = smoothstep(0.0, 0.3, lum);
	float boost = 0.25 + (star ? star_glow * 0.6 : pulse * 0.5);
	vec3 lit = mix(col * 0.85, col + vec3(0.25), line * boost) * intensity;
	float outer = band_outer + rim_width;
	float floor_a = floor_opacity * (1.0 - smoothstep(outer - 0.04, outer + 0.06, R));
	// dunkler Steinboden mit einem Hauch Gold, dunkler Saum um die Linien
	vec3 base = floor_color(w, R) + rune_color.rgb * 0.015;
	base = mix(base, col * 0.15, halo * 0.35 * mask);
	vec3 c = mix(base, lit, line);
	float alpha = max(max(line, floor_a), halo * 0.6 * mask);
	// Zeiger obenauf
	ALBEDO = mix(c, hand.rgb, hand.a);
	ALPHA = clamp(max(alpha, hand.a), 0.0, 1.0);
}
