shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;
instance uniform float age;
void fragment(){
	vec2 p = UV*2.0-1.0;
	float a = atan(p.y,p.x);
	float r = length(p);
	float rough = 0.028*sin(13.0*a) + 0.014*sin(37.0*a+12.0*r) + 0.009*cos(69.0*a);
	float wave = abs(r+rough*0.48 - (1.0-exp(-age*6.5)));
	float front = exp(-45.0*wave)*(1.0-smoothstep(0.16,0.55,age));
	float splits = abs(sin(a*7.0 + sin(r*22.0)*0.5 + rough*9.0));
	float crack = min(splits*0.18,abs(r-0.42+rough));
	float ember = exp(-crack*100.0)*(1.0-smoothstep(0.25,0.69+rough,r));
	float fade = 1.0-smoothstep(0.24,1.65,age);
	float heat = ember*fade*(0.78+0.22*cos(age*32.0+a*5.0));
	ALBEDO = vec3(0.002,0.012,0.038) + vec3(0.025,0.65,2.0)*(heat+front)*2.0 + vec3(1.5)*front*front;
	ALPHA = clamp(front*2.0 + fade*(ember+0.64*(1.0-smoothstep(0.24,0.58,r+rough))),0.0,1.0);
}
