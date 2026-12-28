shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// The seal a drawn spirit bow opens in front of the arrow and over the place where its rain falls:
// rings, ticks, runes and a star, drawn with lines of light. More of it with `detail`.

instance uniform vec4 tint : source_color = vec4(1.0, 0.82, 0.38, 1.0);
instance uniform float fade : hint_range(0.0, 1.0) = 1.0;
instance uniform float spin = 1.0;
// 1 to 4: the level of the charge.
instance uniform float detail : hint_range(1.0, 4.0) = 1.0;
uniform float energy = 1.7;
uniform float cover = 0.8;


float line(float away, float width) {
	float soft = fwidth(away) * 1.2 + 0.0015;

	return smoothstep(width + soft, width, abs(away));
}


float star(vec2 point, float points, float reach, float turn) {
	float half_slice = PI / points;
	float angle = atan(point.y, point.x) + turn;
	float light = 0.0;

	for (int side = 0; side < 2; side++) {
		float folded = mod(angle + float(side) * half_slice, half_slice * 2.0) - half_slice;

		light = max(light, line(cos(folded) * length(point) - reach * 0.5, 0.006)
				* step(length(point), reach));
	}

	return light;
}


void fragment() {
	vec2 point = (UV - 0.5) * 2.0;
	float away = length(point);
	float turn = TIME * spin;
	float angle = atan(point.y, point.x);
	float light = line(away - 0.94, 0.012) + line(away - 0.80, 0.006) * 0.8;
	float slot = fract((angle + turn) * 24.0 / TAU);
	float cell = floor((angle + turn) * 24.0 / TAU);
	float rune = fract(sin(cell * 91.7) * 437.5);

	light += step(0.84, away) * step(away, 0.90) * step(0.3, slot) * step(slot, 0.35 + rune * 0.4)
			* step(0.25, fract(rune * 7.0 + away * 22.0));
	light += line(away - 0.42, 0.005) * step(1.5, detail);
	light += star(point, 3.0, 0.80, -turn * 0.7) * step(1.5, detail);
	light += star(point, 4.0, 0.42, turn * 1.4) * step(2.5, detail);
	light += line(away - 0.62, 0.02) * step(0.5, fract((angle - turn * 1.6) * 9.0 / TAU)) * step(3.5, detail);

	float glow = pow(clamp(1.0 - abs(away - 0.86) * 5.0, 0.0, 1.0), 2.0) * 0.22
			+ pow(max(1.0 - away, 0.0), 2.0) * 0.16;

	light = clamp(light, 0.0, 1.0) * smoothstep(1.0, 0.985, away);

	float whole = clamp(light + glow * smoothstep(1.0, 0.9, away), 0.0, 1.0) * fade;

	ALBEDO = mix(pow(tint.rgb, vec3(2.0)), vec3(1.0), light * 0.45) * energy * whole;
	ALPHA = whole * cover;
}
