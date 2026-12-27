class_name ArmorSpells
extends Node3D
## O orbe da armadura maga: lento e aceso, voa reto até onde o herói estava ao soltar (dá para sair
## da frente, rolar ou erguer o escudo) e estoura no primeiro corpo ou parede (ShotContact); acerta
## pelo grupo world_impact como a flecha do goblin (CreatureArrow). E o brilho da cura, na maga e em
## quem ela cura.

const SPEED: float = 13.0
const HIT_RADIUS: float = 0.9
## O rastro do orbe: a cor dele, fraca.
const STREAK: Color = Color(0.3, 0.62, 1.0, 0.45)
const BURST_SOUND: AudioStream = preload("res://art/audio/fireball_burst_small.tres")
## O estouro de luz do orbe, onde ele bate.
const BURST_SIZE: float = 1.3
const ORB_RADIUS: float = 0.17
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
static var _orb: SphereMesh

var caster: Node3D
var energy: float = 0.0
var target: Vector3

var _hero: PlayerCombat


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
	thrown.energy = blow_energy
	thrown.target = (
		at if at.is_finite() else from_caster.prey.global_position + Vector3.UP * CHEST_HEIGHT
	)
	thrown.position = (
		from
		if from.is_finite()
		else (
			from_caster.global_position
			+ Vector3.UP * HAND_HEIGHT
			+ from_caster.global_basis.z * 0.7
		)
	)
	from_caster.get_parent().add_child(thrown)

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


func _ready() -> void:
	var shown: MeshInstance3D = MeshInstance3D.new()

	shown.mesh = orb()
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shown)
	add_child(ShotStreak.new(STREAK, ORB_RADIUS * 0.45))
	_hero = ShotContact.hero_in(get_tree())


## A malha do orbe, uma para todos.
static func orb() -> SphereMesh:
	if _orb == null:
		var look: StandardMaterial3D = StandardMaterial3D.new()

		look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		look.albedo_color = COLOR * GLOW
		_orb = SphereMesh.new()
		_orb.radius = ORB_RADIUS
		_orb.height = ORB_RADIUS * 2.0
		_orb.radial_segments = 12
		_orb.rings = 6
		_orb.material = look

	return _orb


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
		_hero, global_position, global_position + step if wall.is_empty() else wall["position"]
	)

	if at.is_finite():
		_land(ShotContact.blow_at(_hero, at, way, HIT_RADIUS, energy), at)

		return

	if not wall.is_empty():
		_burst(wall["position"], way)

		return

	global_position += step

	if to_target.length() <= SPEED * delta:
		_land(Impact.new(target, way, HIT_RADIUS, energy), target)


func _land(impact: Impact, at: Vector3) -> void:
	if is_instance_valid(caster):
		if _hero != null:
			ShotContact.strike(_hero, impact, caster, at, COLOR)
		else:
			Destruction.strike(impact, caster)

	_burst(at, impact.direction)


func _burst(at: Vector3, way: Vector3) -> void:
	HitSparks.burst(get_parent(), at, way, true, BURST_SIZE).tint(COLOR)
	ShotContact.glow(get_parent(), at, COLOR)
	Destruction.play_sound_at(BURST_SOUND, at, energy, self)
	queue_free()
