// A luz das copas, uma conta só para as de perto (foliage_canopy) e as placas de longe (tree_impostor),
// para a árvore não mudar de cor ao virar placa. Duas faixas de borda macia, como desenho: o lado do
// sol amarelo-claro, a dobra na cor da folha e a sombra verde-azulada, nunca preta.

uniform vec3 warm_sun_tint = vec3(1.22, 1.12, 0.8);
uniform vec3 backlight_tint = vec3(1.32, 1.38, 0.56);
uniform vec3 leaf_shade_tint = vec3(0.3, 0.8, 0.95);
// Luz do sol devolvida pelo ar para dentro da sombra da copa (só o sol, não os postes).
uniform float leaf_shade_fill : hint_range(0.0, 1.0) = 0.2;
// Quanto a luz é cortada em faixas (0 corrida, 1 desenho).
uniform float leaf_banding : hint_range(0.0, 1.0) = 0.55;
// O motor já multiplica a luz pela cor da folha. Isto a multiplica outra vez: 1 afunda o verde, 0 deixa
// a copa clara e leve.
uniform float leaf_depth : hint_range(0.0, 1.0) = 0.7;
const float LEAF_LEVEL = 0.62;


// from_sun: 1 no sol, 0 numa lâmpada. O piso da sombra é só do sol: numa lâmpada ATTENUATION (reach) é
// também o alcance, e com piso a que está longe demais acende a copa em quadrados de 32 pontos.
// Devolve quanto somar a DIFFUSE_LIGHT.
vec3 leaf_light(
	vec3 leaf, vec3 normal, vec3 toward_light, vec3 view, vec3 light, float reach, float translucency, float from_sun
) {
	float facing = dot(normal, toward_light);
	float wrap = clamp((facing + 0.36) / 1.36, 0.0, 1.0);
	float soft = wrap * wrap * (3.0 - 2.0 * wrap);
	float banded = 0.52 * smoothstep(0.16, 0.34, soft) + 0.48 * smoothstep(0.56, 0.78, soft);
	float lit = mix(soft, banded, leaf_banding) * mix(0.2 * from_sun, 1.0, reach);
	float back_sun = pow(clamp(dot(view, -toward_light), 0.0, 1.0), 2.0);
	float edge = pow(max(1.0 - abs(dot(normal, view)), 0.0), 1.7);
	float through = back_sun * (0.35 + 0.65 * edge) + edge * clamp(facing * 0.5 + 0.5, 0.0, 1.0) * 0.4;
	vec3 body = mix(vec3(LEAF_LEVEL), leaf, leaf_depth);
	vec3 direct = body * mix(vec3(1.0), warm_sun_tint, lit) * lit * 1.12;
	// Com o sol baixo e laranja o ar já não devolve azul: sem isto a copa ficava verde-neon na tarde.
	float airy = smoothstep(0.22, 0.5, light.b / max(light.r, 0.001));
	vec3 shade = leaf_shade_tint * leaf_shade_fill * airy * from_sun * (1.0 - lit);
	vec3 translucent = body * backlight_tint * through * mix(0.35 * from_sun, 1.0, reach) * translucency;

	return (direct + shade + translucent) * light / PI;
}
