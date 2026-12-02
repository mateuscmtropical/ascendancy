shader_type canvas_item;
render_mode unshaded, blend_add;
// A ponta do risco do corte (CleaveDrawing): estrela de quatro raios com miolo branco, girando
// devagar.

uniform vec3 glow_color : source_color = vec3(0.6, 0.85, 1.0);

float ray(vec2 point) {
	return clamp(0.012 / (abs(point.y) + 0.012) * (1.0 - abs(point.x)), 0.0, 1.0);
}

void fragment() {
	vec2 point = UV * 2.0 - 1.0;
	float turn = TIME * 0.7;
	vec2 turned = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * point;
	vec2 diagonal = vec2(turned.x + turned.y, turned.x - turned.y) * 0.9;
	float radius = length(point);
	float fade = 1.0 - smoothstep(0.55, 1.0, radius);
	float star = ray(turned) + ray(turned.yx) + 0.35 * (ray(diagonal) + ray(diagonal.yx));
	float core = exp(-radius * 14.0);
	float pulse = 0.85 + 0.15 * sin(TIME * 31.0);
	vec3 glow = glow_color * (star + exp(-radius * 5.0) * 0.5) + vec3(core * 1.6);

	COLOR = vec4(glow * fade * pulse, 1.0);
}
