shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;
// Risco de chuva (RainFall): cada instância guarda um ponto da caixa; aqui ele desce com o tempo, fica
// preso ao mundo (não anda com a câmera) e dá a volta na caixa em volta dela. O centro é a câmera, não
// NODE_POSITION_WORLD: no MultiMesh essa é a posição de cada risco. O risco é uma faixa fina
// na direção da queda, virada para a câmera, que some rente à lente e na beira da caixa.

uniform vec3 box = vec3(44.0, 24.0, 44.0);
// Velocidade da água (m/s): o vento do temporal a inclina.
uniform vec3 velocity = vec3(10.5, -26.0, 5.0);
uniform vec2 streak_size = vec2(0.009, 1.15);
// Largura menor na tela, por metro de distância: abaixo de um ponto o risco pisca.
uniform float least_width : hint_range(0.0, 0.004) = 0.0013;
uniform vec4 rain_color : source_color = vec4(0.8, 0.87, 0.97, 0.3);
uniform vec2 near_fade = vec2(0.8, 3.0);

varying float shown;

void vertex() {
	vec3 center = CAMERA_POSITION_WORLD;
	float pace = 0.85 + 0.3 * fract(float(INSTANCE_ID) * 0.618);
	vec3 drifted = MODEL_MATRIX[3].xyz + velocity * pace * TIME;
	vec3 offset = mod(drifted - center, box) - box * 0.5;
	vec3 world = center + offset;
	vec3 along = normalize(velocity);
	vec3 toward_camera = CAMERA_POSITION_WORLD - world;
	float from_camera = length(toward_camera);
	vec3 side = normalize(cross(along, toward_camera));
	float width = max(streak_size.x, from_camera * least_width);

	shown = smoothstep(near_fade.x, near_fade.y, from_camera);
	shown *= 1.0 - smoothstep(0.38, 0.5, max(abs(offset.x) / box.x, abs(offset.z) / box.z));
	shown *= streak_size.x / width * 0.6 + 0.4;
	world += side * VERTEX.x * width + along * VERTEX.y * streak_size.y * pace;
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(toward_camera, 0.0)).xyz);
}

void fragment() {
	float across = max(1.0 - abs(UV.x * 2.0 - 1.0), 0.0);
	float ends = smoothstep(0.0, 0.35, UV.y) * smoothstep(1.0, 0.8, UV.y);

	ALBEDO = rain_color.rgb;
	ALPHA = rain_color.a * across * ends * shown;
}
