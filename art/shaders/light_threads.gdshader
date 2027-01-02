shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// O corpo do herói desfeito em fios de luz (LightThreads): cada pedaço dele é puxado para um lugar,
// o que está mais perto primeiro, e os fios se enrolam no caminho. Do contrário, é como ele se refaz.

uniform vec3 gold : source_color = vec3(1.0, 0.5, 0.12);
uniform vec3 white : source_color = vec3(1.0, 0.93, 0.76);
uniform float energy = 0.62;
// Quantas voltas (rad) um fio dá e quanto ele se afasta do caminho reto (m).
uniform float wind = 5.5;
uniform float wide = 0.34;
// 0 = o corpo inteiro; 1 = nada dele ficou.
instance uniform float age : hint_range(0.0, 1.0) = 1.0;
// Para onde vão os fios, no mundo.
instance uniform vec3 way = vec3(0.0);

varying float drawn;


float grain(vec2 at) {
	vec2 cell = floor(at);
	vec2 part = smoothstep(0.0, 1.0, fract(at));
	vec4 corners = fract(sin(vec4(
		dot(cell, vec2(127.1, 311.7)),
		dot(cell + vec2(1.0, 0.0), vec2(127.1, 311.7)),
		dot(cell + vec2(0.0, 1.0), vec2(127.1, 311.7)),
		dot(cell + vec2(1.0), vec2(127.1, 311.7))
	)) * 43758.5453);

	return mix(mix(corners.x, corners.y, part.x), mix(corners.z, corners.w, part.x), part.y);
}


void vertex() {
	vec3 place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 toward = way - place;
	float far = max(length(toward), 0.001);
	vec3 along = toward / far;
	vec3 aside = normalize(cross(along, vec3(0.03, 1.0, 0.05)));
	vec3 above = cross(aside, along);
	float own = grain(vec2(place.y * 10.0, (place.x + place.z) * 9.0));
	float near = 1.0 - smoothstep(0.0, 2.2, abs(far - distance(way, MODEL_MATRIX[3].xyz)));
	float part = clamp(age * 2.1 - own * 0.75 - near * 0.35, 0.0, 1.0);
	float turn = own * TAU + part * wind;

	drawn = part * part * (3.0 - 2.0 * part);
	place += toward * drawn;
	place += (aside * cos(turn) + above * sin(turn)) * sin(drawn * PI) * wide;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(place, 1.0)).xyz;
}


void fragment() {
	float rim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 1.5);

	ALBEDO = mix(gold, white, clamp(0.12 + rim * 0.7, 0.0, 1.0)) * energy * (0.3 + rim) * (1.0 - 0.45 * drawn);
}
