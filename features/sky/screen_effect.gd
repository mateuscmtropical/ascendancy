extends CompositorEffect
## Base dos efeitos de imagem do jogo (MotionBlur, ContactShadow): monta o shader de cálculo na
## primeira vez e o roda sobre a imagem inteira. Tudo aqui corre na thread do desenho.

const GROUP: int = 8

var _device: RenderingDevice
var _shader: RID
var _pipeline: RID
var _sampler: RID


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _device != null:
		for resource: RID in [_shader, _sampler]:
			if resource.is_valid():
				RenderingServer.free_rid(resource)


func _is_built(code: String) -> bool:
	if _pipeline.is_valid():
		return true

	_device = RenderingServer.get_rendering_device()

	if _device == null:
		return false

	var source: RDShaderSource = RDShaderSource.new()
	var state: RDSamplerState = RDSamplerState.new()

	source.source_compute = code
	_shader = _device.shader_create_from_spirv(_device.shader_compile_spirv_from_source(source))
	state.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	state.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	_sampler = _device.sampler_create(state)
	_pipeline = _device.compute_pipeline_create(_shader)

	return _pipeline.is_valid()


## read: as texturas lidas, em binding 0, 1...; a imagem escrita vem logo depois delas.
func _dispatch(size: Vector2i, read: Array[RID], written: RID, settings: PackedByteArray) -> void:
	var uniforms: Array[RDUniform] = []
	var target: RDUniform = RDUniform.new()

	for binding in read.size():
		uniforms.append(_sampled(binding, read[binding]))

	target.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
	target.binding = read.size()
	target.add_id(written)
	uniforms.append(target)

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
