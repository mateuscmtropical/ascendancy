shader_type spatial;
// Anel de vento que a bola de fogo larga no voo (partícula Wind de fireball.tscn): cada anel nasce em
// volta da bola, de frente para o voo, abre e some enquanto ela segue; em fila parecem o ar rasgado
// em volta dela. Riscos falhados ao longo do anel para não ser um aro liso.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 wind_color : source_color = vec4(1.0, 0.82, 0.6, 1.0);
uniform float brightness = 1.1;
// Espessura do anel (fração do raio) e quantos riscos ele tem.
uniform float ring_width : hint_range(0.02, 0.5) = 0.18;
uniform float streak_count = 9.0;
// Quanto o anel abre do nascimento ao fim da vida.
uniform float start_scale = 0.6;
uniform float end_scale = 1.7;
// Camera distance band in which the rings melt away (gone nearer than x): at the throw the big
// rings spawn around the caster and would cover the follow camera.
uniform vec2 near_fade = vec2(7.0, 14.0);

varying float life;
varying float seed;

void vertex() {
	life = INSTANCE_CUSTOM.y;
	seed = float(INSTANCE_ID) * 1.618;
	VERTEX *= mix(start_scale, end_scale, sqrt(life));
}

float ring_band(float radius) {
	float inner = smoothstep(1.0 - ring_width * 2.0, 1.0 - ring_width, radius);
	float outer = 1.0 - smoothstep(1.0 - ring_width * 0.4, 1.0, radius);

	return inner * outer;
}

float broken_streaks(float angle) {
	float wave = sin(angle * streak_count + seed * 7.0) + 0.5 * sin(angle * streak_count * 2.3 - seed);

	return mix(0.25, 1.0, smoothstep(-0.4, 1.0, wave));
}

void fragment() {
	vec2 centered = UV * 2.0 - 1.0;
	float radius = length(centered);
	float angle = atan(centered.y, centered.x);
	float fade = (1.0 - life) * (1.0 - life);

	ALBEDO = wind_color.rgb * COLOR.rgb * brightness;
	ALPHA = ring_band(radius) * broken_streaks(angle) * fade * COLOR.a
			* smoothstep(near_fade.x, near_fade.y, -VERTEX.z);
}
