extends "res://tests/shots/keep_halls_film.gd"
## De perto, e na luz de dentro dela, a magia da masmorra das armaduras: para acertar o desenho sem
## gravar uma luta inteira (Movie Maker, --fixed-fps 60). Tomadas ([--takes=nome,...]; sem isso,
## todas): as de BLOWS e SPOTS são tiros da maga, e onde eles estouram; as de CHASES, o herói
## correndo atrás dela; as de DOORS, a porta de luz que se abre quando Aldric cai. Imprime CUES como
## a de sempre.

const HERO_AT: Vector3 = Vector3(35.0, 0.05, 12.0)
const MAGE_AT: Vector3 = Vector3(43.5, 0.02, 12.0)
const HAND: Vector3 = Vector3(-0.6, 1.5, 0.0)
const SHARE: float = 0.7
const AIM: Vector3 = Vector3(0.0, 1.0, 0.0)
const SHOW_SECONDS: float = 1.9
## Um golpe do repertório dela, da câmera do jogo ou de uma parada: [golpe, de onde, para onde].
const BLOWS: Dictionary[String, Array] = {
	"corpo": [&"orb", Vector3.INF, Vector3.INF, false],
	"escudo": [&"orb", Vector3.INF, Vector3.INF, true],
	"leque": [&"orb_fan", Vector3.INF, Vector3.INF, false],
	"lado": [&"orb", Vector3(36.6, 1.7, 7.2), Vector3(36.0, 1.1, 12.0), false],
	"voo": [&"orb", Vector3(40.2, 1.5, 8.4), Vector3(39.6, 1.3, 12.0), false],
}
## Um orbe solto num ponto: [alvo, de onde se olha, para onde].
const SPOTS: Dictionary[String, Array] = {
	"chao": [Vector3(38.0, -0.1, 15.0), Vector3(35.4, 1.7, 10.6), Vector3(38.0, 0.6, 15.0)],
	"parede": [Vector3(40.0, 1.9, 24.6), Vector3(37.2, 1.8, 18.9), Vector3(40.0, 1.9, 24.0)],
	"ar": [Vector3(38.0, 1.1, 14.0), Vector3(35.6, 1.7, 9.8), Vector3(38.0, 0.9, 14.0)],
}

## Ela foge e ele corre atrás (HallPilot): de onde a câmera os acompanha, do meio dos dois (MIDDLE)
## ou dela; infinito, a câmera do jogo.
const CHASES: Dictionary[String, Array] = {
	"fuga": [0.0, Vector3.INF],
	"fuga_lado": [0.5, Vector3(0.0, 1.9, -7.6)],
	"fuga_perto": [1.0, Vector3(-2.4, 1.75, -2.9)],
}
const CHASE_FROM: Vector3 = Vector3(29.5, 0.05, 12.0)
const CHASED_FROM: Vector3 = Vector3(35.5, 0.02, 12.6)
const CHASE_SECONDS: float = 7.0
const CHASE_FOLLOW: float = 7.0

## A porta de luz: [de onde o herói a vê, de onde se olha, para onde, ele entra nela]. As medidas
## contam do centro da sala da luta; de onde infinito, a câmera do jogo.
const DOORS: Dictionary[String, Array] = {
	"porta": [Vector3(8.0, 0.05, 0.6), Vector3.INF, Vector3(0.0, 1.7, 0.0), true],
	"porta_perto":
	[Vector3(5.6, 0.05, 2.2), Vector3(4.3, 1.7, 0.5), Vector3(0.0, 1.55, 0.0), false],
}
## Quanto antes de o selo se desenhar a tomada começa, e quanto se olha a porta aberta.
const DOOR_LEAD: float = 0.6
const DOOR_SECONDS: float = 2.2
const WALK_IN_SECONDS: float = 1.6

var _mage: Creature


func _run() -> void:
	var chosen: PackedStringArray = _arguments.get("--takes", "").split(",", false)

	await get_tree().create_timer(READY_SECONDS).timeout
	_halls.guards.values().map(
		func(band: HallGuards) -> void: band.process_mode = PROCESS_MODE_DISABLED
	)

	for take in BLOWS:
		if chosen.is_empty() or take in chosen:
			await _show_blow(take, BLOWS[take])

	for take in SPOTS:
		if chosen.is_empty() or take in chosen:
			await _show_spot(take, SPOTS[take])

	for take in CHASES:
		if chosen.is_empty() or take in chosen:
			await _show_chase(take, CHASES[take])

	for take in DOORS:
		if chosen.is_empty() or take in chosen:
			await _show_door(take, DOORS[take])

	get_tree().quit()


## Da queda dele à porta aberta, e o herói que entra nela.
func _show_door(take: String, door: Array) -> void:
	var middle: Vector3 = HallsDressing.ARENA_CENTER
	var first: int

	# Vencido, ele não está mais no trono.
	_halls.fight.process_mode = PROCESS_MODE_DISABLED
	await _begin(middle + door[0], middle + door[2])
	_halls.portal.close()
	_halls._won()

	if door[1].is_finite():
		_lens.look_at_from_position(
			_halls.to_global(middle + door[1]), _halls.to_global(middle + door[2])
		)
		_lens.make_current()

	await get_tree().create_timer(KeepPortal.AFTER_TRIUMPH - DOOR_LEAD).timeout
	first = Engine.get_process_frames()

	while not _halls.portal.is_open:
		await get_tree().process_frame

	await get_tree().create_timer(DOOR_SECONDS).timeout

	if door[3]:
		Input.action_press(&"move_forward")
		await get_tree().create_timer(WALK_IN_SECONDS).timeout
		Input.action_release(&"move_forward")

	_cut(take, first)


func _show_chase(take: String, view: Array) -> void:
	var pilot: HallPilot = HallPilot.new(_player, 5)
	var left: float = CHASE_SECONDS
	var delta: float = get_physics_process_delta_time()
	var first: int

	await _set_stage(Vector3.INF, Vector3.INF)
	_player.global_position = _halls.to_global(CHASE_FROM)
	_player.reset_physics_interpolation()
	_player.is_input_enabled = true
	_mage.global_position = _halls.to_global(CHASED_FROM)
	_mage.vitals.god_mode = true
	_mage.set_physics_process(true)
	_follow_chase(view, 1.0)
	first = Engine.get_process_frames()

	while left > 0.0:
		await get_tree().physics_frame
		left -= delta
		pilot.play([_mage], delta)
		_spare_hero()
		_follow_chase(view, 1.0 - exp(-CHASE_FOLLOW * delta))

	pilot.let_go()
	_strike_stage(take, first)


func _follow_chase(view: Array, share: float) -> void:
	var spot: Vector3 = _player.global_position.lerp(_mage.global_position, view[0])

	if not view[1].is_finite():
		return

	_lens.make_current()
	_lens.global_position = _lens.global_position.lerp(
		spot + _halls.global_basis * (view[1] as Vector3), share
	)
	_lens.look_at(spot + AIM)


func _show_blow(take: String, blow: Array) -> void:
	var hands: WeaponHands = _player.get_node(^"WeaponHands") as WeaponHands
	var first: int

	await _set_stage(blow[1], blow[2])
	hands._block(blow[3])
	await get_tree().create_timer(0.35).timeout
	first = Engine.get_process_frames()
	_mage.set_physics_process(true)
	_mage._artist._chain = 99
	_mage._artist._begin(blow[0])

	while _mage._artist.is_busy():
		await get_tree().physics_frame

	_mage.set_physics_process(false)
	await get_tree().create_timer(SHOW_SECONDS - 0.6).timeout
	hands._block(false)
	_strike_stage(take, first)


func _show_spot(take: String, spot: Array) -> void:
	var first: int

	await _set_stage(spot[1], spot[2])
	first = Engine.get_process_frames()
	ArmorSpells.loose(
		_mage,
		CreatureArcher.ARROW_ENERGY * SHARE,
		_halls.to_global(spot[0]),
		_halls.to_global(MAGE_AT + HAND)
	)
	await get_tree().create_timer(SHOW_SECONDS).timeout
	_strike_stage(take, first)


## O herói e a maga nos lugares deles; from infinito, a câmera do jogo.
func _set_stage(from: Vector3, look: Vector3) -> void:
	_mage = Creature.new()
	_mage.species = Creature.Species.LIVING_ARMOR
	_mage.tactics = ArmorTactics.of_role(ArmorTactics.MAGE)
	_mage.prey = _player
	_mage.ground = _halls.ground_at
	_mage.position = _halls.to_global(MAGE_AT)
	_mage.rotation.y = -PI * 0.5
	_mage.group = [_mage]
	add_child(_mage)
	_mage.set_physics_process(false)
	_mage.alert()
	await _begin(HERO_AT, MAGE_AT + AIM)
	_player.is_input_enabled = false

	if from.is_finite():
		_lens.look_at_from_position(_halls.to_global(from), _halls.to_global(look))
		_lens.make_current()


func _strike_stage(take: String, first: int) -> void:
	_cut(take, first)
	_mage.queue_free()
