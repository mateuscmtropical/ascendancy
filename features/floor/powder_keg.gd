class_name PowderKeg
extends Node3D
## Um barril de pólvora dos goblins. Parado, acende quando apanha. Aceso, chia até estourar.
## Só o barril do lugar mostra o anel. O estouro fere quem estiver perto, seja herói, goblin ou
## chefe. Golpe do herói num barril aceso o manda de volta no rumo do golpe: é o contra-ataque do
## capataz (Boss, mini_south), que os joga. Números do Claude.

enum State { STANDING, HELD, FLYING, LIT, GONE }

const FIREBALL: PackedScene = preload("res://features/combat/fireball.tscn")
const HISS: AudioStream = preload("res://art/audio/fireball_charge.wav")
const RADIUS: float = 3.4
## O dano no meio do estouro, para o herói e para os bichos.
const ENERGY: float = 62.0
const BURN_ENERGY: float = 700.0
const FUSE_SECONDS: float = 1.1
## Um barril que outro estouro acende dura menos: a fileira estoura em sequência.
const CHAIN_FUSE_SECONDS: float = 0.35
const FLIGHT_SECONDS: float = 0.8
const FLIGHT_HEIGHT: float = 2.6
const RETURN_SECONDS: float = 0.55
const RETURN_METERS: float = 9.0
const RETURN_HEIGHT: float = 1.6
## Golpe mais fraco que isto não acende nem devolve.
const LEAST_ENERGY: float = 8.0
const HIT_REACH: float = 1.5
const MIDDLE: Vector3 = Vector3(0.0, 0.4, 0.0)
const SPARK_COLOR: Color = Color(1.0, 0.7, 0.25)
const REGROW_SCALE: float = 0.01

var state: State = State.STANDING
## (x, z) -> altura do chão; sem ele, o chão de onde ele está.
var ground: Callable
## O barril do lugar volta com o "Restore world"; o jogado pelo chefe some de vez.
var is_thrown: bool = false

var _look: MeshInstance3D = MeshInstance3D.new()
var _spark: OmniLight3D = OmniLight3D.new()
var _hiss: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
var _solid: StaticBody3D
var _ring: WarnRing
var _clock: float = 0.0
var _fuse: float = FUSE_SECONDS
var _from: Vector3
var _to: Vector3
var _flight: Vector2
var _is_returned: bool = false


static func make(kit: DungeonKit, thrown: bool = false) -> PowderKeg:
	var keg: PowderKeg = PowderKeg.new()

	keg.name = "PowderKeg"
	keg.is_thrown = thrown
	keg._look.mesh = kit.mesh_of("keg")
	keg.add_child(keg._look)

	if not thrown:
		keg._solid = StaticBody3D.new()
		DungeonGate.add_solids(keg._solid, kit.shapes_of("keg"))
		keg.add_child(keg._solid)
		keg.add_to_group(Destruction.RESTORABLE_GROUP)

	return keg


func _ready() -> void:
	_spark.light_color = SPARK_COLOR
	_spark.omni_range = 5.0
	_spark.position = Vector3(0.2, 0.9, 0.0)
	_spark.visible = false
	add_child(_spark)
	_hiss.stream = HISS
	_hiss.bus = Destruction.SOUND_BUS
	_hiss.unit_size = 8.0
	_hiss.volume_db = -6.0
	add_child(_hiss)
	add_to_group(Destruction.WORLD_IMPACT_GROUP)


func _physics_process(delta: float) -> void:
	if state in [State.STANDING, State.HELD, State.GONE]:
		return

	_clock += delta
	_spark.light_energy = 2.0 + 1.6 * sin(_clock * 41.0) + 0.8 * sin(_clock * 67.0)

	if state == State.FLYING:
		_fly()
	elif _clock >= _fuse:
		burst()


## Na mão do chefe: aceso e à mostra, sem contar tempo.
func hold() -> void:
	state = State.HELD
	_spark.visible = true
	_spark.light_energy = 3.0
	_hiss.play()


## Voa até target e só então o pavio conta.
func throw_to(target: Vector3) -> void:
	_launch(target, Vector2(FLIGHT_SECONDS, FLIGHT_HEIGHT))


func light(fuse: float = FUSE_SECONDS) -> void:
	if state == State.LIT and _fuse - _clock <= fuse:
		return

	state = State.LIT
	_clock = 0.0
	_fuse = fuse
	_spark.visible = true
	_warn(fuse)

	if not _hiss.playing:
		_hiss.play()


func burst() -> void:
	var where: Vector3 = global_position + MIDDLE
	var fire: Fireball = FIREBALL.instantiate()

	if state == State.GONE:
		return

	state = State.GONE
	_hiss.stop()
	_spark.visible = false
	_look.visible = false
	_set_solid(false)
	get_parent().add_child(fire)
	# Só a imagem e o som da bola de fogo: o estrago é o deste barril.
	fire.energy = BURN_ENERGY
	fire.show_burst(where, RADIUS)
	Destruction.strike(Impact.new(where, Vector3.UP, RADIUS, ENERGY), self)
	Destruction.shake_cameras(where, ENERGY * 6.0, self)
	get_tree().call_group(FallingLoad.GROUP, &"feel_slam", where, RADIUS)

	if is_thrown:
		queue_free()


func restore() -> void:
	state = State.STANDING
	_clock = 0.0
	_look.visible = true
	_spark.visible = false
	_hiss.stop()
	_set_solid(true)


func take_world_impact(impact: Impact, context: Node3D) -> void:
	var middle: Vector3 = global_position + MIDDLE
	var is_hero: bool = BlowAuthor.of(context) is PlayerController

	if state in [State.GONE, State.HELD] or context == self:
		return

	if impact.nearest_point_to(middle).distance_to(middle) > impact.radius + HIT_REACH * 0.4:
		return

	if impact.energy < LEAST_ENERGY:
		return

	if is_hero and state in [State.LIT, State.FLYING] and not _is_returned:
		_send_back(impact.direction)
	elif state == State.STANDING:
		light(FUSE_SECONDS if is_hero else CHAIN_FUSE_SECONDS)
	elif context is PowderKeg:
		light(CHAIN_FUSE_SECONDS)


func _send_back(way: Vector3) -> void:
	var flat: Vector3 = Vector3(way.x, 0.0, way.z).normalized()
	var target: Vector3 = global_position + flat * RETURN_METERS
	var boss: Boss = _boss_near(target)

	_is_returned = true
	HitSparks.burst(get_parent(), global_position + MIDDLE, flat, true)
	_launch(
		boss.global_position if boss != null else target, Vector2(RETURN_SECONDS, RETURN_HEIGHT)
	)


## O chefe que está mais ou menos naquele rumo: a devolução procura ele, como a trava de mira.
func _boss_near(target: Vector3) -> Boss:
	for one in get_tree().get_nodes_in_group(Destruction.WORLD_IMPACT_GROUP):
		var boss: Boss = one as Boss

		if boss != null and boss.is_fighting():
			var way: Vector3 = target - global_position
			var toward: Vector3 = (boss.global_position - global_position) * Vector3(1, 0, 1)

			if way.angle_to(toward) < deg_to_rad(40.0) and toward.length() < RETURN_METERS * 1.8:
				return boss

	return null


func _launch(target: Vector3, flight: Vector2) -> void:
	state = State.FLYING
	_clock = 0.0
	_flight = flight
	_from = global_position
	_to = Vector3(target.x, _ground_at(target), target.z)
	_spark.visible = true
	_set_solid(false)

	if is_instance_valid(_ring):
		_ring.queue_free()

	_warn(flight.x + (0.0 if _is_returned else FUSE_SECONDS), _to)

	if not _hiss.playing:
		_hiss.play()


func _fly() -> void:
	var share: float = minf(_clock / _flight.x, 1.0)

	global_position = _from.lerp(_to, share) + Vector3.UP * sin(share * PI) * _flight.y
	_look.rotation = Vector3(share * TAU, 0.0, share * PI) if share < 1.0 else Vector3.ZERO

	if share < 1.0:
		return

	if _is_returned:
		burst()

		return

	state = State.LIT
	_clock = 0.0
	_fuse = FUSE_SECONDS


func _warn(seconds: float, spot: Vector3 = Vector3.INF) -> void:
	var where: Vector3 = global_position if spot == Vector3.INF else spot

	if is_thrown:
		return

	if is_instance_valid(_ring) and spot == Vector3.INF:
		_ring.queue_free()

	where.y = _ground_at(where)
	_ring = WarnRing.lay(get_parent(), where, RADIUS, seconds)


func _ground_at(spot: Vector3) -> float:
	var height: float = ground.call(spot.x, spot.z) if ground.is_valid() else spot.y

	return spot.y if is_nan(height) else height


func _set_solid(is_solid: bool) -> void:
	if _solid == null:
		return

	for shape: Node in _solid.get_children():
		if shape is CollisionShape3D:
			(shape as CollisionShape3D).set_deferred(&"disabled", not is_solid)

	_solid.collision_layer = Destruction.WORLD_LAYER if is_solid else 0
