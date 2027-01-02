class_name CreatureVanish
extends Node3D
## O fim do bicho (pedido do dono: sumir com um efeito em vez de cair tombado): o corpo para no
## golpe (a animação desacelera até parar), acende por dentro, sobe um pouco e se desfaz em
## transparente (os materiais passam a ALPHA_DEPTH_PRE_PASS e a cor vai a zero, sem perder a cor
## dele), enquanto um punhado de faíscas douradas sobe de onde ele estava. Cada bicho mexe só em
## cópias dos materiais dele: os materiais do modelo são divididos entre todos da espécie. Um sopro
## com brilho (tools_src/compose_lock_sounds.py) acompanha o sumiço. Quem morre no fogo não esmaece:
## vira carvão enquanto cai e o fogo o come (CreatureCinder).

## A animação para nisto; o corpo fica parado este tempo antes de começar a se desfazer.
const FREEZE_SECONDS: float = 0.25
const HOLD_SECONDS: float = 0.12
## Desfazer: duração, quanto sobe e o tamanho no fim. O corpo encolhendo e subindo 30 cm lia como
## o goblin murchando (revisão de 13/12): agora sobe pouco e não encolhe (eram 0,3 m e 0,85;
## números do Claude, dono não escolheu).
const FADE_SECONDS: float = 0.9
const RISE: float = 0.1
const END_SCALE: float = 1.0
## Metade do desfazer em diante o corpo não faz mais sombra, nem a malha que só a faz por ele
## (SingleShadow): a sombra ficava no chão depois do bicho sumir (revisão de 13/12, porco, vaca,
## zebra e cavalo; e, filmado em 01/01, a das armaduras entre as lâmpadas dos salões).
const SHADOW_OFF_SHARE: float = 0.5
## O brilho de dentro, na cor do próprio bicho (a cor e a textura dele acesas), e a força no meio
## do desfazer. Era um dourado fixo de força 1,6: porco, zebra e cavalo viravam a mesma nuvem
## creme, quase invisível na estrada de terra (revisão de 13/12; 0,5 é número do Claude, dono não
## escolheu).
const GLOW_ENERGY: float = 0.5
## Faíscas: quantas, quanto vivem, tamanho e cor.
const SPARK_COUNT: int = 40
const SPARK_SECONDS: float = 1.3
const SPARK_SIZE: float = 0.07
const SPARK_COLOR: Color = Color(1.0, 0.85, 0.45)
## O menor meio lado da caixa de onde saem (m).
const SPARK_LEAST_REACH: float = 0.12
## Killed by fire (fireball or explosion), the coal it has become is eaten away in so long
## (CreatureCinder) and sheds embers, small and bright, instead of the golden sparks; the last of
## them live so long after it.
const BURN_SECONDS: float = 1.5
const EMBER_COUNT: int = 90
const EMBER_COLOR: Color = Color(4.0, 1.1, 0.16)
const EMBER_TAIL: float = 0.8
## Killed by the black fire (BlackFireHit, BlackBurn) the same burns violet over a black heart. The
## body carries the mark in its metadata, from the wound to the end.
const BLACK_FIRE: StringName = &"black_fire"
const BLACK_GLOW: Color = Color(0.3, 0.3, 0.36)
const BLACK_EMBER: Color = Color(1.1, 1.05, 1.5)
const BLACK_COAL: Color = Color(0.004, 0.004, 0.005)
## Caindo dentro do fogo que o matou, a silhueta do corpo aparece por cima das chamas (no Genshin o
## inimigo continua visível sob o efeito): inteira por IN_FIRE_SECONDS, quase toda a queda, e some
## em IN_FIRE_FADE_SECONDS, quando o fogo já virou fumaça. Número do Claude, dono não escolheu.
const IN_FIRE_SHADER: Shader = preload("res://features/mobs/creature_burn.gdshader")
const IN_FIRE_SECONDS: float = 0.8
const IN_FIRE_FADE_SECONDS: float = 0.5
const IN_FIRE_STRENGTH: float = 0.85
## Depois de todo fogo e fumaça (a maior prioridade deles é 5).
const IN_FIRE_PRIORITY: int = 10
const SOUND: AudioStream = preload("res://art/audio/creature_vanish.tres")
const SOUND_VOLUME_DB: float = -6.0
const SOUND_BUS: StringName = &"Effects"

## Fundo o bastante para nenhum chão do jogo deixar ver o corpo que aquece, e pequeno: a mesma ideia
## do EffectPrewarm (a câmera ainda o tem no campo de visão, senão nada seria desenhado).
const WARM_DEPTH: float = 6.0
const WARM_SCALE: float = 0.002

static var _in_fire_material: ShaderMaterial
static var _in_black_fire: ShaderMaterial
static var _spark_process: ParticleProcessMaterial
static var _ember_process: ParticleProcessMaterial
static var _black_ember: ParticleProcessMaterial
static var _spark_mesh: QuadMesh
## As cópias de material do aquecimento ficam vivas pela sessão: o shader de um material feito em
## código só vive enquanto existir algum material daquele jeito (sem isto o aquecimento se perderia
## ao fim do corpo de teste e a primeira morte compilaria tudo de novo).
static var _warm_materials: Array[BaseMaterial3D] = []

## Sem som (o corpo de aquecimento não pode apitar na carga).
var is_silent: bool = false
## Set before play: the fire variant (charred body, red embers).
var is_burned: bool = false
var is_black: bool = false
## A cor em que acende o corpo pintado por vértice.
var painted_glow: Color = Color.WHITE

var _fade_sound: AudioStream = SOUND
var _materials: Array[BaseMaterial3D] = []
## O corpo que o fogo come, em vez do que esmaece.
var _coals: Array[ShaderMaterial] = []
var _base_colors: Array[Color] = []
var _meshes: Array[GeometryInstance3D] = []
## As malhas que só a sombra dele desenha.
var _shades: Array[Node] = []
## O poder azul do cavaleiro, de material próprio: some junto com o corpo.
var _wisps: Array[Node] = []


## Toca o fim em body (com os meshes dele e o AnimationPlayer, se tiver) e chama done no fim.
## height é a altura do corpo, para as faíscas saírem dele inteiro.
func play(
	body: Node3D,
	meshes: Array[GeometryInstance3D],
	player: AnimationPlayer,
	height: float,
	done: Callable
) -> void:
	var tween: Tween = create_tween()
	var start_position: Vector3 = body.position
	var start_scale: Vector3 = body.scale
	var seconds: float = BURN_SECONDS if is_burned else FADE_SECONDS

	_fade_sound = KeepSounds.pick(body.get_parent(), "fade", SOUND)
	_meshes = meshes
	is_black = body.has_meta(BLACK_FIRE)
	_wisps = body.find_children("*", "PowerWisps", true, false)
	_shades = body.find_children("*", "MeshInstance3D", true, false).filter(_is_only_shadow)

	if is_burned:
		_coals = CreatureCinder.coals_of(meshes, is_black)

	for mesh in meshes:
		mesh.material_overlay = null

		if not is_burned:
			_take_materials(mesh)

	# The effect is a later child of the body and is freed before its model.
	# Keep overrides alive until the last mesh (including a lit shield) is gone.
	if not is_burned:
		body.set_meta(&"vanish_materials", _materials)

	if player != null:
		create_tween().tween_property(player, "speed_scale", 0.0, FREEZE_SECONDS)

	tween.tween_interval(HOLD_SECONDS)
	tween.tween_callback(_burst_sparks.bind(height))
	tween.tween_callback(_play_sound)
	tween.tween_method(_fade, 0.0, 1.0, seconds)
	tween.parallel().tween_property(body, "position", start_position + Vector3.UP * RISE, seconds)
	tween.parallel().tween_property(body, "scale", start_scale * END_SCALE, seconds)
	tween.tween_interval(EMBER_TAIL if is_burned else SPARK_SECONDS - FADE_SECONDS)
	tween.tween_callback(done)


## A silhueta de body, que o fogo acabou de matar, por cima das chamas enquanto ele cai; debaixo
## dela, ele vira carvão.
static func show_in_fire(body: Node3D, meshes: Array[GeometryInstance3D]) -> void:
	var tween: Tween = body.create_tween()
	var draw: Callable = func(strength: float) -> void:
		for mesh in meshes:
			mesh.set_instance_shader_parameter(&"strength", strength)

	for mesh in meshes:
		mesh.material_overlay = _in_black() if body.has_meta(BLACK_FIRE) else _in_fire()

	CreatureCinder.char_over(body, meshes, body.has_meta(BLACK_FIRE))
	draw.call(IN_FIRE_STRENGTH)
	tween.tween_interval(IN_FIRE_SECONDS)
	tween.tween_method(draw, IN_FIRE_STRENGTH, 0.0, IN_FIRE_FADE_SECONDS)
	tween.tween_callback(
		func() -> void:
			for mesh in meshes:
				mesh.material_overlay = null
	)


static func _in_fire() -> ShaderMaterial:
	if _in_fire_material == null:
		_in_fire_material = ShaderMaterial.new()
		_in_fire_material.shader = IN_FIRE_SHADER
		_in_fire_material.render_priority = IN_FIRE_PRIORITY

	return _in_fire_material


static func _in_black() -> ShaderMaterial:
	if _in_black_fire == null:
		_in_black_fire = _in_fire().duplicate()
		_in_black_fire.set_shader_parameter(&"coal", BLACK_COAL)
		_in_black_fire.set_shader_parameter(&"ember", BLACK_GLOW)

	return _in_black_fire


## Leaves on the body, or takes off it, the mark of the black fire.
static func blacken(body: Node3D, is_by_black_fire: bool) -> void:
	if is_by_black_fire:
		body.set_meta(BLACK_FIRE, true)
	elif body.has_meta(BLACK_FIRE):
		body.remove_meta(BLACK_FIRE)


## Aquece todas as espécies na carga, antes da primeira luta. Lê os clipes de golpe e as vozes, e
## cada uma desfaz um corpo dela, minúsculo e enterrado sob host, para o renderizador compilar os
## shaders do material que se desfaz (transparência em pontinhos com brilho, outro para cada tipo de
## malha) e o das faíscas. Sem isto a primeira morte do jogo engasgava (vários quadros de compilação
## no meio do golpe que acabou de matar).
static func warm(host: Node3D) -> void:
	for species in Creature.Species.values():
		_warm_species(species, host)


static func _warm_species(species: Creature.Species, host: Node3D) -> void:
	var body: CreatureBody = CreatureBody.new()

	host.add_child(body)
	body.build(species, false)
	ArtBody.library_of(ArtBook.BOOK_BY_SPECIES.get(species, {}))
	CreatureVoice.warm(species)

	for clip in body.death_clips():
		FallDust.thud_seconds(body._animation_player.get_animation(clip))

	warm_body(body)


## O fim de body, a ferro e no fogo, WARM_DEPTH abaixo de quem o hospeda.
static func warm_body(body: CreatureBody) -> void:
	var effect: CreatureVanish

	body.position = Vector3.DOWN * WARM_DEPTH
	body.scale = Vector3.ONE * WARM_SCALE
	effect = body.vanish(body.queue_free)
	effect.is_silent = true
	_warm_materials.append_array(effect.materials())
	# Killed by fire it wears other looks, and the first one must not compile mid-blast either.
	show_in_fire(body, twins_of(effect._meshes))


## Outra vez as mesmas malhas, no mesmo esqueleto: cada uma só veste um material por vez.
static func twins_of(meshes: Array[GeometryInstance3D]) -> Array[GeometryInstance3D]:
	var twins: Array[GeometryInstance3D] = []

	for mesh in meshes:
		twins.append(mesh.duplicate())
		mesh.add_sibling(twins.back())

	return twins


## Os materiais que este fim está desfazendo (cópias, só deste bicho).
func materials() -> Array[BaseMaterial3D]:
	return _materials


## Troca cada material de mesh por uma cópia que pode se desfazer.
func _take_materials(mesh: GeometryInstance3D) -> void:
	var instance: MeshInstance3D = mesh as MeshInstance3D

	if instance == null or instance.mesh == null:
		return

	for surface in instance.mesh.get_surface_count():
		var source: BaseMaterial3D = CreatureCinder.skin_of(instance, surface)
		var copy: BaseMaterial3D

		if source == null:
			continue

		copy = source.duplicate() as BaseMaterial3D
		# Smooth fade, not the hash's pixel noise (it read as squares, review of 13/12); the depth
		# pre-pass keeps the body from showing its own back through itself.
		copy.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
		copy.emission_enabled = true
		# Pintado por vértice, o branco do material não é a cor dele: acendia uma nuvem branca.
		# O lobo também é pintado, mas o material dele traz a tinta do pelo (CreatureCoat).
		copy.emission = (
			painted_glow
			if copy.vertex_color_use_as_albedo and not CreatureCoat.is_dyed(source)
			else Color(copy.albedo_color, 1.0)
		)
		copy.emission_texture = copy.albedo_texture
		copy.emission_energy_multiplier = 0.0
		instance.set_surface_override_material(surface, copy)
		_materials.append(copy)
		_base_colors.append(copy.albedo_color)


## share de 0 (inteiro) a 1 (sumido): a cor vai a zero e o brilho sobe e desce no caminho; o
## carvão, o fogo come.
func _fade(share: float) -> void:
	CreatureCinder.eat(_coals, share)

	for index in _materials.size():
		var color: Color = _base_colors[index]

		color.a *= 1.0 - share
		_materials[index].albedo_color = color
		_materials[index].emission_energy_multiplier = sin(share * PI) * GLOW_ENERGY

	for wisps: PowerWisps in _wisps.filter(is_instance_valid):
		wisps.gone = share

	if share >= SHADOW_OFF_SHARE:
		_put_out_shadow()


func _put_out_shadow() -> void:
	for mesh in _meshes.filter(is_instance_valid):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	for shade: MeshInstance3D in _shades.filter(is_instance_valid):
		shade.hide()


static func _is_only_shadow(mesh: MeshInstance3D) -> bool:
	return mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


func _play_sound() -> void:
	if is_silent:
		return

	var sound: AudioStreamPlayer3D = AudioStreamPlayer3D.new()

	sound.stream = _fade_sound
	sound.volume_db = SOUND_VOLUME_DB
	sound.bus = SOUND_BUS
	add_child(sound)
	sound.play()


func _burst_sparks(height: float) -> void:
	var sparks: GPUParticles3D = GPUParticles3D.new()
	var reach: AABB = _reach_of(get_parent(), height)
	var process: ParticleProcessMaterial

	_ensure_spark_resources()
	process = _spark_process

	if is_burned:
		process = _black_ember if is_black else _ember_process

	process = process.duplicate()
	process.emission_box_extents = (reach.size * 0.5).maxf(SPARK_LEAST_REACH)
	sparks.process_material = process
	sparks.amount = EMBER_COUNT if is_burned else SPARK_COUNT
	sparks.lifetime = SPARK_SECONDS
	sparks.one_shot = true
	# As brasas sobem enquanto o fogo come; as faíscas, quase todas de uma vez.
	sparks.explosiveness = 0.2 if is_burned else 0.7
	sparks.draw_pass_1 = _spark_mesh
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sparks)
	sparks.top_level = true
	# As do corpo que só aquece são minúsculas como ele.
	sparks.global_transform = Transform3D(
		Basis.from_scale(Vector3.ONE * (WARM_SCALE if is_silent else 1.0)), reach.get_center()
	)
	sparks.emitting = true


## De onde saem as faíscas: do corpo como está agora, caído ou de pé (saíam de onde ele estava
## antes de cair). Sem esqueleto, do meio da altura dele.
static func _reach_of(body: Node3D, height: float) -> AABB:
	var skeleton: Skeleton3D = body.find_child("Skeleton3D", true, false) as Skeleton3D
	var points: PackedVector3Array = []
	var reach: AABB

	if skeleton == null:
		return AABB(body.global_position + Vector3.UP * height * 0.5, Vector3.ZERO)

	for bone in skeleton.get_bone_count():
		# O osso de raiz fica onde o bicho estava.
		if skeleton.get_bone_parent(bone) >= 0:
			points.append(skeleton.to_global(skeleton.get_bone_global_pose(bone).origin))

	reach = AABB(points[0], Vector3.ZERO)

	for point in points:
		reach = reach.expand(point)

	return reach


static func _ensure_spark_resources() -> void:
	var material: StandardMaterial3D
	var fade: Gradient
	var ramp: GradientTexture1D

	if _spark_process != null:
		return

	fade = Gradient.new()
	fade.set_color(0, SPARK_COLOR)
	fade.set_color(1, Color(SPARK_COLOR, 0.0))
	ramp = GradientTexture1D.new()
	ramp.gradient = fade
	_spark_process = ParticleProcessMaterial.new()
	_spark_process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	_spark_process.emission_box_extents = Vector3(0.35, 0.45, 0.35)
	_spark_process.direction = Vector3.UP
	_spark_process.spread = 30.0
	_spark_process.initial_velocity_min = 0.5
	_spark_process.initial_velocity_max = 1.4
	_spark_process.gravity = Vector3(0.0, 0.6, 0.0)
	_spark_process.damping_min = 0.4
	_spark_process.damping_max = 0.8
	_spark_process.scale_min = 0.6
	_spark_process.scale_max = 1.2
	_spark_process.color_ramp = ramp
	material = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.vertex_color_use_as_albedo = true
	# Round, not square: square sparks read as pixels (review of 13/12).
	material.albedo_texture = HitSparks.round_spot()
	_spark_mesh = QuadMesh.new()
	_spark_mesh.size = Vector2.ONE * SPARK_SIZE
	_spark_mesh.material = material
	_ember_process = _embers(EMBER_COLOR)
	_black_ember = _embers(BLACK_EMBER)


static func _embers(color: Color) -> ParticleProcessMaterial:
	var process: ParticleProcessMaterial = _spark_process.duplicate()
	var cooling: GradientTexture1D = GradientTexture1D.new()

	cooling.gradient = Gradient.new()
	cooling.gradient.set_color(0, color)
	cooling.gradient.set_color(1, Color(color.darkened(0.6), 0.0))
	cooling.use_hdr = true
	process.color_ramp = cooling
	process.scale_min = 0.2
	process.scale_max = 0.6
	process.initial_velocity_max = 1.8
	process.gravity = Vector3(0.0, 1.2, 0.0)
	# Sobem aos volteios, como de uma fogueira.
	process.turbulence_enabled = true
	process.turbulence_noise_strength = 1.4
	process.turbulence_influence_min = 0.04
	process.turbulence_influence_max = 0.16

	return process
