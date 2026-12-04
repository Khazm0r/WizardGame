shader_type canvas_item;
// Lichtstreifen, der einmal schräg über die Karte wandert.

uniform float progress = -0.5;
uniform float strength = 1.0;

void fragment() {
	float d = UV.x * 0.6 + UV.y * 0.4;
	float band = exp(-pow((d - progress) * 7.0, 2.0));
	COLOR = vec4(1.0, 0.96, 0.82, band * strength * 0.6);
}
