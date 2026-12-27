shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

instance uniform float age = 0.0;
instance uniform float power_scale = 1.0;
instance uniform bool gathering = false;
instance uniform vec3 trail = vec3(0.0);
varying float brightness;
varying flat float kind;

void vertex() {
	vec4 seed = INSTANCE_CUSTOM;
	float angle = seed.x * TAU;
	float t = clamp(age / (0.45 + seed.y * 0.81), 0.0, 1.0);
	float radius = power_scale * (0.54 + seed.z * 1.27);
	vec3 axis = vec3(cos(angle), seed.w * 2.0 - 0.65, sin(angle));
	vec3 point;
	float size = 0.053 + seed.y * 0.128;
	float stretch = 1.0;
	kind = seed.z;
	if (gathering) {
		t = fract(age * (0.84 + seed.y) + seed.w);
		float theta = angle + t * 2.6;
		axis = vec3(cos(theta), sin(theta), cos(angle * 7.0));
		point = axis * radius * (1.0 - t*t) + trail * (1.0 - t);
		if (seed.z > 0.66) {
			vec2 orbit = vec2(cos(theta), sin(theta));
			point = mat3(INV_VIEW_MATRIX) * vec3(orbit * (0.48 + 0.05*sin(angle*9.0)), 0.12*sin(3.0*theta)) * power_scale;
			axis = mat3(INV_VIEW_MATRIX) * vec3(-orbit.y, orbit.x, 0.0);
		}
		brightness = sin(t * PI) * (1.0 + t);
		stretch += t * 1.6;
	} else {
		float travel = 1.0 - pow(1.0 - t, 4.0);
		point = axis * radius * travel;
		point.y -= 1.55*t*t;
		if (seed.x < 0.34) {
			point = trail * seed.w + point * 0.32;
			point.y += t * 1.15;
		}
		brightness = (1.0-t) * (1.2 + 0.6*sin(age*37.0+angle));
		stretch += 5.0 * (1.0-travel);
	}
	if (INSTANCE_ID == 0) {
		point = vec3(0.0);
		size = power_scale * (gathering ? 1.04 : 2.45);
		brightness = gathering ? 0.78 + 0.21*sin(age*26.0) : 1.26*exp(-age*11.0);
		stretch = 1.0;
		kind = -1.0;
	}
	vec2 dir = normalize((VIEW_MATRIX * vec4(axis,0.0)).xy + vec2(0.0001));
	vec2 local = dir * VERTEX.x * stretch + vec2(-dir.y,dir.x) * VERTEX.y;
	VERTEX = point + mat3(INV_VIEW_MATRIX) * vec3(local * size, 0.0);
}

void fragment() {
	vec2 p = abs(2.0*UV - 1.0);
	float r = length(p);
	float hot = exp(-r*r*24.0);
	if (kind > 0.7) {
		hot = 1.0-smoothstep(0.32,0.48,p.x + 1.6*p.y);
	}
	vec3 halo = vec3(0.001,0.105,1.3) * pow(max(0.0,1.0-r), 2.0);
	ALBEDO = halo + vec3(0.08,1.28,3.1) * hot;
	ALPHA = brightness;
}
