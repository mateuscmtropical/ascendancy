shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Uma algema de luz em volta das canelas (ArcaneSnare): uma linha fina no meio da faixa, com dois
// riscos brancos correndo nela e a cauda atrás de cada um. A malha é o lado de um CylinderMesh: a
// metade de cima da textura.

uniform vec3 tint : source_color = vec3(0.32, 0.6, 1.0);
uniform float energy : hint_range(0.0, 8.0) = 2.6;
// Voltas por segundo dos riscos, no sentido de quem gira a faixa.
uniform float runs = 1.3;

instance uniform float shown : hint_range(0.0, 1.0) = 1.0;


void fragment() {
	float off = abs(UV.y * 2.0 - 0.5) * 2.0;
	float glow = pow(smoothstep(1.0, 0.0, off), 2.2);
	float line = smoothstep(0.2, 0.0, off);
	float run = pow(fract(UV.x * 2.0 - TIME * runs), 5.0);
	float light = glow * (0.16 + run * 0.9) + line * (0.45 + run * 2.2);

	ALBEDO = mix(tint, vec3(1.0), line * (0.25 + 0.75 * run)) * light * energy * shown;
}
