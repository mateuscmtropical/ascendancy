class_name WheatFire
extends Node
## O trigo maduro que pega fogo: uma bola de fogo num talhão e ele arde inteiro, até as passagens de
## terra em volta (o fogo é o FireGrid de sempre; aqui se diz onde é palha). O espantalho é de palha
## também: apanhado, sai correndo em chamas atrás de quem o acendeu, sem ligar para quem olha, e
## acende o trigo por onde passa. O moleiro grita uma vez por fogo. O trigo volta com o chão, que
## sara sozinho. Referências: a grama que queima em Zelda Breath of the Wild e os espantalhos de
## Elden Ring; distâncias, tempos e dano: números do Claude.

const GROUP: StringName = &"wheat_fire"
## A tantos metros da borda do chão de cratera o fogo já não corre, para não parar numa linha reta.
const EDGE: float = 9.0
const EDGE_WOBBLE: float = 4.0
## Uma célula acesa a esta distância apanha o espantalho.
const CATCHES_AT: float = 1.6
## Um espantalho em chamas dura uns 6 s: fração da vida por segundo.
const BURNS_AWAY: float = 0.17
const TICK: float = 0.5
const SPARK_RADIUS: float = 1.2
const FLAME_HEIGHT: float = 1.9
const FLAME_SECONDS: float = 9.0
const CRY: String = "Fire! Fire in the wheat!"
const CRY_SECONDS: float = 5.0
## Sem célula nova por este tempo, o fogo seguinte é outro.
const QUIET_SECONDS: float = 20.0

var burning: Array[Creature] = []
var cry: Label3D

## Quanto de cada um o fogo já comeu (0 a 1).
var _ashes: Dictionary[Creature, float] = {}
var _miller: Node3D
var _hero: Node3D
var _seconds: float = 0.0
var _quiet: float = QUIET_SECONDS


func _init(miller: Node3D, hero: Node3D) -> void:
	name = "WheatFire"
	_miller = miller
	_hero = hero


func _ready() -> void:
	add_to_group(GROUP)


func _process(delta: float) -> void:
	_quiet += delta
	_seconds += delta

	if _seconds < TICK:
		return

	_seconds -= TICK
	if burning.is_empty():
		return

	# Sem tipo em beast: o bicho que saiu da cena em chamas já não é Creature, e o tipo daria erro.
	burning = burning.filter(
		func(beast: Variant) -> bool: return is_instance_valid(beast) and not beast.vitals.is_dead()
	)
	burning.map(_burn)


## Quanto do ponto é trigo em pé (0 a 1), dentro do chão de cratera em rect. Só conta: a thread do
## fogo também chama.
static func straw_at(at: Vector3, rect: Rect2, town: WildsClearing) -> float:
	var spot: Vector2 = Vector2(at.x, at.z)
	var inner: Rect2 = rect.grow(-EDGE - EDGE_WOBBLE * sin(at.x * 0.31) * sin(at.z * 0.37))

	if town == null or town.trails == null or not inner.has_point(spot):
		return 0.0

	return WestfoldSite.wheat_share(at.x, at.z)


## Células do mundo que acabaram de pegar fogo (WildsScar).
func run_through(lit: PackedVector3Array) -> void:
	if lit.is_empty() or not WestfoldSite.is_near(lit[0].x, lit[0].z):
		return

	if _quiet >= QUIET_SECONDS:
		_cry_out()

	_quiet = 0.0

	for beast: Creature in _straw_men():
		for point in lit:
			if beast.global_position.distance_to(point) < CATCHES_AT:
				catch_fire(beast)

				break


func catch_fire(beast: Creature) -> void:
	burning.append(beast)
	WildsTreeFire.light(beast, beast.global_position, FLAME_HEIGHT, FLAME_SECONDS)
	_burn(beast)


func _straw_men() -> Array:
	return get_tree().get_nodes_in_group(Destruction.WORLD_IMPACT_GROUP).filter(
		func(node: Node) -> bool:
			return (
				node is Creature
				and node.species == Creature.Species.THRESHER
				and node not in burning
				and not node.vitals.is_dead()
			)
	)


func _burn(beast: Creature) -> void:
	var tactics: ThresherTactics = beast.tactics as ThresherTactics
	var scars: WildsScars = get_tree().get_first_node_in_group(&"fire_grid") as WildsScars

	if tactics != null:
		tactics.rage()

	if scars != null:
		scars.ignite(beast.global_position, SPARK_RADIUS, true)

	beast.alert()
	beast._last_striker = _hero
	beast._was_burned = true
	_ashes[beast] = _ashes.get(beast, 0.0) + BURNS_AWAY * TICK
	# Longe do herói o bicho volta para casa e se cura: o que o fogo já comeu não volta.
	beast.vitals.take_damage(
		(
			(beast.vitals.share(Vitals.Pool.HEALTH) - 1.0 + _ashes[beast])
			* beast.vitals.maximum(Vitals.Pool.HEALTH)
		)
	)


func _cry_out() -> void:
	cry = Label3D.new()
	cry.text = CRY
	cry.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	cry.font_size = 44
	cry.outline_size = 12
	cry.pixel_size = CarvedStone.PIXEL
	cry.position = Vector3.UP * 2.35
	_miller.add_child(cry)
	get_tree().create_timer(CRY_SECONDS).timeout.connect(cry.queue_free)
