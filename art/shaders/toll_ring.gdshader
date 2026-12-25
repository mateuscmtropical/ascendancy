shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// O som de uma badalada correndo pelo chão (TollRing): um véu fino de luz, mais forte no pé, que se
// desfaz para cima. Não é onda que fere (essa é a WaveRing, opaca).

uniform vec3 color : source_color = vec3(0.75, 0.85, 0.7);
instance uniform float fade : hint_range(0.0, 1.0) = 1.0;

varying float high;

void vertex() {
	high = VERTEX.y + 0.5;
}

void fragment() {
	float shiver = 0.75 + 0.25 * sin(UV.x * 210.0 + TIME * 23.0) * sin(UV.x * 57.0 - TIME * 7.0);

	ALBEDO = color * shiver;
	ALPHA = pow(1.0 - clamp(high, 0.0, 1.0), 2.4) * 0.34 * fade;
}
