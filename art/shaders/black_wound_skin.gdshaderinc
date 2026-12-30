// The skin of who was opened (BlackWound), as his own StandardMaterial3D draws it.
#include "res://art/shaders/black_wound.gdshaderinc"

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform vec4 albedo : source_color = vec4(1.0);
uniform bool is_painted = false;
uniform bool is_paint_srgb = false;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float normal_scale = 0.0;
uniform sampler2D roughness_texture : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 roughness_channel = vec4(0.0, 1.0, 0.0, 0.0);
uniform float roughness = 1.0;
uniform sampler2D metallic_texture : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 metallic_channel = vec4(0.0, 0.0, 1.0, 0.0);
uniform float metallic = 0.0;
uniform float specular = 0.5;
uniform sampler2D emission_texture : source_color, filter_linear_mipmap, repeat_enable, hint_default_black;
uniform vec4 emission : source_color = vec4(0.0);
uniform float emission_energy = 0.0;
uniform bool is_emission_product = false;
uniform float cut_out = 0.0;
// It has two sides: drawn on both, or made of two skins back to back.
uniform bool is_sheet = false;
// It shines by itself all over: neither side of it is his dark inside.
uniform bool is_lamp = false;
uniform vec3 uv_scale = vec3(1.0);
uniform vec3 uv_offset = vec3(0.0);
// 0: by its UV. 1: from three sides of the body. 2: from three sides of the world.
uniform int sides = 0;
uniform float side_sharpness = 1.0;

const vec3 WOUND_LIGHT = vec3(0.86, 0.83, 1.0) * 3.6;

varying vec3 side_place;
varying vec3 side_weight;


vec4 painted_albedo(vec2 uv, vec3 place, vec3 weight) {
	if (sides == 0) {
		return texture(albedo_texture, uv);
	}

	return texture(albedo_texture, place.xy) * weight.z + texture(albedo_texture, place.xz) * weight.y
		+ texture(albedo_texture, place.zy * vec2(-1.0, 1.0)) * weight.x;
}


vec4 painted_emission(vec2 uv, vec3 place, vec3 weight) {
	if (sides == 0) {
		return texture(emission_texture, uv);
	}

	return texture(emission_texture, place.xy) * weight.z
		+ texture(emission_texture, place.xz) * weight.y
		+ texture(emission_texture, place.zy * vec2(-1.0, 1.0)) * weight.x;
}


vec4 painted_data(sampler2D sheet, vec2 uv, vec3 place, vec3 weight) {
	if (sides == 0) {
		return texture(sheet, uv);
	}

	return texture(sheet, place.xy) * weight.z + texture(sheet, place.xz) * weight.y
		+ texture(sheet, place.zy * vec2(-1.0, 1.0)) * weight.x;
}


vec4 painted_normal(vec2 uv, vec3 place, vec3 weight) {
	if (sides == 0) {
		return texture(normal_texture, uv);
	}

	return texture(normal_texture, place.xy) * weight.z + texture(normal_texture, place.xz) * weight.y
		+ texture(normal_texture, place.zy * vec2(-1.0, 1.0)) * weight.x;
}


void vertex() {
	if (is_paint_srgb) {
		COLOR.rgb = mix(pow((COLOR.rgb + vec3(0.055)) / 1.055, vec3(2.4)), COLOR.rgb / 12.92, lessThan(COLOR.rgb, vec3(0.04045)));
	}

	UV = UV * uv_scale.xy + uv_offset.xy;

	if (sides > 0) {
		vec3 way = abs(sides == 2 ? normalize(mat3(MODEL_MATRIX) * NORMAL) : NORMAL);
		vec3 at = sides == 2 ? (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz : VERTEX;

		TANGENT = normalize(vec3(way.y + way.z, 0.0, -way.x));
		BINORMAL = normalize(vec3(0.0, way.x + way.z, -way.y));
		side_weight = pow(way, vec3(side_sharpness));
		side_weight /= dot(side_weight, vec3(1.0));
		side_place = (at * uv_scale + uv_offset) * vec3(1.0, -1.0, 1.0);
	}

	wound_place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX = wound_part(VERTEX, MODEL_MATRIX, wound_place);
}


void fragment() {
	vec4 skin = painted_albedo(UV, side_place, side_weight) * albedo;

	if (is_painted) {
		skin *= COLOR;
	}

	if (skin.a < cut_out || (wound_kind != 0 && wound_away(wound_place) < 0.0)) {
		discard;
	}

	bool is_outside = FRONT_FACING;

	// Which side of a skin with two is his inside: the one on the far side of the wound for who looks.
	if (is_sheet) {
		is_outside = dot(normalize(wound_place - wound_spot), mat3(INV_VIEW_MATRIX) * VIEW) > -0.25;
	}

	is_outside = is_outside || is_lamp;

#ifdef WOUND_SEE_THROUGH
	// Jelly and ice: the far side of him is seen through the near one, in his own colour.
	is_outside = true;
#endif

	vec2 edge = wound_edge(wound_place, is_outside, is_sheet, TIME);
	vec3 glow = painted_emission(UV, side_place, side_weight).rgb;

	glow = (is_emission_product ? emission.rgb * glow : emission.rgb + glow) * emission_energy;
	ALBEDO = skin.rgb * edge.x;
	ROUGHNESS = mix(1.0, dot(painted_data(roughness_texture, UV, side_place, side_weight), roughness_channel) * roughness, edge.x);
	METALLIC = dot(painted_data(metallic_texture, UV, side_place, side_weight), metallic_channel) * metallic * edge.x;
	SPECULAR = specular * edge.x;
	EMISSION = glow * edge.x + WOUND_LIGHT * edge.y;

	if (normal_scale > 0.0) {
		NORMAL_MAP = painted_normal(UV, side_place, side_weight).rgb;
		NORMAL_MAP_DEPTH = normal_scale;
	}

#ifdef WOUND_SEE_THROUGH
	ALPHA = skin.a;
#endif
}
