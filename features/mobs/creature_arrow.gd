class_name CreatureArrow
extends Node3D
## Flecha do goblin arqueiro: voa reto até onde o alvo estava ao soltar (dá para sair da frente,
## rolar ou erguer o escudo) e acerta pelo grupo world_impact, com o arqueiro como autor, só quem
## ela toca no caminho (ShotContact). No corpo ela para com a ponta dentro e fica um instante; no
## escudo volta girando e cai; passou, segue, perde altura e finca no chão ou na parede. O caco de
## gelo (shape) se parte onde bate.

const TUNING: ImpactTuning = preload("res://features/combat/impact_tuning.tres")
const SPEED: float = 28.0
## O quanto o golpe no corpo alcança em volta (barril, madeira), e o de quem errou.
const HIT_RADIUS: float = 0.9
const MISS_RADIUS: float = 0.25
## Maior que a da mão (ArcheryKit), para se ver chegar.
const SIZE: float = 1.6
const HALF: float = ArcheryKit.ARROW_LENGTH * SIZE * 0.5
## O risco no ar atrás da flecha e do caco.
const STREAK: Color = Color(1.0, 0.88, 0.66, 0.34)
const STREAK_WIDTH: float = 0.045
const FLIGHT_SECONDS: float = 4.0
## Quanto a ponta entra no chão ou na parede.
const SUNK: float = 0.14
const FADE_SECONDS: float = 0.25
## O salto para cima e o giro (rad/s) da flecha que volta do escudo.
const BOUNCE_LIFT: float = 2.6
const BOUNCE_SPIN: float = 15.0
const SMASH_SIZE: float = 0.7
const DUST_SIZE: float = 0.75
const ICE: Color = Color(0.62, 0.86, 1.0)
const ICE_BREAK_SOUND: AudioStream = preload("res://art/audio/frost_break.tres")
## Flechas fincadas no herói ao mesmo tempo; na seguinte cai a mais velha.
const MOST_IN_BODY: int = 4
const IN_BODY_GROUP: StringName = &"arrows_in_body"

var shooter: Node3D
var from_keep: bool = false
var energy: float = 0.0
var target: Vector3
## O que voa; sem nada, a flecha.
var shape: Mesh
## A cor do que ela abre no corpo (o virote da armadura viva é frio, SoulBolt).
var tint: Color = ShotContact.HOT

var _hero: PlayerCombat
var _streak: ShotStreak = ShotStreak.new(STREAK, STREAK_WIDTH)
var _velocity: Vector3
## Já não acerta ninguém: passou por quem rolava ou voltou do escudo.
var _is_spent: bool = false
var _is_falling: bool = false
var _spin: Vector3 = Vector3.ZERO
var _seconds: float = 0.0


## Solta uma flecha de from até target, ao lado do arqueiro na cena.
static func loose(
	from_shooter: Node3D, from: Vector3, to: Vector3, blow_energy: float, mesh: Mesh = null
) -> CreatureArrow:
	var arrow: CreatureArrow = CreatureArrow.new()

	arrow.shooter = from_shooter
	arrow.from_keep = KeepSounds.serves(from_shooter)
	arrow.energy = blow_energy
	arrow.shape = mesh
	arrow.target = to
	CreatureArcher.let_fly(arrow, from_shooter, from)

	return arrow


## Troca o risco no ar por outro.
func streak_with(streak: ShotStreak) -> void:
	_streak.queue_free()
	_streak = streak
	add_child(streak)


func _ready() -> void:
	var shaft: MeshInstance3D = MeshInstance3D.new()
	var way: Vector3 = target - global_position

	if shape == null:
		shaft.mesh = ArcheryKit.arrow()
		shaft.scale = Vector3.ONE * SIZE
	else:
		# O caco aponta para +Y; o voo é para +Z.
		shaft.mesh = shape
		shaft.rotation.x = PI * 0.5

	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shaft)
	add_child(_streak)

	if way.length() > 0.1 and absf(way.normalized().y) < 0.99:
		look_at(target, Vector3.UP, true)

	_velocity = (
		(global_position.direction_to(target) if way.length_squared() > 0.0001 else global_basis.z)
		* SPEED
	)
	_hero = ShotContact.hero_in(get_tree())


func _physics_process(delta: float) -> void:
	var from: Vector3 = global_position
	var way: Vector3
	var tip: Vector3
	var wall: Dictionary
	var at: Vector3

	# O herói pode sair da cena com o tiro no ar.
	if not is_instance_valid(_hero):
		_hero = null

	_seconds += delta

	if _is_falling:
		_velocity += Vector3.DOWN * TUNING.shot_fall * delta

	way = _velocity.normalized()
	tip = from + _velocity * delta + way * (0.0 if _is_spinning() else HALF)
	wall = _wall_between(from, tip)

	if not _is_spent:
		at = ShotContact.entry(_hero, from, tip if wall.is_empty() else wall["position"])

		if at.is_finite() and _meets_hero(at, way):
			return

	if not wall.is_empty():
		_land(wall["position"], wall["normal"], way)

		return

	global_position = from + _velocity * delta
	_is_falling = _is_falling or (target - global_position).dot(way) <= 0.0
	_turn(way, delta)

	if _seconds > FLIGHT_SECONDS:
		queue_free()


func _is_spinning() -> bool:
	return not _spin.is_zero_approx()


func _turn(way: Vector3, delta: float) -> void:
	if _is_spinning():
		global_basis = Basis(_spin.normalized(), _spin.length() * delta) * global_basis
	elif absf(way.y) < 0.99:
		look_at(global_position + way, Vector3.UP, true)


func _wall_between(from: Vector3, to: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(from, to, Destruction.WORLD_LAYER)
	)


## Bateu no herói em at. Falso: passou por ele (rolando, na cidade) e segue.
func _meets_hero(at: Vector3, way: Vector3) -> bool:
	var impact: Impact = ShotContact.blow_at(_hero, at, way, HIT_RADIUS, energy)
	var answer: PlayerCombat.Answer

	_is_spent = true
	answer = ShotContact.strike(_hero, impact, _author(), at, tint if shape == null else ICE)

	if answer in [PlayerCombat.Answer.NONE, PlayerCombat.Answer.DODGED]:
		_is_falling = true

		return false

	if shape != null:
		_smash(at, way)
	elif answer == PlayerCombat.Answer.HURT:
		_stand_in_body(at, way)
	else:
		_spring_back(way, answer == PlayerCombat.Answer.DEFLECTED)

	return true


## Quem leva a culpa; o arqueiro pode ter morrido com a flecha no ar.
func _author() -> Node3D:
	return shooter if is_instance_valid(shooter) else self


## Presa no osso mais perto, para ir com o corpo no tranco.
func _stand_in_body(at: Vector3, way: Vector3) -> void:
	var skeleton: Skeleton3D = _hero.model.skeleton()
	var bone: int = ShotContact.bone_near(skeleton, at) if skeleton != null else -1
	var holder: BoneAttachment3D = BoneAttachment3D.new()
	var others: Array[Node] = get_tree().get_nodes_in_group(IN_BODY_GROUP)

	_rest()

	if bone < 0:
		global_position = at - way * HALF
		_fade_after(TUNING.shot_in_body_seconds)

		return

	if others.size() >= MOST_IN_BODY:
		others[0].queue_free()

	holder.add_to_group(IN_BODY_GROUP)
	skeleton.add_child(holder)
	holder.bone_idx = bone
	# O suporte só acha o osso no fim do quadro; a flecha entra já no lugar.
	holder.transform = skeleton.get_bone_global_pose(bone)
	global_position = (ShotContact.tip_in(holder.global_position, at, way) - way * HALF)
	reparent(holder)
	_fade_after(TUNING.shot_in_body_seconds, holder)


func _spring_back(way: Vector3, is_timely: bool) -> void:
	var speed: float = TUNING.shot_rebound_timely if is_timely else TUNING.shot_rebound
	var side: Vector3 = way.cross(Vector3.UP).normalized()
	var lean: float = randf_range(-0.35, 0.35)

	var shield: Vector3 = _hero.model.to_global(PlayerStagger.GUARD_SPARK_SPOT)

	ShotContact.bloom(
		get_parent(),
		shield,
		way,
		tint,
		ShotContact.bloom_size(TUNING.shot_bloom_shield, is_timely),
		ShotBloom.Kind.HARD
	)
	global_position = shield - way * HALF
	_velocity = (-way + side * lean).normalized() * speed + Vector3.UP * BOUNCE_LIFT
	_spin = (side + way * lean).normalized() * BOUNCE_SPIN
	_is_falling = true
	_seconds = 0.0
	_streak.queue_free()


func _land(at: Vector3, normal: Vector3, way: Vector3) -> void:
	var broken: int = 0

	if shape != null:
		_smash(at, way)
		Destruction.strike(Impact.new(at, way, MISS_RADIUS, energy), _author())

		return

	if _is_spinning():
		_lie_on(at, normal)

		return

	broken = Destruction.strike(Impact.new(at, way, MISS_RADIUS, energy), _author())
	_is_spent = true

	# O que ela partiu não a segura mais.
	if broken > 0:
		_is_falling = true
		_velocity *= 0.25

		return

	global_position = at + way * (SUNK - HALF)
	Destruction.play_sound_at(
		KeepSounds.bank("stick") if from_keep else Destruction.KNOCK_WOOD, at, energy, self
	)
	FallDust.burst(get_parent(), at, DUST_SIZE)
	_rest()
	_fade_after(TUNING.shot_in_ground_seconds)


## Deitada onde caiu.
func _lie_on(at: Vector3, normal: Vector3) -> void:
	var along: Vector3 = global_basis.z.slide(normal)

	if along.length_squared() < 0.01:
		along = normal.cross(Vector3.RIGHT)

	global_position = at + normal * 0.02

	if absf(along.normalized().dot(Vector3.UP)) < 0.99:
		look_at(global_position + along, Vector3.UP, true)

	Destruction.play_sound_at(
		KeepSounds.bank("stick") if from_keep else Destruction.KNOCK_WOOD, at, energy * 0.5, self
	)
	_rest()
	_fade_after(TUNING.shot_in_ground_seconds)


func _smash(at: Vector3, way: Vector3) -> void:
	HitSparks.burst(get_parent(), at, way, true, SMASH_SIZE).tint(ICE)

	# On the body the blow has already opened (ShotContact.strike).
	if _hero == null or _hero.answer != PlayerCombat.Answer.HURT or not _is_spent:
		ShotContact.bloom(get_parent(), at, way, ICE, SMASH_SIZE, ShotBloom.Kind.HARD)

	if is_inside_tree():
		Destruction.play_sound_at(
			KeepSounds.bank("shatter") if from_keep else ICE_BREAK_SOUND, at, energy, self
		)

	queue_free()


func _rest() -> void:
	set_physics_process(false)

	if is_instance_valid(_streak):
		_streak.queue_free()


## Encolhe e some, com o suporte que a segura.
func _fade_after(seconds: float, holder: Node = self) -> void:
	var fade: Tween = create_tween()

	fade.tween_interval(seconds)
	fade.tween_property(self, "scale", Vector3.ONE * 0.01, FADE_SECONDS)
	fade.tween_callback(holder.queue_free)
