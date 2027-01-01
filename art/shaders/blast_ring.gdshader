shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// Anel deitado que abre com a explosão: frente fina e nítida com rastro esgarçado para dentro.
// Serve à onda de choque rente ao chão (clara, estreita) e ao anel de condensação no ar (branco,
// largo, roído por ruído). A escala do nó dá o alcance; fade apaga.

uniform sampler2D noise_texture : repeat_enable, filter_linear_mipmap;
uniform vec3 ring_color : source_color = vec3(1.0, 0.9, 0.75);
uniform float energy = 2.0;
// Largura da frente e comprimento do rastro, em frações do raio.
uniform float front_width : hint_range(0.005, 0.5) = 0.04;
uniform float trail_length : hint_range(0.0, 1.0) = 0.35;
uniform float trail_strength : hint_range(0.0, 1.0) = 0.3;
// Quanto o ruído rói o anel (0 = liso).
uniform float raggedness : hint_range(0.0, 1.0) = 0.3;
uniform float depth_fade_distance = 3.0;
// Fades the ring when it is seen edge-on (0 = off), so a low camera sees no hard line on the horizon.
uniform float edge_on_fade : hint_range(0.0, 1.0) = 0.0;
// Metros da câmera a partir dos quais o anel aparece inteiro (0 = não apaga perto): o anel aberto
// numa parede fica em pé e, crescendo, passa pela câmera; sem isto tapava a tela de branco.
uniform float near_fade_distance = 0.0;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;

instance uniform float fade = 0.0;


void fragment() {
	vec2 point = (UV - 0.5) * 2.0;
	float radius = length(point);
	float angle = atan(point.y, point.x);
	float grain = texture(noise_texture, vec2(angle * 1.3, radius * 2.0 - TIME * 0.05)).r;
	float edge = 0.93 - grain * raggedness * 0.12;
	float front = 1.0 - smoothstep(0.0, front_width, abs(radius - edge));
	float trail = smoothstep(edge - trail_length, edge, radius) * step(radius, edge) * trail_strength;
	float scene_depth = texture(depth_texture, SCREEN_UV).r;
	vec4 scene_point = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, scene_depth, 1.0);
	float behind = -scene_point.z / scene_point.w + VERTEX.z;
	float near_fade = near_fade_distance > 0.0
			? smoothstep(near_fade_distance * 0.3, near_fade_distance, -VERTEX.z)
			: 1.0;

	ALBEDO = ring_color * energy;
	ALPHA = clamp(front + trail, 0.0, 1.0)
			* mix(1.0, grain * 1.6, raggedness)
			* fade
			* smoothstep(0.0, depth_fade_distance, behind)
			* near_fade
			* mix(1.0, smoothstep(0.05, 0.35, abs(dot(NORMAL, VIEW))), edge_on_fade);
}
