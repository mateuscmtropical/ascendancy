class_name WagonWheel
extends Node3D
## Uma roda da carroça roubada (RoadGetaway): gira com o chão, apanha de golpe, flecha e magia como
## o resto do mundo, bambeia mais a cada golpe e, no fim, salta do eixo e tomba na beira da estrada.
## Números do Claude, dono não escolheu.

signal struck
signal broke(wheel: WagonWheel)

const RADIUS: float = 0.62
const HEALTH: float = 60.0
## Quanto uma roda quase solta bambeia no eixo (radianos).
const WOBBLE: float = 0.2
const FLIGHT_SECONDS: float = 0.75
const FLIGHT: Vector3 = Vector3(2.4, 0.0, -1.0)
const LIES_AT: float = 0.09

var health: float = HEALTH

var _turned: float = 0.0
var _rim: Node3D = RoadGoods.piece("wheel")


func _ready() -> void:
	add_child(_rim)
	add_to_group(Destruction.WORLD_IMPACT_GROUP)


func is_broken() -> bool:
	return health <= 0.0


## Rola `metres` para a frente.
func roll(metres: float) -> void:
	if is_broken():
		return

	_turned = fposmod(_turned + metres / RADIUS, TAU)
	_rim.rotation = Vector3(_turned, sin(_turned) * WOBBLE * (1.0 - health / HEALTH), 0.0)


func take_world_impact(impact: Impact, context: Node3D) -> void:
	var toward: Vector3 = impact.nearest_point_to(global_position) - global_position
	var point: Vector3 = global_position + toward.limit_length(RADIUS)
	var energy: float = impact.energy_at(point)

	if is_broken() or energy <= 0.0 or BlowAuthor.of(context) is Creature:
		return

	health -= CreatureBlows.damage_of(impact, energy, context)
	BlowContact.touch(get_parent(), impact, context, point, BlowSounds.Matter.STEEL, is_broken())
	Destruction.play_sound_at(
		Destruction.BREAK_WOOD if is_broken() else Destruction.HIT_WOOD, point, impact.energy, self
	)
	struck.emit()

	if is_broken():
		remove_from_group(Destruction.WORLD_IMPACT_GROUP)
		broke.emit(self)


## Salta do eixo para o lado de fora e cai deitada em `floor_height`.
func fly_off(world: Node3D, ground: RoadGround) -> void:
	var out: Vector3 = Vector3(FLIGHT.x * signf(position.x), 0.0, FLIGHT.z)
	var landing: Vector3 = get_parent_node_3d().global_transform * (position + out)
	var from: Vector3 = global_position
	var flight: Tween

	reparent(world)
	landing.y = ground.at(Vector2(landing.x, landing.z)).y + LIES_AT
	flight = create_tween().set_parallel()
	flight.tween_method(
		func(share: float) -> void:
			global_position = (
				from.lerp(landing, share) + Vector3.UP * sin(share * PI) * RADIUS * 1.6
			),
		0.0,
		1.0,
		FLIGHT_SECONDS
	)
	flight.tween_property(self, "rotation:z", PI * 0.5 - 0.06, FLIGHT_SECONDS).set_trans(
		Tween.TRANS_QUAD
	)
