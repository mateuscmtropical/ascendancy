class_name PostGarrison
extends Node3D
## A guarnição dos postos militares do andar que os bandidos não tomaram (WildsPlace.Kind.POST):
## duas sentinelas de lança no portão, dois soldados treinando espada e escudo no pátio com o
## oficial olhando, e dois de ronda por dentro do muro, um em cada sentido. É a guarda dos fortes
## de Skyrim e das guarnições de The Witcher 3: de longe a sentinela diz que o lugar é seguro, de
## perto a rotina mostra que ali se vive. Só existem perto do jogador. Quantos são e onde ficam:
## números do Claude.

const WAKE_DISTANCE: float = 130.0
const SLEEP_DISTANCE: float = 155.0
const LOOK_SECONDS: float = 0.4
## Lugares no posto: (metros do centro para o portão, metros para o lado).
const SENTRIES: Array[Vector2] = [Vector2(62.0, 5.2), Vector2(62.0, -5.2)]
const DRILL: Array[Vector2] = [Vector2(24.0, -26.0), Vector2(24.0, -28.1)]
const OFFICER: Vector2 = Vector2(27.5, -22.5)
## Metade do lado da ronda, por dentro do muro e das torres dos cantos, uma faixa para cada um.
const BEATS: Array[float] = [46.0, 47.6]
const HAIR_COLORS: Array[Color] = [
	Color("4a3426"), Color("2b1d14"), Color("7a5230"), Color("8c8378")
]

var posts: Array[WildsPlace] = []
var listener: Node3D
var ground: Callable

## Posto -> o nó com os soldados dele, só dos acordados.
var _garrisons: Dictionary[int, Node3D] = {}


func _ready() -> void:
	var clock: Timer = Timer.new()

	clock.wait_time = LOOK_SECONDS
	clock.autostart = true
	clock.timeout.connect(look_around)
	add_child(clock)


## Só os postos que ainda são dos soldados.
static func held_posts(places: Array[WildsPlace]) -> Array[WildsPlace]:
	return places.filter(func(place: WildsPlace) -> bool: return place.kind == WildsPlace.Kind.POST)


## Acorda a guarnição do posto de que o jogador chegou perto e desfaz a de que ele se afastou.
func look_around() -> void:
	for post in posts:
		var away: float = post.distance_to_core(
			listener.global_position.x, listener.global_position.z
		)

		if away < WAKE_DISTANCE and not _garrisons.has(post.id):
			_garrisons[post.id] = _muster(post)
		elif away > SLEEP_DISTANCE and _garrisons.has(post.id):
			_garrisons[post.id].queue_free()
			_garrisons.erase(post.id)


## Os soldados de pé agora (testes).
func soldiers() -> Array[Node]:
	return find_children("*", "PostSoldier", true, false)


func _muster(post: WildsPlace) -> Node3D:
	var gate: Vector2 = WildsPlacePlan.side_toward(post, Vector2.ZERO)
	var garrison: Node3D = Node3D.new()
	var drill: SoldierDrill = SoldierDrill.new()

	garrison.name = "Garrison%d" % post.id
	add_child(garrison)

	for spot in SENTRIES:
		_enlist(garrison, _sentry(), post, gate, spot, spot + Vector2.RIGHT)

	for index in DRILL.size():
		drill.pair.append(_enlist(garrison, _fencer(), post, gate, DRILL[index], DRILL[1 - index]))

	garrison.add_child(drill)
	_enlist(garrison, _officer(), post, gate, OFFICER, (DRILL[0] + DRILL[1]) * 0.5)

	for index in BEATS.size():
		var soldier: PostSoldier = PostSoldier.new_soldier()
		var corners: Array[Vector2] = _beat(BEATS[index], index % 2 == 1)

		soldier.beat = PackedVector2Array(
			corners.map(func(corner: Vector2) -> Vector2: return spot_at(post, gate, corner))
		)
		_enlist(garrison, soldier, post, gate, corners[-1], corners[0])

	return garrison


## Do lugar no posto (para o portão, para o lado) para o (x, z) do mundo.
static func spot_at(post: WildsPlace, gate: Vector2, spot: Vector2) -> Vector2:
	return post.center + gate * spot.x + gate.orthogonal() * spot.y


static func _beat(half: float, is_backward: bool) -> Array[Vector2]:
	var corners: Array[Vector2] = [
		Vector2(half, half), Vector2(-half, half), Vector2(-half, -half), Vector2(half, -half)
	]

	if is_backward:
		corners.reverse()

	return corners


func _sentry() -> PostSoldier:
	var soldier: PostSoldier = PostSoldier.new_soldier()

	soldier.arm = PostSoldier.Arm.SPEAR

	return soldier


func _fencer() -> PostSoldier:
	var soldier: PostSoldier = PostSoldier.new_soldier()

	soldier.arm = PostSoldier.Arm.SWORD_AND_SHIELD
	soldier.idle_animation = SoldierDrill.GUARD

	return soldier


func _officer() -> PostSoldier:
	var soldier: PostSoldier = PostSoldier.new_soldier()

	soldier.has_helmet = false
	soldier.idle_animation = &"ual2/Idle_FoldArms"

	return soldier


func _enlist(
	garrison: Node3D,
	soldier: PostSoldier,
	post: WildsPlace,
	gate: Vector2,
	spot: Vector2,
	facing: Vector2
) -> PostSoldier:
	var number: int = garrison.get_child_count()
	var here: Vector2 = spot_at(post, gate, spot)
	var ahead: Vector2 = spot_at(post, gate, facing) - here

	soldier.name = "Soldier%d" % number
	soldier.sex = "female" if number % 3 == 1 else "male"
	soldier.hair_color = HAIR_COLORS[number % HAIR_COLORS.size()]
	soldier.animation_offset_seconds = number * 0.7
	soldier.ground = ground
	soldier.position = Vector3(here.x, post.floor_at(here.x, here.y), here.y)
	soldier.rotation.y = atan2(ahead.x, ahead.y)
	garrison.add_child(soldier)

	return soldier
