class_name MotionBlur
extends CompositorEffect
## Rastro de movimento na imagem 3D (P63): cada ponto é a média do caminho que fez no quadro,
## lido do vetor de movimento que o motor grava. Desligado não custa nada: o motor só grava os
## vetores com o efeito ligado. Roda antes do tom e do brilho, na luz de verdade.
## O herói, parado no meio da tela, fica nítido, e o fundo não puxa a cor dele.

## Parte do quadro com o obturador aberto (cinema é 0,5) e o rastro mais comprido, em parte da
## altura da tela: curto, para nunca esconder o aviso de um golpe. Números do Claude.
const SHUTTER: float = 0.4
const LONGEST: float = 0.025
const FRAME_SECONDS: float = 1.0 / 60.0
const GROUP: int = 8
const CONTEXT: StringName = &"motion_blur"
const COPY: StringName = &"copy"
## pass 0: faz o rastro na cópia; pass 1: devolve a cópia à imagem.
const SHADER: String = """#version 450
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D source;
layout(set = 0, binding = 1) uniform sampler2D velocity;
layout(rgba16f, set = 0, binding = 2) uniform restrict writeonly image2D target;
layout(push_constant, std430) uniform Params {
	vec2 size;
	float strength;
	float longest;
	int is_copy;
	int pad_a;
	int pad_b;
	int pad_c;
} params;

const int SAMPLES = 9;

// Onde nada se desenhou (céu), o motor deixa -1.
vec2 way_at(vec2 uv) {
	vec2 way = textureLod(velocity, uv, 0.0).xy;

	return any(lessThanEqual(way, vec2(-0.99))) ? vec2(0.0) : way * params.strength;
}

void main() {
	ivec2 spot = ivec2(gl_GlobalInvocationID.xy);

	if (any(greaterThanEqual(spot, ivec2(params.size)))) {
		return;
	}

	vec2 uv = (vec2(spot) + 0.5) / params.size;
	vec4 color = textureLod(source, uv, 0.0);

	if (params.is_copy == 1) {
		imageStore(target, spot, color);
		return;
	}

	vec2 way = way_at(uv);
	vec2 pixels = way * params.size;
	float reach = length(pixels);

	if (reach < 0.75) {
		imageStore(target, spot, color);
		return;
	}

	way *= min(1.0, params.longest * params.size.y / reach);
	reach = min(reach, params.longest * params.size.y);

	// Um grão por ponto desfaz os degraus entre as amostras.
	float grain = fract(52.9829189 * fract(dot(vec2(spot), vec2(0.06711056, 0.00583715)))) - 0.5;
	vec3 sum = color.rgb;
	float weight = 1.0;

	for (int i = 0; i < SAMPLES; i++) {
		vec2 at = uv + way * ((float(i) + 0.5 + grain) / float(SAMPLES) - 0.5);

		if (any(lessThan(at, vec2(0.0))) || any(greaterThan(at, vec2(1.0)))) {
			continue;
		}

		// O que está parado (o herói) não se espalha sobre o que corre.
		float share = clamp(length(way_at(at) * params.size) / reach, 0.0, 1.0);

		sum += textureLod(source, at, 0.0).rgb * share;
		weight += share;
	}

	imageStore(target, spot, vec4(sum / weight, color.a));
}
"""

static var _shared: Compositor

var _device: RenderingDevice
var _shader: RID
var _pipeline: RID
var _sampler: RID


func _init() -> void:
	effect_callback_type = EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
	needs_motion_vectors = true
	access_resolved_color = true
	enabled = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _device != null:
		for resource: RID in [_shader, _sampler]:
			if resource.is_valid():
				RenderingServer.free_rid(resource)


## O compositor do mundo, um só no jogo todo: quem tem WorldEnvironment põe este.
static func compositor() -> Compositor:
	if _shared == null:
		_shared = Compositor.new()
		_shared.compositor_effects = [MotionBlur.new()]

	return _shared


static func set_on(is_on: bool) -> void:
	compositor().compositor_effects[0].enabled = is_on


static func is_on() -> bool:
	return compositor().compositor_effects[0].enabled


## Quanto do vetor do quadro vira rastro: a mesma imagem a 30 e a 120 quadros por segundo.
static func strength_at(frame_seconds: float) -> float:
	return SHUTTER * clampf(FRAME_SECONDS / maxf(frame_seconds, 0.001), 0.25, 2.0)


## Roda na thread do desenho.
func _render_callback(_type: int, data: RenderData) -> void:
	var buffers: RenderSceneBuffersRD = data.get_render_scene_buffers() as RenderSceneBuffersRD

	if buffers == null or not _is_built():
		return

	var size: Vector2i = buffers.get_internal_size()

	if size.x == 0 or size.y == 0:
		return

	buffers.create_texture(
		CONTEXT,
		COPY,
		RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT,
		RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT,
		RenderingDevice.TEXTURE_SAMPLES_1,
		size,
		1,
		1,
		true,
		false
	)

	var color: RID = buffers.get_color_layer(0)
	var velocity: RID = buffers.get_velocity_layer(0)
	var copy: RID = buffers.get_texture_slice(CONTEXT, COPY, 0, 0, 1, 1)

	if velocity.is_valid():
		_dispatch(size, [color, velocity, copy], 0)
		_dispatch(size, [copy, velocity, color], 1)


func _is_built() -> bool:
	if _pipeline.is_valid():
		return true

	_device = RenderingServer.get_rendering_device()

	if _device == null:
		return false

	var source: RDShaderSource = RDShaderSource.new()
	var state: RDSamplerState = RDSamplerState.new()

	source.source_compute = SHADER
	_shader = _device.shader_create_from_spirv(_device.shader_compile_spirv_from_source(source))
	state.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	state.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	_sampler = _device.sampler_create(state)
	_pipeline = _device.compute_pipeline_create(_shader)

	return _pipeline.is_valid()


## textures: a imagem lida, o vetor de movimento e a imagem escrita.
func _dispatch(size: Vector2i, textures: Array[RID], is_copy: int) -> void:
	var frame_seconds: float = 1.0 / maxf(Engine.get_frames_per_second(), 1.0)
	var numbers: PackedFloat32Array = [size.x, size.y, strength_at(frame_seconds), LONGEST]
	var flags: PackedInt32Array = [is_copy, 0, 0, 0]
	var settings: PackedByteArray = numbers.to_byte_array() + flags.to_byte_array()
	var uniforms: Array[RDUniform] = [
		_sampled(0, textures[0]), _sampled(1, textures[1]), RDUniform.new()
	]

	uniforms[2].uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
	uniforms[2].binding = 2
	uniforms[2].add_id(textures[2])

	var list: int = _device.compute_list_begin()

	_device.compute_list_bind_compute_pipeline(list, _pipeline)
	_device.compute_list_bind_uniform_set(
		list, UniformSetCacheRD.get_cache(_shader, 0, uniforms), 0
	)
	_device.compute_list_set_push_constant(list, settings, settings.size())
	_device.compute_list_dispatch(
		list, ceili(size.x / float(GROUP)), ceili(size.y / float(GROUP)), 1
	)
	_device.compute_list_end()


func _sampled(binding: int, texture: RID) -> RDUniform:
	var uniform: RDUniform = RDUniform.new()

	uniform.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
	uniform.binding = binding
	uniform.add_id(_sampler)
	uniform.add_id(texture)

	return uniform
