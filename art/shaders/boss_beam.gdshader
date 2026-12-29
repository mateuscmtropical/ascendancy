shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// O facho que sobe do chefe vencido até o céu (BossTriumph): uma folha em pé virada para a câmera.
// Um miolo quase branco, a bainha dourada em volta com fios que sobem depressa, e o clarão que se
// apaga para os lados. Sai do chão de uma vez (rise), e no fim afina até sumir (thin). De longe
// engrossa, para se ver do outro lado do vale, por cima do morro.

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 tint : source_color = vec3(1.0, 0.7, 0.28);
uniform float strength : hint_range(0.0, 2.0) = 0.0;
uniform float rise : hint_range(0.0, 1.0) = 0.0;
uniform float thin : hint_range(0.0, 1.0) = 0.0;
uniform float height = 220.0;
uniform float half_width = 4.0;

varying float how_far;


void vertex() {
	vec3 foot = MODEL_MATRIX[3].xyz;
	vec2 toward = CAMERA_POSITION_WORLD.xz - foot.xz;
	float reach = max(length(toward), 0.001);
	vec2 aside = vec2(toward.y, -toward.x) / reach;

	how_far = reach;
	VERTEX.xz = aside * VERTEX.x * (1.0 + smoothstep(70.0, 420.0, reach) * 3.0);
}


void fragment() {
	float up = clamp(1.0 - UV.y, 0.0, 1.0) * height;
	float side = (UV.x * 2.0 - 1.0) * half_width;
	// Os fios sobem torcendo: a mesma textura em dois passos, esticada de comprido.
	float slow = texture(noise, vec2(side * 0.16 + TIME * 0.05, up * 0.018 - TIME * 0.55)).r;
	float fast = texture(noise, vec2(side * 0.42 - TIME * 0.09, up * 0.03 - TIME * 1.25)).r;
	float threads = smoothstep(0.42, 0.8, slow * 0.55 + fast * 0.6);
	float body = mix(1.0, 0.16, thin);
	float sway = (slow - 0.5) * 0.28;
	float core = exp(-pow(abs(side + sway) / (0.3 * body), 2.0));
	float sheath = exp(-pow(abs(side + sway * 0.6) / (0.95 * body), 2.0));
	float halo = exp(-abs(side) / (1.15 * body)) * smoothstep(1.0, 0.7, abs(side) / half_width);
	float front = rise * height;
	float head = smoothstep(front + 0.5, front - 5.0, up);
	float tip = exp(-abs(up - front + 3.0) * 0.35) * (1.0 - step(0.999, rise));
	float sky = 1.0 - smoothstep(0.45, 1.0, up / height);
	float depth = texture(depth_texture, SCREEN_UV).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float touch = smoothstep(0.0, 0.8, VERTEX.z - behind.z / behind.w);
	// Dentro dele a tela não vira branco.
	float close = smoothstep(0.6, 3.2, how_far);
	vec3 light = vec3(1.0, 0.95, 0.84) * core * 1.5;

	light += mix(tint, vec3(1.0, 0.9, 0.68), threads * 0.6) * sheath * (0.32 + threads * 1.1);
	light += tint * halo * (0.17 + threads * 0.13);
	light *= 1.0 + tip * 1.6;
	ALBEDO = light * head * sky * touch * close * strength;
}
