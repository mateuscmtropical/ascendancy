extends GutTest
## Preparo das texturas de queimado (ScorchTrail e ScorchMark) em segundo plano (OwnThreads) ao
## abrir a magia de bola de fogo: evita o engasgo de 150-350 ms no primeiro uso e garante imagem
## igual byte a byte ao preparo síncrono original.

const MAX_WAIT_MS: int = 5000

var _stage: Node3D


func before_each() -> void:
	_stage = Node3D.new()
	add_child_autofree(_stage)


func after_each() -> void:
	ScorchTrail.finish_prepare()
	ScorchMark.finish_prepare()


## Sem o preparo em _ready, as texturas só nasciam no primeiro ScorchTrail.new()/ScorchMark.new()
## e travavam o primeiro quadro da bola de fogo. Aqui elas ficam prontas antes de qualquer uso.
func test_fireball_spell_prepares_scorch_textures_in_background_before_first_use() -> void:
	var spell: FireballSpell = FireballSpell.new()
	var deadline: int
	var cached_trail_albedo: ImageTexture
	var cached_trail_emission: ImageTexture
	var cached_round_albedo: ImageTexture
	var cached_round_emission: ImageTexture
	var cached_mark_albedo: ImageTexture
	var cached_mark_emission: ImageTexture
	var trail: ScorchTrail
	var mark: ScorchMark

	_reset_scorch_caches()
	assert_false(ScorchTrail.are_textures_ready(), "rastro começa sem textura")
	assert_false(ScorchMark.are_textures_ready(), "mancha começa sem textura")

	_stage.add_child(spell)
	assert_true(
		ScorchTrail._bake_task >= 0 or ScorchTrail.are_textures_ready(),
		"FireballSpell._ready dispara o preparo do ScorchTrail em OwnThreads"
	)
	assert_true(
		ScorchMark._bake_task >= 0 or ScorchMark.are_textures_ready(),
		"FireballSpell._ready dispara o preparo do ScorchMark em OwnThreads"
	)

	deadline = Time.get_ticks_msec() + MAX_WAIT_MS

	while (
		(not ScorchTrail.are_textures_ready() or not ScorchMark.are_textures_ready())
		and Time.get_ticks_msec() < deadline
	):
		await wait_process_frames(1)

	assert_true(ScorchTrail.are_textures_ready(), "ScorchTrail pronto antes do primeiro uso")
	assert_true(ScorchMark.are_textures_ready(), "ScorchMark pronto antes do primeiro uso")
	assert_false(spell.is_processing(), "_process desligado assim que todas as texturas sobem")
	assert_true(OwnThreads._threads.is_empty(), "nenhuma thread solta após o preparo")
	assert_eq(OwnThreads._working, 0)

	cached_trail_albedo = ScorchTrail._albedo_texture
	cached_trail_emission = ScorchTrail._emission_texture
	cached_round_albedo = ScorchTrail._round_albedo
	cached_round_emission = ScorchTrail._round_emission
	cached_mark_albedo = ScorchMark._albedo_texture
	cached_mark_emission = ScorchMark._emission_texture

	trail = autofree(ScorchTrail.new())
	mark = autofree(ScorchMark.new())

	assert_eq(trail.texture_albedo, cached_trail_albedo)
	assert_eq(trail.texture_emission, cached_trail_emission)
	assert_eq(ScorchTrail._round_albedo, cached_round_albedo)
	assert_eq(ScorchTrail._round_emission, cached_round_emission)
	assert_eq(mark.texture_albedo, cached_mark_albedo)
	assert_eq(mark.texture_emission, cached_mark_emission)


## As quatro texturas do ScorchTrail geradas em OwnThreads batem byte a byte com o caminho síncrono
## e com a fórmula original (mesmas sementes 11 e 29).
func test_prepared_scorch_trail_textures_match_synchronous_bake_byte_for_byte() -> void:
	var sync_trail: ScorchTrail
	var sync_bytes: Array[PackedByteArray] = []
	var reference_long: Array[Image] = _reference_trail_images(ScorchTrail.TEXTURE_SIZE, false)
	var reference_round: Array[Image] = _reference_trail_images(
		ScorchTrail.ROUND_TEXTURE_SIZE, true
	)
	var async_textures: Array[ImageTexture] = []
	var reference_images: Array[Image] = [
		reference_long[0],
		reference_long[1],
		reference_round[0],
		reference_round[1],
	]
	var labels: Array[String] = ["albedo", "emission", "round_albedo", "round_emission"]

	_reset_scorch_caches()
	sync_trail = autofree(ScorchTrail.new())
	assert_eq(sync_trail.texture_albedo, ScorchTrail._albedo_texture)
	(
		sync_bytes
		. assign(
			[
				ScorchTrail._albedo_texture.get_image().get_data(),
				ScorchTrail._emission_texture.get_image().get_data(),
				ScorchTrail._round_albedo.get_image().get_data(),
				ScorchTrail._round_emission.get_image().get_data(),
			]
		)
	)

	_reset_scorch_caches()
	ScorchTrail.prepare()
	assert_gte(ScorchTrail._bake_task, 0)
	ScorchTrail.finish_prepare()
	assert_true(ScorchTrail.are_textures_ready())
	assert_eq(ScorchTrail._bake_task, -1)

	(
		async_textures
		. assign(
			[
				ScorchTrail._albedo_texture,
				ScorchTrail._emission_texture,
				ScorchTrail._round_albedo,
				ScorchTrail._round_emission,
			]
		)
	)

	for index in async_textures.size():
		_assert_texture_matches(
			async_textures[index], reference_images[index], sync_bytes[index], labels[index]
		)


## As duas texturas do ScorchMark geradas em OwnThreads batem byte a byte com o caminho síncrono e
## com a fórmula original (mesma semente 7).
func test_prepared_scorch_mark_textures_match_synchronous_bake_byte_for_byte() -> void:
	var sync_mark: ScorchMark
	var sync_bytes: Array[PackedByteArray] = []
	var reference_images: Array[Image] = _reference_mark_images()
	var async_textures: Array[ImageTexture] = []
	var labels: Array[String] = ["mark_albedo", "mark_emission"]

	_reset_scorch_caches()
	sync_mark = autofree(ScorchMark.new())
	assert_eq(sync_mark.texture_albedo, ScorchMark._albedo_texture)
	(
		sync_bytes
		. assign(
			[
				ScorchMark._albedo_texture.get_image().get_data(),
				ScorchMark._emission_texture.get_image().get_data(),
			]
		)
	)

	_reset_scorch_caches()
	ScorchMark.prepare()
	assert_gte(ScorchMark._bake_task, 0)
	ScorchMark.finish_prepare()
	assert_true(ScorchMark.are_textures_ready())
	assert_eq(ScorchMark._bake_task, -1)

	async_textures.assign([ScorchMark._albedo_texture, ScorchMark._emission_texture])

	for index in async_textures.size():
		_assert_texture_matches(
			async_textures[index], reference_images[index], sync_bytes[index], labels[index]
		)


## Sair da árvore antes de o preparo acabar fecha as threads sem vazar tarefa pendente.
func test_freeing_fireball_spell_early_joins_background_threads() -> void:
	var spell: FireballSpell = FireballSpell.new()

	_reset_scorch_caches()
	_stage.add_child(spell)
	_stage.remove_child(spell)
	spell.free()

	assert_eq(ScorchTrail._bake_task, -1)
	assert_eq(ScorchMark._bake_task, -1)
	assert_true(ScorchTrail.are_textures_ready())
	assert_true(ScorchMark.are_textures_ready())
	assert_true(OwnThreads._threads.is_empty(), "threads fechadas no _exit_tree")
	assert_eq(OwnThreads._working, 0)


func _reset_scorch_caches() -> void:
	ScorchTrail.finish_prepare()
	ScorchMark.finish_prepare()
	ScorchTrail._albedo_texture = null
	ScorchTrail._emission_texture = null
	ScorchTrail._round_albedo = null
	ScorchTrail._round_emission = null
	ScorchTrail._baked_images.clear()
	ScorchMark._albedo_texture = null
	ScorchMark._emission_texture = null
	ScorchMark._baked_images.clear()


func _assert_texture_matches(
	actual: ImageTexture, reference: Image, sync_bytes: PackedByteArray, label: String
) -> void:
	var actual_image: Image = actual.get_image()
	var actual_bytes: PackedByteArray = actual_image.get_data()

	assert_eq(actual_image.get_size(), reference.get_size(), "%s tamanho" % label)
	assert_eq(actual_image.get_format(), Image.FORMAT_RGBA8, "%s formato" % label)
	assert_gt(actual_bytes.size(), 0, "%s não vazia" % label)
	assert_true(actual_bytes == sync_bytes, "%s igual ao síncrono byte a byte" % label)
	assert_true(
		actual_bytes == reference.get_data(), "%s igual à referência original byte a byte" % label
	)


func _reference_trail_images(texture_size: Vector2i, is_round: bool) -> Array[Image]:
	var albedo: Image = Image.create_empty(
		texture_size.x, texture_size.y, false, Image.FORMAT_RGBA8
	)
	var emission: Image = Image.create_empty(
		texture_size.x, texture_size.y, false, Image.FORMAT_RGBA8
	)
	var noise: FastNoiseLite = FastNoiseLite.new()
	var ash_noise: FastNoiseLite = FastNoiseLite.new()

	noise.seed = 11
	noise.frequency = 0.08
	noise.fractal_octaves = 3
	ash_noise.seed = 29
	ash_noise.frequency = 0.35

	for pixel_index in texture_size.x * texture_size.y:
		@warning_ignore("integer_division")
		var pixel: Vector2i = Vector2i(pixel_index % texture_size.x, pixel_index / texture_size.x)
		var grain: float = noise.get_noise_2d(pixel.x, pixel.y) * 0.5 + 0.5
		var across: float = absf((pixel.x + 0.5) / texture_size.x * 2.0 - 1.0)
		var down: float = absf((pixel.y + 0.5) / texture_size.y * 2.0 - 1.0)
		var shape: float = Vector2(across, down).length() if is_round else across
		var along: float = (pixel.y + 0.5) / ScorchTrail.TEXTURE_SIZE.y
		var into_cap: float = (
			1.0 - clampf(minf(along, 1.0 - along) / ScorchTrail.CAP_SHARE, 0.0, 1.0)
		)
		var base_reach: float = shape if is_round else Vector2(across, into_cap).length()
		var reach: float = base_reach + (grain - 0.5) * 0.4
		var cover: float = 1.0 - smoothstep(0.86, 1.0, reach)
		var ember_grain: float = ash_noise.get_noise_2d(pixel.x * 0.35, pixel.y * 0.35) * 0.5 + 0.5
		var ember_band: float = (
			smoothstep(0.35, 0.55, shape) * (1.0 - smoothstep(0.75, 0.9, shape))
			if is_round
			else 1.0 - smoothstep(0.6, 0.85, across)
		)
		var ember: float = smoothstep(0.52, 0.74, ember_grain) * ember_band
		var ash_grain: float = ash_noise.get_noise_2d(pixel.x, pixel.y) * 0.5 + 0.5
		var speck: float = 0.4 if ash_grain > 0.62 else (-1.0 if ash_grain < 0.3 else 0.0)
		var side: float = shape + (grain - 0.5) * 0.35
		var ground: Color = ScorchTrail.BURNT_SOIL_COLOR.lerp(
			ScorchTrail.ASH_COLOR, maxf(speck, 0.0)
		)
		var color: Color

		ground = ground.lerp(ScorchTrail.CHARCOAL_COLOR, maxf(-speck, 0.0))
		color = ground.lerp(ScorchTrail.SOIL_COLOR, smoothstep(0.6, 0.95, side))
		color.a = cover
		albedo.set_pixelv(pixel, color)
		emission.set_pixelv(pixel, ScorchMark.EMBER_COLOR * clampf(ember, 0.0, 1.0) * cover)

	return [albedo, emission]


func _reference_mark_images() -> Array[Image]:
	var size: int = ScorchMark.TEXTURE_SIZE
	var half: float = size * 0.5
	var albedo: Image = Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	var emission: Image = Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	var noise: FastNoiseLite = FastNoiseLite.new()

	noise.seed = 7
	noise.frequency = 0.06
	noise.fractal_octaves = 3

	for pixel_index in size * size:
		@warning_ignore("integer_division")
		var pixel: Vector2i = Vector2i(pixel_index % size, pixel_index / size)
		var offset: Vector2 = (Vector2(pixel) + Vector2.ONE * 0.5 - Vector2.ONE * half) / half
		var grain: float = noise.get_noise_2d(pixel.x, pixel.y) * 0.5 + 0.5
		var reach: float = offset.length() + (grain - 0.5) * 0.35
		var cover: float = pow(1.0 - smoothstep(0.25, 1.0, reach), 1.5)
		var ember: float = smoothstep(0.62, 0.82, grain) * (1.0 - absf(reach - 0.45) / 0.3)
		var color: Color = ScorchMark.CHAR_COLOR.lerp(
			ScorchMark.SOOT_COLOR, smoothstep(0.2, 0.8, reach)
		)

		color.a = cover * 0.85
		albedo.set_pixelv(pixel, color)
		emission.set_pixelv(pixel, ScorchMark.EMBER_COLOR * clampf(ember, 0.0, 1.0) * cover)

	return [albedo, emission]
