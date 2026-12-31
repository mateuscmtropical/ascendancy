shader_type spatial;
render_mode cull_disabled;

// Garça em lake_works.py. O corpo acaba a 13,2 cm do eixo.
// Só o pano da asa gira. A ponta atrasa na inversão da batida.
void vertex() {
	float span = max(abs(VERTEX.x) - 0.14, 0.0);
	float phase = TIME * 7.2 - 0.74 * span;
	float pitch = (0.64 * sin(phase) - 0.32) * smoothstep(0.0, 0.15, span);
	float c = cos(pitch);
	float s = sin(pitch);
	float rise = VERTEX.y - 1.14;
	float side = sign(VERTEX.x);
	VERTEX.x += side * ((c - 1.0) * span - s * rise);
	VERTEX.y += s * span + (c - 1.0) * rise;
	NORMAL.xy = vec2(c * NORMAL.x - side * s * NORMAL.y, side * s * NORMAL.x + c * NORMAL.y);
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.9;
}
