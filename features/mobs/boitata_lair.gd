class_name BoitataLair
extends Node3D
## Toca do Boitatá no mundo gerado: a casa sai da semente (WildsLair) ou é dada (settle_at); só põe
## o bicho na cena quando o jogador chega perto e o chão dali já carregou; quando o jogador vai
## embora, tira (longe ele não custa nada e, na volta, está em casa de novo). Dá ao bicho o chão
## por onde rasteja (os pedaços do WildsStreamer, ou o chão de cratera onde uma explosão cavou) e
## queima as plantas onde o sopro de fogo cai. O dragão dourado (GoldenDragon), que ainda vai ser um
## mob lendário, paira em cima da toca e aparece e some com o Boitatá.

const BOITATA_SCENE: PackedScene = preload("res://features/mobs/boitata.tscn")
const WAKE_DISTANCE: float = 240.0
const SLEEP_DISTANCE: float = 300.0
const CHECK_SECONDS: float = 0.5

var streamer: WildsStreamer
## Chãos de cratera (null sem eles): onde há um, é nele que o bicho pisa.
var scars: WildsScars
## Quem o Boitatá caça e quem o acorda chegando perto: o jogador.
var prey: Node3D
var home: Vector3 = Vector3.ZERO
var wander_reach: float = BoitataBrain.DEFAULT_WANDER_REACH
var leash: float = BoitataBrain.DEFAULT_LEASH

var _boitata: Boitata
var _dragon: GoldenDragon
var _seconds_to_check: float = 0.0
var _wander_seed: int = 0


func _ready() -> void:
	# O dragão compilava o shader no quadro em que aparecia.
	if prey != null:
		EffectPrewarm.keep(GoldenDragon.new(), prey)


func _physics_process(delta: float) -> void:
	_seconds_to_check -= delta

	if _seconds_to_check > 0.0 or prey == null or streamer == null:
		return

	_seconds_to_check = CHECK_SECONDS
	_wake_or_sleep(prey.global_position)


## Escolhe a casa pela semente do mundo. Chamar logo depois de WildsStreamer.open_world.
func settle(terrain: WildsTerrain) -> void:
	home = WildsLair.find_home(terrain)
	_wander_seed = WildsSeed.sub_seed(
		terrain.world_seed, terrain.floor_index, 1, 0, WildsSeed.Layer.LAIR
	)


## Casa num lugar escolhido: ele ronda até `reach` metros dali e persegue até `chase` metros.
func settle_at(terrain: WildsTerrain, spot: Vector2, reach: float, chase: float) -> void:
	settle(terrain)
	home = Vector3(spot.x, terrain.height_at(spot.x, spot.y), spot.y)
	wander_reach = reach
	leash = chase


func boitata() -> Boitata:
	return _boitata


static func should_wake(distance: float) -> bool:
	return distance < WAKE_DISTANCE


static func should_sleep(distance: float) -> bool:
	return distance > SLEEP_DISTANCE


## Altura do chão em (x, z): a cratera, se houver uma ali, senão o pedaço carregado; NAN sem chão.
func ground_at(x: float, z: float) -> float:
	var spot: Vector2 = Vector2(x, z)

	if scars == null:
		return streamer.height_at(x, z)

	for scar in scars.scars():
		if scar.rect.has_point(spot):
			return scar.ground.height_at(Vector3(x, 0.0, z))

	return streamer.height_at(x, z)


func _wake_or_sleep(prey_position: Vector3) -> void:
	var den: Vector3 = _boitata.chest_point() if _boitata != null else home
	var distance: float = Vector2(prey_position.x - den.x, prey_position.z - den.z).length()
	var has_ground: bool = not is_nan(streamer.height_at(home.x, home.z))

	if _boitata == null and should_wake(distance) and has_ground:
		_wake()

	if _boitata != null and should_sleep(distance):
		_boitata.queue_free()
		_boitata = null
		_dragon.queue_free()
		_dragon = null


func _wake() -> void:
	_boitata = BOITATA_SCENE.instantiate()
	_boitata.ground = ground_at
	_boitata.obstacles = streamer.obstacles_near
	_boitata.prey = prey
	_boitata.wander_seed = _wander_seed
	_boitata.wander_reach = wander_reach
	_boitata.leash = leash
	_boitata.position = home
	add_child(_boitata)
	_boitata.ground_burned.connect(streamer.breakables.burn_at)
	_dragon = GoldenDragon.new()
	_dragon.name = "GoldenDragon"
	_dragon.position = home
	add_child(_dragon)
