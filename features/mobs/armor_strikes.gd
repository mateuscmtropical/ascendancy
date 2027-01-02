class_name ArmorStrikes
extends Node3D
## O que se vê do golpe de uma armadura viva, do aviso ao acerto. Antes: brasas correm do ar para o
## que vai bater (ArmorIron: a espada, o escudo, a outra adaga), uma estrela cresce nele, o fogo
## frio sobe pelo ferro e a luz dele cai em volta. No golpe: a lua de fogo atrás do fio (SoulEdge),
## línguas e fagulhas que a arma larga no ar; quem atira solta um estalo na boca da arma, e o virote
## vai aceso (SoulBolt). No herói: um talho de luz no sentido do corte e a mesma explosão, ondas e
## brasas dos projéteis (ShotContact, ShotBloom), cada classe na cor dela. Só desenho: dano, tempo e
## alcance são os de sempre. Nasce no primeiro despertar, como a alma (ArmorSoul). Números do
## Claude, dono não escolheu.

const TINTS: Dictionary[String, Color] = {
	ArmorTactics.WARRIOR: Color(0.42, 0.7, 1.0),
	ArmorTactics.ASSASSIN: Color(0.68, 0.42, 1.0),
	ArmorTactics.ARCHER: Color(0.4, 0.93, 1.0),
	ArmorTactics.MAGE: ArmorSpells.COLOR,
}
## O tamanho do que abre no herói, e o do golpe pesado (heavy) contra ele. O da assassina é menor:
## ela bate quatro vezes seguidas, e quem aparece são os talhos.
const SIZES: Dictionary[String, float] = {
	ArmorTactics.WARRIOR: 0.85,
	ArmorTactics.ASSASSIN: 0.45,
	ArmorTactics.ARCHER: 0.6,
	ArmorTactics.MAGE: 0.75,
}
const HEAVY: float = 1.45
const ON_SHIELD: float = 0.7
## O estalo na boca da besta e no cajado.
const MUZZLES: Dictionary[String, float] = {ArmorTactics.ARCHER: 0.42, ArmorTactics.MAGE: 0.6}
const THROW_SOUND: AudioStream = preload("res://art/audio/arcane_throw.tres")
const THROW_BOOST_DB: float = 9.0
const VEIL: Shader = preload("res://art/shaders/soul_veil.gdshader")
const GASH: Shader = preload("res://art/shaders/soul_gash.gdshader")
## Segundos antes do acerto em que a arma começa a acender, e em quanto apaga depois.
const GROWS: float = 0.42
const DIES: float = 0.28
const STAR_METRES: float = 0.8
const STAR_RAYS: float = 0.7
const LIGHT: float = 3.0
const LIGHT_REACH: float = 4.5
const GATHER: int = 26
const GATHER_RING: float = 0.5
const GATHER_SECONDS: float = 0.3
const SPARKS: int = 54
const FLAMES: int = 22
const FLAME_METRES: Vector2 = Vector2(0.2, 0.36)
const GASH_METRES: Vector2 = Vector2(0.42, 1.9)
const GASH_SECONDS: float = 0.3
const LEAST_GASH: float = 0.85
## A assassina abre dois, cruzados: o segundo vem isto depois, girado isto.
const SECOND_AFTER: float = 0.06
const SECOND_TURN: float = 1.25
## A altura do talho no herói, venha a arma de onde vier.
const WOUND_HEIGHT: Vector2 = Vector2(0.85, 1.4)
const DUST_HEIGHT: float = 0.45

static var _gashes: Dictionary[Color, ShaderMaterial] = {}
static var _veils: Dictionary[Color, ShaderMaterial] = {}

var role: String = ArmorTactics.WARRIOR
## O calor da arma que vai bater.
var heat: float:
	get:
		return _next.heat

var _creature: Creature
var _irons: Array[ArmorIron] = []
## A que vai bater, e a que está passando agora.
var _next: ArmorIron
var _cutting: ArmorIron
var _star: MeshInstance3D
var _light: OmniLight3D = OmniLight3D.new()
var _gather: CPUParticles3D
var _sparks: CPUParticles3D
var _flames: CPUParticles3D
var _seconds: float = 0.0


static func tint_of(of_role: String) -> Color:
	return TINTS.get(of_role, TINTS[ArmorTactics.WARRIOR])


## Prende os efeitos ao bicho que veste model; a arma já está na mão.
static func arm(creature: Creature, model: LivingArmorModel) -> ArmorStrikes:
	var strikes: ArmorStrikes = ArmorStrikes.new()

	strikes.name = "Strikes"
	strikes._creature = creature
	strikes.role = model.role if TINTS.has(model.role) else ArmorTactics.WARRIOR
	strikes._irons = ArmorIron.all_of(model)
	strikes._next = strikes._irons[0]
	strikes._cutting = strikes._irons[0]
	creature.add_child(strikes)

	return strikes


## Compila os materiais na carga da fase, com a alma (ArmorSoul.warm). As camadas da explosão são
## aquecidas pelo herói (PlayerCombat).
static func warm(host: Node3D) -> void:
	var sample: Node3D = Node3D.new()

	for look: Material in [
		SoulEdge.look_of(tint_of(ArmorTactics.WARRIOR)),
		_gash_look(tint_of(ArmorTactics.WARRIOR)),
		_veil_look(tint_of(ArmorTactics.WARRIOR)),
		_tinted(ShotContact.STING_SHADER, tint_of(ArmorTactics.WARRIOR)),
	]:
		var sheet: MeshInstance3D = MeshInstance3D.new()

		sheet.mesh = QuadMesh.new()
		sheet.material_override = look
		sample.add_child(sheet)

	EffectPrewarm.keep(sample, host)
	ArmorSpells.warm(host)


func _ready() -> void:
	var tint: Color = tint_of(role)

	top_level = true
	# Depois da animação deste quadro: a estrela ficava um quadro atrás da ponta.
	process_priority = 100
	_star = ShotBloom.flare(tint, STAR_METRES, STAR_RAYS)
	_star.visible = false
	add_child(_star)
	_light.light_color = tint
	_light.omni_range = LIGHT_REACH
	_light.shadow_enabled = false
	_light.visible = false
	add_child(_light)
	_gather = _gathering(tint)
	_sparks = _shedding(tint)
	_flames = _burning()


func _process(delta: float) -> void:
	var artist: CreatureArtist = _creature._artist
	var left: float = artist.seconds_to_strike()
	var is_near: bool = left < GROWS and artist.is_busy() and not _creature.vitals.is_dead()
	var striking: Array = _irons_of(artist, artist._done)

	_seconds += delta
	_next = striking[0]
	_cutting = _irons_of(artist, artist._done - 1)[0] if _has_just_cut(artist) else _next

	for iron in _irons:
		iron.burn(
			1.0 - left / GROWS if is_near and iron in striking else 0.0,
			delta / DIES,
			_veil_look(tint_of(role))
		)

	_place(artist)
	_show(is_near and left > 0.06, _cuts(artist))


## O que ela leva na mão esquerda.
func shield() -> ArmorIron:
	return _irons[1]


## Um acerto de corpo a corpo saiu: answer é o que o herói fez dele (PlayerCombat).
func landed(move: Dictionary, count: int, combat: PlayerCombat) -> void:
	var is_heavy: bool = move.get("heavy", false)
	var ground: Vector3 = _creature.global_position + _creature.global_basis.z * 0.9

	if role == ArmorTactics.WARRIOR and not move.has("slams"):
		FallDust.burst(_creature.get_parent(), ground, DUST_HEIGHT)
	elif ArtStrike.hits_ground(move, count):
		if KeepSounds.serves(_creature):
			BlowSounds.play(_creature.get_parent(), KeepSounds.bank("ground"), ground)
		# A pancada no chão abre a onda deitada e joga as brasas para cima.
		ShotContact.bloom(
			_creature.get_parent(),
			ground + _creature.global_basis.z * 0.6 + Vector3.UP * 0.12,
			Vector3.DOWN,
			tint_of(role),
			SIZES[role] * HEAVY,
			ShotBloom.Kind.HARD
		)

	if combat == null:
		return

	if combat.answer == PlayerCombat.Answer.HURT:
		_open_wound(combat, SIZES[role] * (HEAVY if is_heavy else 1.0))
	elif combat.answer in [PlayerCombat.Answer.HELD, PlayerCombat.Answer.DEFLECTED]:
		ShotContact.bloom(
			_creature.get_parent(),
			combat.model.to_global(PlayerStagger.GUARD_SPARK_SPOT),
			_way_to(combat),
			tint_of(role),
			SIZES[role] * ON_SHIELD,
			ShotBloom.Kind.HARD
		)


## O tiro saiu de from para target.
func loosed(from: Vector3, target: Vector3) -> void:
	if role == ArmorTactics.MAGE:
		Destruction.boost(
			Destruction.play_sound_at(
				KeepSounds.pick(_creature, "throw", THROW_SOUND),
				from,
				CreatureArcher.ARROW_ENERGY,
				self
			),
			THROW_BOOST_DB
		)

	(
		ShotContact
		. bloom(
			_creature.get_parent(),
			from,
			from.direction_to(target),
			tint_of(role),
			MUZZLES.get(role, 0.42),
			# A onda em volta da besta parecia uma água-viva: na boca dela, só o estalo e as brasas.
			ShotBloom.Kind.ARCANE if role == ArmorTactics.MAGE else ShotBloom.Kind.WET
		)
	)


func _way_to(combat: PlayerCombat) -> Vector3:
	var way: Vector3 = combat.player.global_position - _creature.global_position

	return Vector3(way.x, 0.0, way.z).normalized()


func _open_wound(combat: PlayerCombat, size: float) -> void:
	var world: Node = _creature.get_parent()
	var way: Vector3 = _way_to(combat)
	var tint: Color = tint_of(role)
	var feet: Vector3 = combat.player.global_position
	var height: float = clampf(_star.global_position.y - feet.y, WOUND_HEIGHT.x, WOUND_HEIGHT.y)
	var at: Vector3 = feet + Vector3.UP * height - way * 0.18
	var burst: HitSparks = HitSparks.burst(world, at, way, true, 1.0 + size * 0.6)
	var swing: Vector3 = _cutting.swing if _cutting.swing.length_squared() > 0.0001 else way

	# O aço do guerreiro solta faísca quente no meio do fogo frio; o dos outros, só da cor deles.
	if role != ArmorTactics.WARRIOR:
		burst.tint(tint)

	ShotContact.bloom(world, at, way, tint, size, ShotBloom.Kind.HARD)
	ShotContact.whiten(combat, tint)
	_gash(world, at, swing, tint, maxf(size, LEAST_GASH), 0.0)

	if role == ArmorTactics.ASSASSIN:
		_gash(world, at, swing.rotated(way, SECOND_TURN), tint, LEAST_GASH, SECOND_AFTER)


## Com que ela dá o acerto de número index (a chave with do golpe); sem dizer, com a da direita.
func _irons_of(artist: CreatureArtist, index: int) -> Array:
	return ArmorIron.IRONS[artist.iron_of(index)].map(func(at: int) -> ArmorIron: return _irons[at])


## O acerto de antes ainda está passando: o risco e as fagulhas são da arma dele.
func _has_just_cut(artist: CreatureArtist) -> bool:
	return (
		artist._done > 0
		and artist.is_busy()
		and artist._clock - artist._strikes()[artist._done - 1].x < BlowRibbons.SPAN.y
	)


func _cuts(artist: CreatureArtist) -> bool:
	return (
		artist.is_busy()
		and not artist._move.has("shoots")
		and BossStrike.is_cutting(artist._strikes(), artist._clock, BlowRibbons.SPAN)
	)


## A estrela e a luz vão na arma: na lâmina, ou na boca de onde sai o tiro.
func _place(artist: CreatureArtist) -> void:
	var ends: Array[Vector3] = _next.ends()
	var at: Vector3 = ends[0].lerp(ends[1], 0.7)

	if artist.is_busy() and artist._move.has("shoots"):
		at = ShotCharge.muzzle_of(
			_creature, artist._move, _creature.global_position + Vector3.UP * 1.2
		)
		ends[1] = at

	_star.global_position = ends[1]
	_light.global_position = at
	_gather.global_position = at

	for iron in _irons:
		iron.watch(iron.ends()[1])

	_place_fire(_cutting.ends())


## As línguas e as fagulhas saem do fio inteiro da arma que passa, ou da face do escudo.
func _place_fire(ends: Array[Vector3]) -> void:
	var along: Vector3 = ends[1] - ends[0]

	if along.length_squared() < 0.0001:
		return

	for emitter: CPUParticles3D in [_sparks, _flames]:
		emitter.global_transform = Transform3D(
			Basis(Quaternion(Vector3.UP, along.normalized())), ends[0] + along * 0.6
		)
		emitter.emission_box_extents = Vector3(_cutting.width, along.length() * 0.5, _cutting.width)


func _show(is_gathering: bool, is_cutting: bool) -> void:
	var is_hot: bool = heat > 0.01

	_gather.emitting = is_gathering
	_sparks.emitting = is_cutting and _cutting.has_edge
	_flames.emitting = (is_cutting or heat > 0.5) and _cutting.has_edge
	_star.visible = is_hot
	_star.scale = Vector3.ONE * STAR_METRES * heat * (1.0 + 0.12 * sin(_seconds * 34.0))
	_star.set_instance_shader_parameter(&"turn", _seconds * 4.0)
	_light.visible = is_hot
	_light.light_energy = LIGHT * heat * heat


## Brasas que nascem em volta e correm para a arma.
func _gathering(tint: Color) -> CPUParticles3D:
	var grains: CPUParticles3D = ShotBloom.motes(tint, GATHER, GATHER_SECONDS, 0.085)

	grains.one_shot = false
	grains.explosiveness = 0.0
	grains.emitting = false
	grains.local_coords = true
	grains.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE_SURFACE
	grains.emission_sphere_radius = GATHER_RING
	grains.initial_velocity_min = 0.0
	grains.initial_velocity_max = 0.0
	grains.gravity = Vector3.ZERO
	grains.radial_accel_min = -2.0 * GATHER_RING / GATHER_SECONDS ** 2.0
	grains.radial_accel_max = grains.radial_accel_min * 0.8
	add_child(grains)

	return grains


## Fagulhas que a arma larga por onde passa.
func _shedding(tint: Color) -> CPUParticles3D:
	var sparks: CPUParticles3D = ShotBloom.motes(tint, SPARKS, 0.6, 0.075)

	sparks.one_shot = false
	sparks.explosiveness = 0.0
	sparks.emitting = false
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	sparks.direction = Vector3.UP
	sparks.spread = 180.0
	sparks.initial_velocity_min = 0.3
	sparks.initial_velocity_max = 1.8
	sparks.damping_min = 1.5
	sparks.damping_max = 3.0
	sparks.gravity = Vector3.DOWN * 1.6
	sparks.lifetime_randomness = 0.5
	add_child(sparks)

	return sparks


## Línguas do fogo da alma (ArmorSoul) que ficam no ar atrás do ferro.
func _burning() -> CPUParticles3D:
	var flames: CPUParticles3D = CPUParticles3D.new()
	var tongue: QuadMesh = QuadMesh.new()

	tongue.size = FLAME_METRES
	tongue.material = ArmorSoul.FLAME
	flames.mesh = tongue
	flames.amount = FLAMES
	flames.lifetime = 0.42
	flames.emitting = false
	flames.local_coords = false
	flames.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	flames.angle_max = 360.0
	flames.direction = Vector3.UP
	flames.spread = 60.0
	flames.initial_velocity_min = 0.1
	flames.initial_velocity_max = 0.6
	flames.gravity = Vector3.UP * 0.8
	flames.scale_amount_min = 0.5
	flames.scale_amount_curve = HitSparks._fading(1.0, 0.2)
	flames.color_ramp = HitSparks._thinning()
	flames.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(flames)

	return flames


static func _gash(
	world: Node, at: Vector3, swing: Vector3, tint: Color, size: float, after: float
) -> void:
	var cut: MeshInstance3D = MeshInstance3D.new()
	var run: Tween

	cut.mesh = QuadMesh.new()
	cut.material_override = _gash_look(tint)
	cut.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cut.extra_cull_margin = 1.0
	cut.top_level = true
	cut.visible = after <= 0.0
	cut.transform = Transform3D(
		Basis(Quaternion(Vector3.UP, swing.normalized())).scaled_local(
			Vector3(GASH_METRES.x, GASH_METRES.y, 1.0) * size
		),
		at
	)
	world.add_child(cut)
	run = cut.create_tween()

	if after > 0.0:
		run.tween_interval(after)
		run.tween_callback(cut.show)

	run.tween_method(
		func(age: float) -> void: cut.set_instance_shader_parameter(&"age", age),
		0.0,
		1.0,
		GASH_SECONDS
	)
	run.tween_callback(cut.queue_free)


static func _gash_look(tint: Color) -> ShaderMaterial:
	if not _gashes.has(tint):
		_gashes[tint] = _tinted(GASH, tint)

	return _gashes[tint]


static func _veil_look(tint: Color) -> ShaderMaterial:
	if not _veils.has(tint):
		_veils[tint] = _tinted(VEIL, tint)
		_veils[tint].set_shader_parameter(&"noise_texture", SoulEdge.NOISE)

	return _veils[tint]


static func _tinted(shader: Shader, tint: Color) -> ShaderMaterial:
	var look: ShaderMaterial = ShaderMaterial.new()

	look.shader = shader
	look.set_shader_parameter(&"tint", tint)

	return look
