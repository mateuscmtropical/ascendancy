class_name PostGarrison
extends PlaceCrew
## A guarnição dos postos militares do andar que os bandidos não tomaram (WildsPlace.Kind.POST):
## duas sentinelas de lança no portão, dois soldados treinando espada e escudo no pátio com o
## oficial olhando, e dois de ronda por dentro do muro, um em cada sentido. É a guarda dos fortes
## de Skyrim e das guarnições de The Witcher 3: de longe a sentinela diz que o lugar é seguro, de
## perto a rotina mostra que ali se vive. Em cima, dois olham da muralha e um do alto da torre do
## farol; embaixo, um bate ferro e dois conversam no refeitório. Quantos são e onde: números do
## Claude.

const SEEN_DISTANCE: float = CharacterModel.HIDE_DISTANCE + CharacterModel.HIDE_FADE_MARGIN
## Lugares no posto: (metros do centro para o portão, metros para o lado).
const SENTRIES: Array[Vector2] = [Vector2(62.0, 5.2), Vector2(62.0, -5.2)]
const DRILL: Array[Vector2] = [Vector2(24.0, -26.0), Vector2(24.0, -28.1)]
const OFFICER: Vector2 = Vector2(27.5, -22.5)
## Metade do lado da ronda, por dentro do muro e das torres dos cantos, uma faixa para cada um.
const BEATS: Array[float] = [46.0, 47.6]
## Quem fica no alto (WatchPost): lugar, altura e para onde olha.
const LOOKOUTS: Array[Array] = [
	[Vector2(56.6, -20.0), WatchPost.WALK, Vector2(80.0, -20.0)],
	[Vector2(24.0, 56.6), WatchPost.WALK, Vector2(24.0, 80.0)],
	[Vector2(-10.4, 3.1), WatchPost.TOP, Vector2(30.0, 20.0)],
]
## Quem trabalha ou descansa: lugar, para onde olha, e o gesto.
const CHORES: Array[Array] = [
	[Vector2(20.9, 37.55), Vector2(20.9, 38.6), &"ual2/TreeChopping"],
	[Vector2(-17.05, -28.5), Vector2(-18.0, -28.5), &"ual1/Sitting_Talking"],
	[Vector2(-18.95, -29.6), Vector2(-18.0, -29.6), &"ual1/Sitting_Idle"],
]

var _kit: Array[Resource] = []


func _ready() -> void:
	super()
	_kit = PostSoldier.kit()


func look_around() -> void:
	super()

	for soldier: PostSoldier in members():
		soldier.let_cape_swing(
			listener.global_position.distance_to(soldier.global_position) < SEEN_DISTANCE
		)


func _muster(post: WildsPlace, garrison: Node3D) -> void:
	var gate: Vector2 = WildsPlacePlan.side_toward(post, Vector2.ZERO)
	var drill: SoldierDrill = SoldierDrill.new()

	for spot in SENTRIES:
		_recruits.append(_post.bind(garrison, _sentry, post, spot, spot + Vector2.RIGHT))

	for index in DRILL.size():
		_recruits.append(_enlist_fencer.bind(garrison, drill, post, index))

	_recruits.append(garrison.add_child.bind(drill))
	_recruits.append(_post.bind(garrison, _officer, post, OFFICER, (DRILL[0] + DRILL[1]) * 0.5))

	for lookout in LOOKOUTS:
		_recruits.append(_post.bind(garrison, _sentry, post, lookout[0], lookout[2], lookout[1]))

	for chore in CHORES:
		_recruits.append(_post.bind(garrison, _worker.bind(chore[2]), post, chore[0], chore[1]))

	for index in BEATS.size():
		var corners: Array[Vector2] = _beat(BEATS[index], index % 2 == 1)
		var walker: Callable = _walker.bind(post, gate, corners)

		_recruits.append(_post.bind(garrison, walker, post, corners[-1], corners[0]))


func _enlist_fencer(garrison: Node3D, drill: SoldierDrill, post: WildsPlace, index: int) -> void:
	drill.pair.append(_post(garrison, _fencer, post, DRILL[index], DRILL[1 - index]))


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


func _walker(post: WildsPlace, gate: Vector2, corners: Array[Vector2]) -> PostSoldier:
	var soldier: PostSoldier = PostSoldier.new_soldier()

	for corner in corners:
		soldier.beat.append(spot_at(post, gate, corner))

	return soldier


func _officer() -> PostSoldier:
	var soldier: PostSoldier = PostSoldier.new_soldier()

	soldier.has_helmet = false
	soldier.idle_animation = &"ual2/Idle_FoldArms"

	return soldier


func _worker(gesture: StringName) -> PostSoldier:
	var soldier: PostSoldier = PostSoldier.new_soldier()

	soldier.idle_animation = gesture

	return soldier


func _post(
	garrison: Node3D,
	new_soldier: Callable,
	post: WildsPlace,
	spot: Vector2,
	facing: Vector2,
	lift: float = 0.0
) -> PostSoldier:
	var soldier: PostSoldier = new_soldier.call()
	var gate: Vector2 = WildsPlacePlan.side_toward(post, Vector2.ZERO)

	soldier.sex = "female" if garrison.get_child_count() % 3 == 1 else "male"
	_enlist(garrison, soldier, post, spot_at(post, gate, spot), spot_at(post, gate, facing), lift)

	return soldier
