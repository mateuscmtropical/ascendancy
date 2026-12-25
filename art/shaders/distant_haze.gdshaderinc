// Perspectiva aérea do mundo aberto, uma conta só para o chão e a serra (wilds_ground_color), o capim
// de longe e as árvores de longe (tree_impostor), para nada destacar da encosta. O ar puxa a meia
// distância para um azul fundo e só bem longe clareia até a cor do horizonte, então cada serra atrás
// da outra fica mais clara. Mais espesso nos vales; lilás na hora dourada; quase preto de noite.

global uniform float night_glow;
global uniform float storm_amount;
global uniform vec3 sun_direction;
uniform vec3 haze_day_color : source_color = vec3(0.63, 0.83, 0.98);
uniform vec3 haze_deep_color : source_color = vec3(0.26, 0.5, 0.83);
uniform vec3 haze_golden_color : source_color = vec3(0.86, 0.68, 0.72);
uniform vec3 haze_golden_deep_color : source_color = vec3(0.38, 0.4, 0.68);
// No temporal a serra do fundo não pode ficar mais clara que o teto de nuvem.
uniform vec3 haze_storm_color : source_color = vec3(0.3, 0.35, 0.43);
uniform vec3 haze_night_color : source_color = vec3(0.03, 0.045, 0.09);
uniform float haze_start = 160.0;
uniform float haze_full = 2400.0;
uniform float haze_valley_height = 18.0;
uniform float haze_peak_height = 140.0;
uniform float haze_mist : hint_range(0.0, 1.0) = 0.8;
uniform float haze_strength : hint_range(0.0, 1.0) = 0.66;


// rgb = cor do ar, a = quanto dele fica na frente do ponto.
vec4 distant_haze(vec3 point, float camera_distance) {
	float distance_share = smoothstep(haze_start, haze_full, camera_distance);
	float valley_share = 1.0 - smoothstep(haze_valley_height, haze_peak_height, point.y);
	float amount = clamp(sqrt(distance_share) * mix(0.62, 1.1, valley_share) * haze_strength, 0.0, 0.8);
	// A mesma hora dourada do céu (sky.gdshader, SkyPalette); sun_direction aponta para longe do sol.
	float golden = smoothstep(0.44, 0.16, -sun_direction.y) * smoothstep(-0.14, 0.02, -sun_direction.y);
	// Com o sol baixo o ar é limpo: a mata do vale guarda o verde e só a serra do fundo se perde.
	amount *= mix(1.0, 0.7, golden);

	// Bancos de névoa parados no fundo dos vales, em manchas largas: a serra de trás sai de dentro deles.
	vec2 at = point.xz * 0.0021;
	float bank = 0.5 + 0.5 * sin(at.x * 1.7 + 1.9 * sin(at.y * 1.3)) * cos(at.y * 1.9 + 1.6 * sin(at.x * 0.9));
	float low = 1.0 - smoothstep(haze_valley_height, haze_valley_height + 45.0, point.y);
	float mist = smoothstep(0.45, 0.95, bank) * low * smoothstep(260.0, 900.0, camera_distance) * haze_mist;

	vec3 deep = mix(haze_deep_color, haze_golden_deep_color, golden);
	vec3 far = mix(haze_day_color, haze_golden_color, golden);
	vec3 day = mix(deep, far, distance_share * distance_share);

	day = mix(day, haze_storm_color, storm_amount * 0.85);

	day = mix(day, far, mist);
	amount = min(amount + mist * 0.45 * (1.0 - amount), 0.85);

	return vec4(mix(day, haze_night_color, night_glow), amount);
}


vec3 apply_distant_haze(vec3 base_color, vec3 point, float camera_distance) {
	vec4 haze = distant_haze(point, camera_distance);

	return mix(base_color, haze.rgb, haze.a);
}
