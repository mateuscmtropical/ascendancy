// What a held blow of Eclipse opens in who takes it (BlackWound): a hole burnt right through him where the thrust
// went in, or a cut that parts him along the plane of the blade. Whoever draws a body includes this: at the end
// of vertex() it says where it is (wound_place) and moves by wound_part(); in fragment() what is open is thrown away
// (wound_away) and wound_edge() says how the edge burns.
// 0: whole. 1: a hole. 2: a cut.
uniform int wound_kind = 0;
// Where it is in the world, and the way of the hole or the normal of the cut.
uniform vec3 wound_spot = vec3(0.0);
uniform vec3 wound_way = vec3(0.0, 1.0, 0.0);
// The radius of the hole or half the width of the cut, and how far a cut goes from the spot (m).
uniform float wound_open = 0.0;
uniform float wound_reach = 100.0;
// Where the side of the normal has gone (m).
uniform vec3 wound_shift = vec3(0.0);
// 0 to 1: how much the edge still burns.
uniform float wound_heat = 0.0;

varying vec3 wound_place;


float wound_grain(vec3 at) {
	return sin(at.x * 31.0 + at.z * 23.0 + sin(at.y * 17.0) * 1.7) * 0.5
		+ sin(at.y * 47.0 + at.x * 19.0 + at.z * 29.0) * 0.3
		+ sin(at.z * 83.0 - at.y * 61.0 + at.x * 71.0) * 0.2;
}


// How far from the edge that place is (m): below 0 it is open.
float wound_away(vec3 at) {
	vec3 from = at - wound_spot;
	float along = dot(from, wound_way);
	float grain = wound_grain(at);

	if (wound_kind == 1) {
		return length(from - wound_way * along) - wound_open + grain * min(wound_open * 0.2, 0.09);
	}

	float ends = 1.0 - smoothstep(0.55, 1.0, length(from - wound_way * along) / wound_reach);

	return abs(along) - wound_open * ends * (1.0 + grain * 0.3) + 0.03 * (1.0 - ends);
}


// The vertex moved with its side of the cut. The place it had is what the cut is measured in.
vec3 wound_part(vec3 vertex, mat4 model, vec3 place) {
	if (wound_kind != 2) {
		return vertex;
	}

	float side = smoothstep(-0.02, 0.02, dot(place - wound_spot, wound_way));

	return vertex + inverse(mat3(model)) * (wound_shift * side);
}


// x: how much is left of his own colour there. y: how bright the edge is. is_sheet: that skin is drawn on both sides,
// so its back may be the back of a cape and not his inside: it is black only round the wound.
vec2 wound_edge(vec3 at, bool is_front, bool is_sheet, float time) {
	if (wound_kind == 0) {
		return vec2(1.0, 0.0);
	}

	float away = wound_away(at);
	float grain = wound_grain(at * 1.7);
	float scale = wound_kind == 1 ? clamp(wound_open * 2.2, 0.6, 2.4) : 1.0;
	float beat = 0.75 + 0.25 * sin(time * 17.0 + grain * 9.0);

	if (!is_front) {
		// Inside he is black, and what burns in him is seen only near the edge.
		return vec2(is_sheet ? smoothstep(0.35, 0.85, away) : 0.0, smoothstep(0.03 * scale, 0.0, away) * 0.2 * wound_heat * beat);
	}

	float char_line = smoothstep(0.02 * scale, 0.11 * scale, away + grain * 0.03 * scale);
	// The white line of the edge, and the cracks that run out of it into the burnt skin.
	float line = smoothstep(0.012 * scale, 0.0, away);
	float cracks = smoothstep(0.05, 0.0, abs(grain)) * smoothstep(0.12 * scale, 0.02, away) * 0.14;

	return vec2(mix(1.0, char_line, clamp(wound_heat * 1.6, 0.0, 1.0)), (line + cracks) * wound_heat * beat);
}
