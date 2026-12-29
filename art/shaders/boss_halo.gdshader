shader_type spatial;
render_mode unshaded, blend_add, cull_front, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

// A luz do facho no chão (BossTriumph): uma caixa cujo fundo olha o que já foi desenhado e pinta por
// cima, para acompanhar pedra torta e degrau. No meio, o clarão; em volta, raios que giram devagar e
// uma onda que corre para fora quando ele sai.

uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 tint : source_color = vec3(1.0, 0.7, 0.28);
uniform float strength = 0.0;
uniform float radius = 7.0;
// Onde vai a onda, de 0 (no meio) a 1 (na beira).
uniform float wave = 0.0;

const float RAYS = 18.0;


float hash(float value) {
	return fract(sin(value * 127.1) * 43758.5453);
}


void fragment() {
	float depth = texture(depth_texture, SCREEN_UV).r;
	vec4 seen = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	vec3 place = (INV_VIEW_MATRIX * vec4(seen.xyz / seen.w, 1.0)).xyz - NODE_POSITION_WORLD;
	float away = length(place.xz) / radius;
	float slice = (atan(place.z, place.x) / TAU + TIME * 0.018) * RAYS;
	float ray = floor(slice);
	float blade = 1.0 - abs(fract(slice) - 0.5) * 2.0;
	float reach = 0.45 + 0.5 * hash(mod(ray, RAYS)) + 0.08 * sin(TIME * 1.7 + ray * 2.4);
	float rays = pow(clamp(blade, 0.0, 1.0), 2.0) * smoothstep(reach, 0.12, away);
	float heart = exp(-away * away * 26.0);
	float glow = exp(-away * 4.2);
	float ring = exp(-pow((away - wave) * 13.0, 2.0)) * (1.0 - wave) * step(0.001, wave);
	float level = smoothstep(1.1, 0.1, abs(place.y)) * smoothstep(1.0, 0.75, away);

	ALBEDO = (vec3(1.0, 0.92, 0.72) * heart * 0.9 + tint * (glow * 0.5 + rays * 0.42)
		+ mix(tint, vec3(1.0), 0.45) * ring * 2.2) * level * strength;
}
