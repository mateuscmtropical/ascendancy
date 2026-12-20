shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;
// Raio do temporal (StormBolts): faixas em zigue-zague abertas para a câmera, miolo branco e halo azul.
// NORMAL é a direção da faixa no ponto, UV.x o lado, UV.y de 0 (raiz) a 1 (ponta), UV2.x a largura.

uniform vec3 core_color : source_color = vec3(0.95, 0.97, 1.0);
uniform vec3 halo_color : source_color = vec3(0.42, 0.55, 1.0);
uniform float energy = 5.0;
// O halo é tantas vezes mais largo que o miolo.
uniform float halo = 7.0;
// O raio nunca fica mais fino nem mais grosso que isto, em fração da distância.
uniform float thinnest = 0.0024;
uniform float thickest = 0.0055;
instance uniform float strength = 1.0;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 along = normalize(mat3(MODEL_MATRIX) * NORMAL);
	vec3 toward_camera = CAMERA_POSITION_WORLD - world;
	float away = length(toward_camera);
	float width = clamp(UV2.x * (1.0 - 0.75 * UV.y), away * thinnest, away * thickest);

	world += normalize(cross(along, toward_camera)) * (UV.x - 0.5) * width * halo;
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(toward_camera, 0.0)).xyz);
}

void fragment() {
	// max: com MSAA a UV passa da beirada (dragon_aura.gdshader).
	float center = max(1.0 - abs(UV.x * 2.0 - 1.0), 0.0);
	float core = smoothstep(1.0 - 1.6 / halo, 1.0 - 0.5 / halo, center);
	float glow = pow(center, 3.0) * 0.3;

	ALBEDO = (core_color * core * energy + halo_color * glow * energy * 0.5) * strength;
}
