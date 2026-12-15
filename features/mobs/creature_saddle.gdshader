shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;

// Second pass over a creature's own material (CreatureCoat): darkens the back and leaves the belly,
// legs and chest in the light coat, the two tones of the Elden Ring and Witcher 3 wolves. The lit
// colour drawn by the first pass is multiplied by `saddle` above `dark_from` (model space height,
// metres of the mesh) and by white below `light_below`, blending in between.

uniform vec3 saddle : source_color = vec3(0.4, 0.37, 0.34);
uniform float light_below = 0.3;
uniform float dark_from = 0.55;

varying float height;


void vertex() {
	height = VERTEX.y;
}


void fragment() {
	ALBEDO = mix(vec3(1.0), saddle, smoothstep(light_below, dark_from, height));
}
