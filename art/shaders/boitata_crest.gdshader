shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

// Crista de fogo do Boitatá: a malha já tem o recorte das labaredas; aqui ela vira fogo. As pontas chicoteiam de
// lado e deitam para trás com a velocidade, a cor vai do branco-amarelo da raiz ao vermelho da ponta por cima da
// pintura, e um ruído que sobe rói as pontas (recorte duro, sem transparência: entra no passe opaco).
// UV2 = (altura acima das costas 0..1, lugar ao longo do corpo 0..1). Os ossos já moveram o vértice quando ele
// chega aqui, então o lugar no corpo vem de UV2 e o lado da labareda é a normal dela.

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap;
uniform sampler2D noise_texture : repeat_enable, filter_linear_mipmap;
uniform sampler2D heat_ramp : repeat_disable, source_color;
uniform float energy = 2.4;
uniform float paint_share = 0.45;
uniform float scroll_speed = 0.9;
uniform float erosion = 0.75;
uniform float lick_speed = 3.1;
uniform float lick_reach = 0.22;
uniform float body_length = 14.0;
uniform float flame_height = 1.0;
// 1 = fogo normal; sobe no rugido e cai quando ele é atordoado.
instance uniform float burn = 1.0;

varying vec2 flame_place;
varying float tip_share;


float lick_wave(float along, float height) {
	float slow = sin(TIME * lick_speed + along * 2.3 + height * 3.0);
	float fast = sin(TIME * lick_speed * 2.3 + along * 7.1 + height * 8.0);

	return slow + fast * 0.45;
}


void vertex() {
	float height = UV2.x;
	float whip = height * height;

	flame_place = vec2(UV2.y * body_length, height * flame_height);
	tip_share = height;
	VERTEX += NORMAL * lick_wave(flame_place.x, height) * lick_reach * whip;
}


void fragment() {
	vec2 noise_uv = vec2(flame_place.x * 0.33, flame_place.y * 0.42 - TIME * scroll_speed);
	float coarse = texture(noise_texture, noise_uv).r;
	float fine = texture(noise_texture, noise_uv * vec2(2.3, 2.1) + vec2(0.37, -TIME * scroll_speed * 0.6)).r;
	float fuel = clamp(burn, 0.0, 1.6);
	float heat = 1.0 - tip_share * (1.45 - fuel * 0.45) - (coarse * 0.9 + fine * 0.5 - 0.6) * (0.25 + tip_share) * erosion;
	vec3 paint = texture(albedo_texture, UV).rgb;
	vec3 fire = texture(heat_ramp, vec2(clamp(heat, 0.0, 1.0), 0.5)).rgb;

	ALBEDO = mix(fire, paint * 1.6, paint_share * (1.0 - tip_share)) * energy * mix(0.5, 1.0, min(fuel, 1.0));
	ALPHA = step(0.12, heat + (1.0 - tip_share) * 0.6);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
