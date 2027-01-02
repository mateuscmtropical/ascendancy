shader_type spatial;
render_mode blend_mix, unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

// O vão da porta de luz da masmorra (KeepPortal): uma lente fina em pé. Dentro dela o redemoinho tem
// fundura: cada camada fica um passo mais longe e corre no seu ritmo, e a paralaxe as separa quando
// se anda em volta. No fundo, a claridade de fora.

uniform sampler2D noise_texture : repeat_enable, filter_linear_mipmap;
uniform vec3 deep : source_color = vec3(0.01, 0.03, 0.1);
uniform vec3 body : source_color = vec3(0.02, 0.24, 0.58);
uniform vec3 bright : source_color = vec3(0.5, 0.88, 1.0);
uniform vec3 edge : source_color = vec3(1.0, 0.66, 0.24);
uniform float energy = 1.35;
// Metros entre uma camada e a seguinte.
uniform float layer_step = 0.42;
uniform float spin = 0.11;

// O clarão de quem passa por ela.
instance uniform float flare : hint_range(0.0, 1.0) = 0.0;

const int LAYERS = 5;

varying vec3 spot;
varying vec3 look;


void vertex() {
	vec3 wide = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	mat3 turn = mat3(MODEL_MATRIX[0].xyz / wide.x, MODEL_MATRIX[1].xyz / wide.y, MODEL_MATRIX[2].xyz / wide.z);
	vec3 place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;

	spot = VERTEX;
	// Do olho para cá, em metros, nos eixos da porta; os lados já em partes do vão.
	look = transpose(turn) * (place - CAMERA_POSITION_WORLD);
	look.xy /= wide.xy;
}


// O redemoinho a away do meio: braços que enrolam para dentro. O ângulo entra em voltas inteiras,
// para não haver emenda.
float swirl(vec2 at, float layer) {
	float away = length(at);
	float turned = atan(at.y, at.x) / TAU + (1.0 - away) * 0.55 - TIME * spin * (1.0 + layer * 0.22);
	vec2 run = vec2(turned * 2.0, away * 0.55 + TIME * 0.09 + layer * 0.31);

	return texture(noise_texture, run).r * 0.65
			+ texture(noise_texture, vec2(turned * 5.0, away * 1.3 + TIME * 0.17 - layer * 0.17)).r * 0.35;
}


void fragment() {
	vec2 slope = look.xy / max(abs(look.z), length(look) * 0.35);
	float away = length(spot.xy);
	vec3 color = deep;

	for (int index = LAYERS - 1; index >= 0; index--) {
		float layer = float(index);
		vec2 at = spot.xy + slope * layer * layer_step;
		float far = length(at);
		float arms = smoothstep(0.5, 0.72, swirl(at, layer)) * smoothstep(1.35, 0.5, far);
		vec3 tint = mix(bright, body, clamp(layer * 0.3 + far * 0.55, 0.0, 1.0));

		color = mix(color, tint, arms * (0.85 - layer * 0.1));
		// A claridade de fora, no fundo.
		color += bright * exp(-far * far * 7.0) * step(3.5, layer) * (0.75 + 0.1 * sin(TIME * 2.3));
	}

	color += edge * pow(smoothstep(0.62, 1.0, away), 2.0) * 1.3;
	color = mix(color, vec3(1.0, 0.95, 0.86) * 1.6, flare);
	ALBEDO = color * energy;
	ALPHA = 1.0;
}
