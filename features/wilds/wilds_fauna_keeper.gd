class_name WildsFaunaKeeper
extends Node3D
## Cuida dos bichos do mundo gerado: admite os de cada pedaço que chega (sem passar do teto
## WildsFauna.CAP) e os faz nascer aos poucos, some com eles quando o pedaço sai (a vaga vai
## para o rebanho que esperava mais perto da câmera), e barateia
## os distantes: a cada quadro confere a distância de alguns até a câmera; longe congela, mais
## longe ainda esconde.
## Fica na origem do mundo (as posições dos bichos são as do mundo).

const MODEL_BY_SPECIES: Dictionary[WildsFauna.Species, PackedScene] = {
	WildsFauna.Species.COW: preload("res://art/town/farm/animals/cow.gltf"),
	WildsFauna.Species.HORSE: preload("res://art/town/farm/animals/horse.gltf"),
	WildsFauna.Species.PIG: preload("res://art/town/farm/animals/pig.gltf"),
	WildsFauna.Species.ZEBRA: preload("res://art/town/farm/animals/zebra.gltf"),
}
## Caixa de colisão (largura, altura, comprimento) de cada espécie.
const BODY_BY_SPECIES: Dictionary[WildsFauna.Species, Vector3] = {
	WildsFauna.Species.COW: Vector3(0.9, 1.4, 2.2),
	WildsFauna.Species.HORSE: Vector3(0.8, 1.75, 2.2),
	WildsFauna.Species.PIG: Vector3(0.6, 0.8, 1.2),
	WildsFauna.Species.ZEBRA: Vector3(0.7, 1.6, 2.0),
}
## Velocidade de passeio e velocidade em que o passo da animação não patina (m/s).
const SPEED_BY_SPECIES: Dictionary[WildsFauna.Species, Vector2] = {
	WildsFauna.Species.COW: Vector2(0.55, 0.6),
	WildsFauna.Species.HORSE: Vector2(0.7, 0.75),
	WildsFauna.Species.PIG: Vector2(0.5, 0.6),
	WildsFauna.Species.ZEBRA: Vector2(0.7, 0.75),
}
## Lado do pasto quadrado em volta do ponto onde o bicho nasce.
const PASTURE_SIDE: float = 18.0
## Mais longe que isto da câmera o bicho congela; mais que HIDE_DISTANCE, some.
const FREEZE_DISTANCE: float = 70.0
const HIDE_DISTANCE: float = 220.0
const CHECKS_PER_FRAME: int = 6
## Nascer custa (modelo, malha com ossos, animação): no máximo um por quadro desenhado e nunca mais
## que isto por segundo. Pelo passo da física, num quadro lento (explosão) nasciam dois ou três
## juntos. O pedaço novo chega longe, onde o bicho nem aparece: a espera não se vê.
const SPAWNS_PER_SECOND: float = 8.0
## Camada 3 (NPC), como os bichos da fazenda: o jogador esbarra, a câmera não.
const ANIMAL_LAYER: int = 4

## (x, z) -> altura do chão pelos pedaços carregados; NAN fora deles.
var ground: Callable
## (x, z) -> se ali é rio ou lago (WildsStreamer.is_water_at, dado dos pedaços); o bicho não entra.
var is_water: Callable
## Semente do mundo e andar: o passeio de cada bicho sai deles (WildsSeed), igual em toda máquina.
var world_seed: int = 0
var floor_index: int = 0

var _herds: Dictionary[Vector2i, Array] = {}
var _animals: Array[WildAnimal] = []
## Bichos admitidos que ainda vão nascer: [pedaço, índice do bicho nele].
var _pending: Array[Array] = []
var _next_check: int = 0
## Pedaços carregados com bicho que não coube no teto, e quantos de cada pedaço já entraram.
var _waiting: Dictionary[Vector2i, WildsChunk] = {}
var _admitted_by_chunk: Dictionary[Vector2i, int] = {}
var _seconds_until_spawn: float = 0.0


## A malha de sombra de cada espécie fica pronta antes de o primeiro bicho nascer: montá-la lê as
## malhas, e isso espera a thread de desenho.
func _ready() -> void:
	for species in MODEL_BY_SPECIES:
		SingleShadow.prepare(MODEL_BY_SPECIES[species])


func _process(delta: float) -> void:
	_seconds_until_spawn -= delta

	if _seconds_until_spawn > 0.0 or _pending.is_empty():
		return

	_seconds_until_spawn = 1.0 / SPAWNS_PER_SECOND
	_spawn_next()


func _physics_process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var checks: int = mini(CHECKS_PER_FRAME, _animals.size())

	if camera == null:
		return

	for check in checks:
		_next_check = (_next_check + 1) % _animals.size()
		_apply_distance(_animals[_next_check], camera.global_position)


## Admite os bichos do pedaço que cabem no teto; nascem depois, aos poucos. Pedaço já
## carregado é ignorado.
func add_chunk(chunk: WildsChunk) -> void:
	if _herds.has(chunk.coords):
		return

	_herds[chunk.coords] = []
	_admit(chunk, 0)


func remove_chunk(coords: Vector2i) -> void:
	var herd: Array = _herds.get(coords, [])

	for animal: WildAnimal in herd:
		animal.queue_free()

	_herds.erase(coords)
	_waiting.erase(coords)
	_admitted_by_chunk.erase(coords)
	_animals.assign(_animals.filter(_is_kept))
	_pending.assign(_pending.filter(_is_still_loaded))
	_readmit_waiting()


## Bichos admitidos: os que já andam e os que esperam a vez de nascer.
func alive_count() -> int:
	return _animals.size() + _pending.size()


## Pedaços com rebanho esperando vaga.
func waiting_herds() -> Array[Vector2i]:
	return _waiting.keys()


static func should_freeze(distance: float) -> bool:
	return distance > FREEZE_DISTANCE


## Põe na fila os bichos do pedaço a partir de first_index que cabem no teto; o resto espera.
func _admit(chunk: WildsChunk, first_index: int) -> void:
	var wanted: int = chunk.animal_species.size() - first_index
	var admitted: int = WildsFauna.admitted_count(alive_count(), wanted)

	for offset in admitted:
		_pending.append([chunk, first_index + offset])

	_admitted_by_chunk[chunk.coords] = first_index + admitted

	if admitted < wanted:
		_waiting[chunk.coords] = chunk
	else:
		_waiting.erase(chunk.coords)


## Vagas livres vão para os rebanhos que esperavam, do mais perto da câmera para o mais longe.
func _readmit_waiting() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var eye: Vector3 = camera.global_position if camera != null else Vector3.ZERO
	var waiting: Array[WildsChunk] = []

	waiting.assign(_waiting.values())
	waiting.sort_custom(
		func(first: WildsChunk, second: WildsChunk) -> bool:
			return _ground_distance(first, eye) < _ground_distance(second, eye)
	)

	for chunk in waiting:
		if alive_count() >= WildsFauna.CAP:
			return

		_admit(chunk, _admitted_by_chunk[chunk.coords])


static func _ground_distance(chunk: WildsChunk, eye: Vector3) -> float:
	var center: Vector2 = chunk.area().get_center()

	return center.distance_squared_to(Vector2(eye.x, eye.z))


func _spawn_next() -> void:
	var next: Array
	var chunk: WildsChunk

	if _pending.is_empty():
		return

	next = _pending.pop_front()
	chunk = next[0]
	_herds[chunk.coords].append(_spawn(chunk, next[1]))


func _spawn(chunk: WildsChunk, animal_index: int) -> WildAnimal:
	var species: WildsFauna.Species = chunk.animal_species[animal_index] as WildsFauna.Species
	var spot: Vector3 = chunk.animal_spots[animal_index]
	var speeds: Vector2 = SPEED_BY_SPECIES[species]
	var animal: WildAnimal = WildAnimal.new()
	var camera: Camera3D = get_viewport().get_camera_3d()
	var corner: Vector2 = Vector2(spot.x, spot.z) - Vector2.ONE * PASTURE_SIDE * 0.5

	animal.name = "Animal_%d_%d_%d" % [chunk.coords.x, chunk.coords.y, animal_index]
	animal.model_scene = MODEL_BY_SPECIES[species]
	animal.body_size = BODY_BY_SPECIES[species]
	animal.walk_speed = speeds.x
	animal.stride_speed = speeds.y
	animal.pen = Rect2(corner, Vector2.ONE * PASTURE_SIDE)
	animal.obstacles = _world_obstacles(chunk)
	animal.wander_seed = WildsSeed.sub_seed(
		world_seed,
		floor_index,
		chunk.coords.x,
		chunk.coords.y,
		WildsSeed.Layer.FAUNA + animal_index
	)
	animal.ground = ground
	animal.is_water = is_water
	animal.collision_layer = ANIMAL_LAYER
	animal.collision_mask = 0
	animal.sync_to_physics = false
	animal.position = spot
	animal.rotation.y = float(animal.wander_seed % 628) / 100.0
	add_child(animal)
	_animals.append(animal)

	if camera != null:
		_apply_distance(animal, camera.global_position)

	return animal


func _apply_distance(animal: WildAnimal, eye: Vector3) -> void:
	var distance: float = animal.global_position.distance_to(eye)

	animal.set_frozen(should_freeze(distance))
	animal.visible = distance < HIDE_DISTANCE


## Troncos e pedras do pedaço em coordenadas do mundo, no formato do FarmAnimal (x, z, raio).
func _world_obstacles(chunk: WildsChunk) -> PackedVector3Array:
	var corner: Vector3 = chunk.origin()
	var world: PackedVector3Array = PackedVector3Array()

	for obstacle in chunk.obstacles:
		world.append(Vector3(corner.x + obstacle.x, corner.z + obstacle.z, obstacle.y))

	return world


func _is_still_loaded(pending: Array) -> bool:
	var chunk: WildsChunk = pending[0]

	return _herds.has(chunk.coords)


func _is_kept(animal: WildAnimal) -> bool:
	return is_instance_valid(animal) and not animal.is_queued_for_deletion()
