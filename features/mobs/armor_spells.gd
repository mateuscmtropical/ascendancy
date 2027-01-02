class_name ArmorSpells
extends Node3D
## O orbe da armadura maga: lento e aceso, voa reto até onde o herói estava ao soltar (dá para sair
## da frente, rolar ou erguer o escudo) e estoura no primeiro corpo ou parede (ShotContact); acerta
## pelo grupo world_impact como a flecha do goblin (CreatureArrow). E o brilho da cura, na maga e em
## quem ela cura.
##
## No padrão da bola de fogo do herói (Fireball), em fogo arcano: um miolo branco num fogo roído que
## roda, a gota comprida que corre para trás e chicoteia (arcane_comet.gdshader), os anéis do ar
## rasgado, dois fios de brasas que se enrolam e a luz que corre pelo chão; no fim, o ArcaneBurst.
## Antes era uma esfera branca lisa que abria dois discos (o dono, 31/12: "está faltando efeito de
## explosão, impacto, no projétil"). Números do Claude.

const SPEED: float = 13.0
const HIT_RADIUS: float = 0.9
## O tamanho dele pela força do golpe, em partes da flecha comum: do orbe do leque ao do cajado.
const SHARES: Vector2 = Vector2(0.45, 0.7)
const SIZES: Vector2 = Vector2(0.84, 1.1)
## A luz que ele joga no chão e em quem chega perto, e o clarão em volta.
const LIGHT: float = 4.2
const LIGHT_REACH: float = 6.5
const FLARE_METRES: float = 1.4
const FLARE_RAYS: float = 0.5
const FLARE_TURN: float = 5.0
## O fogo em volta do miolo (o lado do cartão) e a gota: raio e comprimento, que cresce com o voo.
const FIRE_METRES: float = 0.74
const DROP: Vector2 = Vector2(0.25, 2.1)
## Os fios de brasas que se enrolam atrás.
const TRAIL_GRAINS: int = 46
const TRAIL_SECONDS: float = 0.65
const TRAIL_METRES: float = 0.085
const TRAIL_RING: float = 0.3
const TRAIL_SPIN: float = 17.0
## Os anéis que ele deixa no ar: um a cada WAKE.y / WAKE.x segundos.
const WAKE: Vector2 = Vector2(7.0, 0.42)
const WAKE_METRES: float = 0.62
const BURST_SOUND: AudioStream = preload("res://art/audio/arcane_burst.tres")
const MEND_SOUND: AudioStream = preload("res://art/audio/arcane_bind.wav")
const MEND_PITCH: float = 1.35
const FLIGHT_SOUND: AudioStream = preload("res://art/audio/arcane_flight.wav")
const FLIGHT_CHANNEL: StringName = &"arcane_flight"
const FLIGHT_BUDGET_GAP: float = 0.08
const FLIGHT_DB: float = -8.0
const FLIGHT_UNIT_SIZE: float = 4.0
const FLIGHT_MAX_DISTANCE: float = 28.0
## O som do estouro, acima do de um golpe com essa força: a -16 dB ele quase não se ouvia.
const BURST_BOOST_DB: float = 12.0
## As faíscas onde ele bate.
const BURST_SIZE: float = 1.3
const ORB_RADIUS: float = 0.13
const FIRE_SHADER: Shader = preload("res://art/shaders/fireball_orb.gdshader")
const DROP_SHADER: Shader = preload("res://art/shaders/arcane_comet.gdshader")
const WAKE_SHADER: Shader = preload("res://art/shaders/fireball_wind.gdshader")
## Preso pelo orbe da fuga, o herói anda a esta parte da velocidade dele.
const BOUND_SHARE: float = 0.55
const HAND_HEIGHT: float = 1.35
const CHEST_HEIGHT: float = 1.0
const COLOR: Color = Color(0.35, 0.62, 1.0)
const MEND_COLOR: Color = Color(0.4, 1.0, 0.7)
const GLOW: float = 4.0
const MEND_LIGHT: float = 2.5
const MEND_REACH: float = 4.0
## The motes that rise round whoever is mended: the light alone did not show in a lit hall.
const MOTES: int = 36
const MOTE_SIZE: float = 0.07
const MOTE_SECONDS: float = 0.9
const MOTE_RING: float = 0.65
const MOTE_RISE: Vector2 = Vector2(1.4, 2.4)

static var _mote: SphereMesh
static var _orb: QuadMesh
static var _core: SphereMesh
static var _drop: CylinderMesh
static var _ring: QuadMesh

var caster: Node3D
var energy: float = 0.0
var target: Vector3
var size: float = 1.0
## Pegando no herói, prende os pés dele por isto (s): o orbe de quem foge dele (ArmorShotArts).
var binds: float = 0.0

var _from_keep: bool = false
var _hero: PlayerCombat
var _flare: MeshInstance3D = ShotBloom.flare(COLOR, FLARE_METRES, FLARE_RAYS)
## Virado para onde ele vai: a gota, os anéis e os fios saem daqui.
var _nose: Node3D = Node3D.new()
var _tail: MeshInstance3D
var _winder: Node3D = Node3D.new()
## A estrela deste já está no mundo, no corpo.
var _has_opened: bool = false
var _seconds: float = 0.0
var _flown: float = 0.0
var _flight: AudioStreamPlayer3D


## at: para onde; vazio, o peito do herói.
## from: de onde sai; vazio, da altura da mão.
static func loose(
	from_caster: Creature,
	blow_energy: float,
	at: Vector3 = Vector3.INF,
	from: Vector3 = Vector3.INF
) -> ArmorSpells:
	var thrown: ArmorSpells = ArmorSpells.new()

	thrown.caster = from_caster
	thrown._from_keep = KeepSounds.serves(from_caster)
	thrown.energy = blow_energy
	thrown.size = clampf(
		remap(blow_energy / CreatureArcher.ARROW_ENERGY, SHARES.x, SHARES.y, SIZES.x, SIZES.y),
		SIZES.x,
		SIZES.y
	)
	thrown.target = (
		at if at.is_finite() else from_caster.prey.global_position + Vector3.UP * CHEST_HEIGHT
	)
	CreatureArcher.let_fly(
		thrown,
		from_caster,
		(
			from
			if from.is_finite()
			else (
				from_caster.global_position
				+ Vector3.UP * HAND_HEIGHT
				+ from_caster.global_basis.z * 0.7
			)
		)
	)

	return thrown


## O brilho da cura em volta de quem conjura ou recebe, por seconds.
static func glow_on(creature: Creature, seconds: float) -> void:
	var light: OmniLight3D = OmniLight3D.new()
	var fade: Tween

	light.light_color = MEND_COLOR
	light.omni_range = MEND_REACH
	light.light_energy = 0.0
	light.position = Vector3.UP * HAND_HEIGHT
	creature.add_child(light)
	fade = light.create_tween()
	fade.tween_property(light, "light_energy", MEND_LIGHT, seconds * 0.7)
	fade.tween_property(light, "light_energy", 0.0, seconds * 0.3)
	fade.tween_callback(light.queue_free)
	_raise_motes(creature, seconds)

	if creature.is_inside_tree():
		var spot: Vector3 = creature.global_position + Vector3.UP * HAND_HEIGHT
		var sound := KeepSounds.pick(creature, "mend", MEND_SOUND)
		Destruction.play_sound_at(sound, spot, 30.0, creature).pitch_scale = MEND_PITCH


static func _raise_motes(creature: Creature, seconds: float) -> void:
	var motes: CPUParticles3D = CPUParticles3D.new()
	var shrink: Curve = Curve.new()

	if _mote == null:
		var look: StandardMaterial3D = StandardMaterial3D.new()

		look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		look.albedo_color = MEND_COLOR * GLOW
		_mote = SphereMesh.new()
		_mote.radius = MOTE_SIZE * 0.5
		_mote.height = MOTE_SIZE
		_mote.radial_segments = 6
		_mote.rings = 3
		_mote.material = look

	shrink.add_point(Vector2(0.0, 1.0))
	shrink.add_point(Vector2(1.0, 0.0))
	motes.mesh = _mote
	motes.amount = MOTES
	motes.lifetime = MOTE_SECONDS
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	motes.emission_ring_axis = Vector3.UP
	motes.emission_ring_radius = MOTE_RING
	motes.emission_ring_inner_radius = MOTE_RING * 0.7
	motes.emission_ring_height = 0.2
	motes.direction = Vector3.UP
	motes.spread = 6.0
	motes.gravity = Vector3.ZERO
	motes.initial_velocity_min = MOTE_RISE.x
	motes.initial_velocity_max = MOTE_RISE.y
	motes.scale_amount_curve = shrink
	motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	creature.add_child(motes)

	var end: Tween = motes.create_tween()

	end.tween_interval(seconds)
	end.tween_callback(motes.set_emitting.bind(false))
	end.tween_interval(MOTE_SECONDS)
	end.tween_callback(motes.queue_free)


## Desenha tudo o que ele usa uma vez, na carga da fase.
static func warm(host: Node3D) -> void:
	var sample: Node3D = Node3D.new()

	for mesh: Mesh in [orb(), _heart(), _drop_mesh(), _ring_mesh()]:
		sample.add_child(_part(mesh, 1.0))

	sample.add_child(ArcaneBurst.sample())
	sample.add_child(ArcaneSnare.sample())
	EffectPrewarm.keep(sample, host)


func _ready() -> void:
	var way: Vector3 = target - global_position

	add_child(_part(_heart(), size))
	add_child(_part(orb(), size))
	_light_up()
	add_child(_nose)

	if way.length() > 0.1 and absf(way.normalized().y) < 0.99:
		_nose.look_at(global_position + way, Vector3.UP)

	_tail = _part(_drop_mesh(), 1.0)
	_tail.set_instance_shader_parameter(&"seed", randf())
	# O cilindro fica de pé: a boca dele vai para a frente.
	_tail.rotation.x = -PI * 0.5
	_nose.add_child(_tail)
	_nose.add_child(_wake())
	_nose.add_child(_winder)
	_stretch(0.0)
	_start_flight()
	_hero = ShotContact.hero_in(get_tree())


func _start_flight() -> void:
	if not VoiceBudget.claim(FLIGHT_CHANNEL, FLIGHT_BUDGET_GAP):
		return

	_flight = AudioStreamPlayer3D.new()
	_flight.name = &"FlightSound"
	_flight.stream = preload("res://art/audio/keep/orb.tres") if _from_keep else FLIGHT_SOUND
	_flight.bus = Destruction.SOUND_BUS
	_flight.volume_db = FLIGHT_DB
	_flight.unit_size = FLIGHT_UNIT_SIZE
	_flight.max_distance = FLIGHT_MAX_DISTANCE
	_flight.autoplay = true
	add_child(_flight)


func _stop_flight() -> void:
	if is_instance_valid(_flight):
		_flight.stop()
		_flight.queue_free()
		_flight = null


func _process(delta: float) -> void:
	_seconds += delta
	_winder.rotate_object_local(Vector3.BACK, TRAIL_SPIN * delta)
	_flare.scale = Vector3.ONE * FLARE_METRES * size * (1.0 + 0.14 * sin(_seconds * 31.0))
	_flare.set_instance_shader_parameter(&"turn", _seconds * FLARE_TURN)


## A gota cresce com o caminho andado: ao sair do cajado, não passa para trás dele.
func _stretch(flown: float) -> void:
	var wide: float = DROP.x * size
	var long: float = clampf(flown, wide, DROP.y * size)

	_flown = flown
	_tail.scale = Vector3(wide, long, wide)
	_tail.position = Vector3.BACK * (long * 0.5 - wide * 0.8)


func _light_up() -> void:
	var light: OmniLight3D = OmniLight3D.new()

	light.light_color = COLOR
	light.light_energy = LIGHT * size
	light.omni_range = LIGHT_REACH
	light.shadow_enabled = false
	add_child(light)
	add_child(_flare)

	for side: float in [-1.0, 1.0]:
		var trail: CPUParticles3D = ShotBloom.motes(
			COLOR, TRAIL_GRAINS, TRAIL_SECONDS, TRAIL_METRES
		)

		trail.one_shot = false
		trail.explosiveness = 0.0
		trail.position = Vector3.RIGHT * TRAIL_RING * side * size
		trail.spread = 180.0
		trail.initial_velocity_min = 0.1
		trail.initial_velocity_max = 0.6
		trail.gravity = Vector3.UP * 0.5
		_winder.add_child(trail)


## Os anéis do ar que ele rasga, de frente para o voo: nascem nele, ficam e abrem.
func _wake() -> CPUParticles3D:
	var wake: CPUParticles3D = HitSparks._emitter(roundi(WAKE.x), WAKE.y, _ring_mesh().material)

	wake.mesh = _ring_mesh()
	wake.one_shot = false
	wake.explosiveness = 0.0
	wake.gravity = Vector3.ZERO
	wake.initial_velocity_min = 0.0
	wake.initial_velocity_max = 0.0
	wake.scale_amount_min = WAKE_METRES * size
	wake.scale_amount_max = WAKE_METRES * size * 1.25

	return wake


static func _part(mesh: Mesh, scaled: float) -> MeshInstance3D:
	var part: MeshInstance3D = MeshInstance3D.new()

	part.mesh = mesh
	part.scale = Vector3.ONE * scaled
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.extra_cull_margin = 0.5

	return part


## O fogo dele, um cartão virado para a câmera, um só para todos: é também o que se junta no cajado
## antes de sair (ShotCharge).
static func orb() -> QuadMesh:
	if _orb == null:
		_orb = QuadMesh.new()
		_orb.size = Vector2.ONE * FIRE_METRES
		_orb.material = _fire(
			FIRE_SHADER,
			{
				&"fire_ramp": ArcaneBurst.RAMP,
				&"noise_texture": ArcaneBurst.NOISE,
				&"fire_energy": 2.3,
				&"rim_heat": 0.32,
				&"raggedness": 0.75,
				&"flow_speed": 1.5,
				&"fire_bands": 5.0,
			}
		)

	return _orb


static func _heart() -> SphereMesh:
	if _core == null:
		var look: StandardMaterial3D = StandardMaterial3D.new()

		look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		look.albedo_color = COLOR.lerp(Color.WHITE, 0.55) * GLOW
		_core = SphereMesh.new()
		_core.radius = ORB_RADIUS
		_core.height = ORB_RADIUS * 2.0
		_core.radial_segments = 12
		_core.rings = 6
		_core.material = look

	return _core


static func _drop_mesh() -> CylinderMesh:
	if _drop == null:
		_drop = CylinderMesh.new()
		_drop.top_radius = 1.0
		_drop.bottom_radius = 1.0
		_drop.height = 1.0
		_drop.radial_segments = 16
		_drop.rings = 14
		_drop.cap_top = false
		_drop.cap_bottom = false
		_drop.material = _fire(
			DROP_SHADER, {&"fire_ramp": ArcaneBurst.RAMP, &"noise_texture": ArcaneBurst.NOISE}
		)

	return _drop


static func _ring_mesh() -> QuadMesh:
	if _ring == null:
		_ring = QuadMesh.new()
		_ring.material = _fire(
			WAKE_SHADER,
			{
				&"wind_color": Color(0.35, 0.62, 1.0),
				&"brightness": 0.8,
				&"start_scale": 0.7,
				&"end_scale": 2.0,
				&"near_fade": Vector2(1.2, 2.6),
			}
		)

	return _ring


static func _fire(shader: Shader, values: Dictionary) -> ShaderMaterial:
	var look: ShaderMaterial = ShaderMaterial.new()

	look.shader = shader

	for called: StringName in values:
		look.set_shader_parameter(called, values[called])

	return look


func _physics_process(delta: float) -> void:
	var to_target: Vector3 = target - global_position
	var way: Vector3 = to_target.normalized()
	var step: Vector3 = to_target.limit_length(SPEED * delta)
	var wall: Dictionary = get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(
			global_position, global_position + step, Destruction.WORLD_LAYER
		)
	)
	var at: Vector3 = ShotContact.entry(
		_hero if is_instance_valid(_hero) else null,
		global_position,
		global_position + step if wall.is_empty() else wall["position"]
	)

	if at.is_finite():
		_land(ShotContact.blow_at(_hero, at, way, HIT_RADIUS, energy), at)

		return

	if not wall.is_empty():
		_burst(wall["position"], way, wall["normal"])

		return

	global_position += step
	_stretch(_flown + step.length())

	if to_target.length() <= SPEED * delta:
		_land(Impact.new(target, way, HIT_RADIUS, energy), target)


func _land(impact: Impact, at: Vector3) -> void:
	if is_instance_valid(caster):
		if is_instance_valid(_hero):
			_has_opened = (
				ShotContact.strike(_hero, impact, caster, at, COLOR, ShotBloom.Kind.ARCANE)
				== PlayerCombat.Answer.HURT
			)
		else:
			Destruction.strike(impact, caster)

	if _has_opened and binds > 0.0:
		_bind()

	_burst(at, impact.direction)


## Só quem se feriu fica preso: o escudo e a esquiva valem contra ele como contra qualquer orbe.
func _bind() -> void:
	var walker: PlayerController = _hero.get_parent() as PlayerController

	if walker == null:
		return

	walker.slow(BOUND_SHARE, binds)
	ArcaneSnare.bind(walker, binds, KeepSounds.bank("bind") if _from_keep else ArcaneSnare.SOUND)


## Estoura em at; stone, para fora da pedra em que bateu, ou nada: um corpo, ou o ar.
func _burst(at: Vector3, way: Vector3, stone: Vector3 = Vector3.ZERO) -> void:
	HitSparks.burst(get_parent(), at, way, true, BURST_SIZE).tint(COLOR)

	# No corpo, a estrela já abriu (ShotContact.strike).
	if not _has_opened:
		ShotContact.bloom(get_parent(), at, way, COLOR, size, ShotBloom.Kind.ARCANE)

	ArcaneBurst.open(get_parent(), at, way, stone, size)
	Destruction.boost(
		Destruction.play_sound_at(
			KeepSounds.bank("burst_magic") if _from_keep else BURST_SOUND, at, energy, self
		),
		BURST_BOOST_DB * size
	)
	_stop_flight()
	queue_free()
