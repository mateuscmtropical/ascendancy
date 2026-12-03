shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;
// Pedra de granizo quicando no chão (HailFall): cada instância dá um pulo curto num ponto sorteado em
// volta da câmera e, no pulo seguinte, aparece noutro. O chão é o plano medido debaixo da câmera: perto
// dela a ladeira quase não muda.

uniform vec3 box = vec3(22.0, 1.0, 22.0);
uniform vec3 ground_point = vec3(0.0);
uniform vec3 ground_normal = vec3(0.0, 1.0, 0.0);
uniform vec2 hop_height = vec2(0.08, 0.4);
uniform vec2 hop_seconds = vec2(0.28, 0.55);
uniform float stone_size = 0.05;
uniform vec4 stone_color : source_color = vec4(0.94, 0.97, 1.0, 1.0);

varying float shown;

vec4 hash_4d(vec2 seed) {
	vec4 point = fract(vec4(seed.xyxy) * vec4(0.1031, 0.1030, 0.0973, 0.1099));

	point += dot(point, point.wzxy + 33.33);

	return fract((point.xxyz + point.yzzw) * point.zywx);
}

void vertex() {
	float id = float(INSTANCE_ID);
	float pace = mix(hop_seconds.x, hop_seconds.y, fract(id * 0.618));
	float time = TIME / pace + id * 0.37;
	float hop = fract(time);
	vec4 luck = hash_4d(vec2(id, mod(floor(time), 4096.0)));
	vec2 spot = luck.xy * box.xz;
	vec2 offset = mod(spot - CAMERA_POSITION_WORLD.xz, box.xz) - box.xz * 0.5;
	vec2 drift = (hash_4d(luck.zw * 91.0).xy - 0.5) * 0.7 * hop;
	vec3 world = vec3(CAMERA_POSITION_WORLD.x + offset.x + drift.x, 0.0, CAMERA_POSITION_WORLD.z + offset.y + drift.y);
	vec2 from_point = world.xz - ground_point.xz;
	float slope = dot(from_point, ground_normal.xz) / max(ground_normal.y, 0.3);

	world.y = ground_point.y - slope + stone_size * 0.5;
	world.y += mix(hop_height.x, hop_height.y, luck.z * luck.z) * 4.0 * hop * (1.0 - hop);
	shown = 1.0 - smoothstep(0.75, 1.0, hop);
	shown *= 1.0 - smoothstep(0.36, 0.5, max(abs(offset.x) / box.x, abs(offset.y) / box.z));
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz + vec3(VERTEX.xy * stone_size * (0.6 + 0.8 * luck.w), 0.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float from_center = length(UV - 0.5) * 2.0;
	float shade = 0.72 + 0.28 * smoothstep(0.9, 0.1, length(UV - vec2(0.4, 0.35)) * 2.0);

	ALBEDO = stone_color.rgb * shade;
	ALPHA = stone_color.a * (1.0 - smoothstep(0.8, 1.0, from_center)) * shown;
}
