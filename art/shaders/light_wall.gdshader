shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Parede de luz na borda de um círculo mágico (cilindro aberto de altura 1 no espaço do nó): acesa
// rente ao círculo e sumindo para cima, cortada em fios verticais que sobem devagar, como o calor
// subindo da borda. charge aviva; fade apaga.

// Quanto a base puxa para o branco.
uniform float base_whiten : hint_range(0.0, 1.0) = 0.2;
uniform float energy = 1.6;
uniform float strands = 70.0;
// A cor do círculo (MagicCircles.COLORS).
instance uniform vec3 wall_color : source_color = vec3(1.0, 0.02, 0.1);
instance uniform float charge = 1.0;
instance uniform float fade = 1.0;

varying float height;

float hash(float value) {
	return fract(sin(value * 78.233) * 43758.5453);
}

// Ruído liso em volta da borda: fios macios, sem degrau entre um e outro.
float strand_noise(float around) {
	float cell = floor(around);
	float blend = smoothstep(0.0, 1.0, fract(around));
	return mix(hash(mod(cell, strands)), hash(mod(cell + 1.0, strands)), blend);
}

void vertex() {
	height = VERTEX.y + 0.5;
}

void fragment() {
	float around = UV.x * strands;
	float column = strand_noise(around);
	float fine = strand_noise(around * 2.7 + 11.0);
	float flow = sin((height * 2.5 - TIME * 0.5 + column * 4.0) * TAU) * 0.5 + 0.5;
	float rise = pow(1.0 - clamp(height, 0.0, 1.0), 2.4);
	float base = exp(-height * 16.0);
	float strength = rise * (0.3 + 0.7 * column * mix(0.5, 1.0, fine) * flow) + base * 0.6;

	ALBEDO = mix(wall_color, vec3(1.0), base * base_whiten) * strength * energy * charge * fade;
}
