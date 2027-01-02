class_name KeepHalls
extends Node3D
## A masmorra fechada das armaduras vivas, por dentro (HallsPlan): seis salões de abóbada, cada um
## com a classe dele de guardas atrás de uma grade que só sobe quando eles caem, e Aldric no trono,
## que se vê da entrada pela grade curta. Quem traz o herói e o leva embora é a porta (KeepDoor);
## cair aqui dentro devolve o herói ao degrau de fora. Sair vivo preserva as baixas e as grades.
##
## Este nó nunca gira: as armaduras andam em retângulos do mundo (CreaturePen).

## O herói quer sair pela porta da entrada.
signal wants_out
## O visual recebe o centro do portal no mundo. A travessia é controlada aqui.
signal portal_opened(spot: Vector3)
signal portal_closed
## Pisou um cômodo (HallsPlan.ROOMS).
signal arrived(title: String)

const KITS: Array[String] = (
	[
		HallsPlan.KIT,
		DungeonKit.CASTLE,
		"res://art/dungeons/keep_kit.glb",
		KeepWorks.KIT,
		SealedKeep.GATEHOUSE,
		"res://art/dungeons/fallen_kit.glb",
		"res://art/dungeons/sworn_kit.glb",
		"res://art/dungeons/gallery_kit.glb",
		HallFlames.KIT,
	]
	+ NobleHalls.KITS
)
const BOSS: StringName = &"boss_2"
const TITLE: String = "The Forsworn Keep"
## O nome que aparece ao pisar cada salão pela primeira vez.
const NAME_BY_ROOM: Dictionary[String, String] = {
	"Hall of oaths": "The Hall of Oaths",
	"Crypt": "The Thirteen Beds",
	"Long gallery": "The Long Gallery",
	"Star chamber": "The Stopped Stars",
}
const ARENA_ROOM: String = "Throne hall"
const FIRE_ROOM: String = "Threshold"
const PORTAL_RADIUS := 1.5
const LEAVE: String = "Leave the keep"
const LEAVE_REACH: float = 2.4
const PROMPT_HEIGHT: float = 2.3
const DOOR_HEIGHT: float = 6.0
## O teto da luta, sobre o piso dela, e a névoa dos vãos: da cor do luar das janelas, e fraca.
const ARENA_CEILING: float = 24.0
const ARENA_MIST: Color = Color(0.44, 0.54, 0.8)
const LOOK_AHEAD: Vector3 = Vector3(0.0, 1.6, -12.0)
## As magias que caem numa área escolhida do mapa: aqui dentro, no salão em que ele está.
const AREA_SPELLS: Array[NodePath] = [^"ExplosionSpell", ^"DragonSpell"]

var rooms: Dictionary[String, HallRoom] = {}
var guards: Dictionary[String, HallGuards] = {}
var gates: Dictionary[String, HallGate] = {}
## A grade da entrada, por onde se vê o trono.
var short_cut: HallGate
var fight: BossFight
var chests: Array[DungeonChest] = []
var way_out: DungeonSwitch
var titles: PlaceTitle = PlaceTitle.new()
var gloom: KeepGloom = KeepGloom.new()
## A porta de luz que se abre no meio do salão dele quando ele cai; a travessia é daqui.
var portal: KeepPortal = KeepPortal.new()
## As grades que se fecham atrás dele.
var seals: HallSeals = HallSeals.new()
var hero: Node3D
var doorstep := Vector3.INF
var portal_open := false

var _reset_on_entry := true
var _in_portal := false

var _kit: DungeonKit
## O cômodo em que o herói está; vazio, fora daqui.
var _here: String = ""
var _named: Array[String] = []


## Tudo de uma vez. Com o jogo na tela, quem ergue os salões é o KeepOpening, aos poucos.
static func raise() -> KeepHalls:
	var halls: KeepHalls = KeepHalls.new()

	halls.gather()
	HallsPlan.ROOMS.keys().map(halls.build_room)
	halls.furnish()

	return halls


func _init() -> void:
	name = "KeepHalls"
	add_to_group(Destruction.RESTORABLE_GROUP)


## A obra tem três partes, nesta ordem. Primeiro as peças, as cascas das armaduras e a luz do lugar.
func gather() -> void:
	_kit = DungeonKit.of_all(KITS)
	LivingArmorModel.prepare_role_shells()
	gloom.box = HallsPlan.ROOMS.keys().map(HallsPlan.box_of).reduce(_joined)
	add_child(gloom)


## Depois os cômodos (HallsPlan.ROOMS), um por vez.
func build_room(title: String) -> void:
	rooms[title] = HallRoom.raise(title, _kit)
	add_child(rooms[title])


## Por fim as grades, os guardas, o portal, o que se lê, os baús e a porta de saída.
func furnish() -> void:
	for gate: Array in HallsDressing.GATES:
		var band: HallGuards = HallGuards.of_room(gate[0])

		gates[gate[0]] = _hang_gate(gate[0], gate[1], gate[2])
		guards[gate[0]] = band
		band.fell.connect(gates[gate[0]].open)
		rooms[gate[0]].add_child(band)

	for gate: Array in HallsDressing.SEALS:
		seals.gates[gate[0]] = _hang_gate(gate[0], gate[1], gate[2])
		seals.gates[gate[0]].lift()

	seals.halls = self
	add_child(seals)
	short_cut = _hang_gate(FIRE_ROOM, HallsDressing.SHORT_CUT, 0.0)
	add_child(portal)
	add_child(titles)
	HallsDressing.WORDS.map(_cut_words)
	HallsDressing.CHESTS.map(_leave_chest)
	_open_way_out()


## Quem anda aqui dentro e o céu do mundo lá fora (sem ele, a luz do lugar é a da cena). Chame com
## este nó já na árvore, no lugar dele; e depois, rehearse.
func take_in(visitor: Node3D, day_night: DayNightCycle) -> void:
	hero = visitor
	portal.hero = visitor
	gloom.hero = visitor
	gloom.day_night = day_night
	_combat().refuge = refuge
	_combat().waking.connect(_waking)
	guards.values().map(_introduce)
	_station_boss()
	show_from("")


## O que as lutas daqui desenham, visto uma vez diante de quem entra (KeepRehearsal).
func rehearse() -> void:
	KeepRehearsal.play(self, HallsDressing.ENTRY, _combat())


## Põe o herói na entrada, de costas para a porta e de arma na mão.
func let_in() -> void:
	if _reset_on_entry:
		_muster()
	_in_portal = false
	_stand(HallsDressing.ENTRY)
	(hero.get_node(^"WeaponHands") as WeaponHands).set_armed(true)
	_physics_process(0.0)


## As armaduras voltam aos postos e as grades descem; Aldric se cuida sozinho (BossFight).
func restore() -> void:
	if hero == null:
		return

	_combat().keep_fallen.clear()
	_muster()


func _muster() -> void:
	_reset_on_entry = false
	_named.clear()
	for title in guards:
		var band := guards[title]
		band.call_up(_combat().keep_fallen)
		gates[title].shut()
		if band.left() == 0:
			gates[title].open()
	short_cut.shut()


func _waking(_spot: Vector3) -> void:
	_reset_on_entry = true


func _vacated(post: String) -> void:
	if not _reset_on_entry and not PlayerCombat.is_fallen(hero):
		_combat().keep_fallen[post] = true


func is_inside(point: Vector3) -> bool:
	return gloom.box.has_point(to_local(point))


## Onde o herói está agora; vazio, fora daqui.
func here() -> String:
	return _here


## O lugar de acordar de quem cai aqui dentro; null para quem está fora.
func refuge() -> Variant:
	if hero == null or not is_inside(hero.global_position):
		return null

	return Transform3D(Basis(), doorstep) if doorstep.is_finite() else null


## (x, z) do mundo -> altura do piso; NAN fora dos cômodos.
func ground_at(x: float, z: float) -> float:
	return global_position.y + HallsGround.height_at(x - global_position.x, z - global_position.z)


## Por onde vai, no mundo, quem está em from e quer chegar a to: pela escada, se o piso é outro.
func way_at(from: Vector3, to: Vector3) -> Vector3:
	var here: Vector3 = to_local(from)
	var there: Vector3 = to_local(to)
	var step: Vector2 = HallsGround.step_toward(Vector2(here.x, here.z), Vector2(there.x, there.z))

	return to_global(Vector3(step.x, there.y, step.y))


## A sala da luta: do estrado à porta, com os dois vãos que a névoa fecha.
func arena() -> BossRoom:
	var found: BossRoom = BossRoom.new()
	var floor_area: Rect2 = HallsDressing.ARENA

	found.middle = to_global(HallsDressing.ARENA_CENTER)
	found.ceiling = ARENA_CEILING
	found.mist = ARENA_MIST

	for corner: Vector2 in [
		floor_area.position,
		Vector2(floor_area.end.x, floor_area.position.y),
		floor_area.end,
		Vector2(floor_area.position.x, floor_area.end.y),
	]:
		found.outline.append(corner + _origin())

	for door: Array in HallsPlan.doors_of(ARENA_ROOM):
		found.add_door(door[0] + _origin(), door[1] + _origin(), found.middle.y, DOOR_HEIGHT)

	return found


func _physics_process(_delta: float) -> void:
	if hero == null:
		return

	var title: String = (
		HallsPlan.room_at(to_local(hero.global_position)) if is_inside(hero.global_position) else ""
	)

	if portal_open:
		var inside := (
			title == ARENA_ROOM
			and hero.global_position.distance_to(portal_position()) <= PORTAL_RADIUS
		)
		# Antes de a porta se abrir, passar por ali não leva ninguém: cortaria a festa do prêmio.
		if inside and not _in_portal and portal.is_open and not PlayerCombat.is_fallen(hero):
			_in_portal = true
			portal.swallow()
			wants_out.emit()
			return
		_in_portal = inside

	# No vão de uma porta não há cômodo: vale o de antes.
	if title == _here or (title.is_empty() and is_inside(hero.global_position)):
		return

	_here = title
	show_from(title)
	AREA_SPELLS.map(_roof_over.bind(title))
	(hero.get_node(^"FireballSpell") as FireballSpell).is_indoors = not title.is_empty()

	if not title.is_empty():
		_arrive(title)


func _arrive(title: String) -> void:
	if title == ARENA_ROOM:
		short_cut.open()

	if NAME_BY_ROOM.has(title) and title not in _named:
		_named.append(title)
		titles.show_name(NAME_BY_ROOM[title])

	arrived.emit(title)


## A magia de área cabe no cômodo title; vazio, volta a ter o céu inteiro.
func _roof_over(spell: NodePath, title: String) -> void:
	var room: AABB = AABB()

	if not title.is_empty():
		room = HallsPlan.box_of(title)
		room.position = to_global(room.position)

	(hero.get_node(spell) as AreaSpell).room = room


## Só se desenha e só roda o que se vê de title; vazio, nada.
func show_from(title: String) -> void:
	var seen: Array = [] if title.is_empty() else HallsPlan.seen_from(title)

	for one in rooms:
		rooms[one].show_while(one in seen)

	portal.show_while(ARENA_ROOM in seen)

	if fight != null:
		fight.visible = ARENA_ROOM in seen


static func _joined(box: AABB, other: AABB) -> AABB:
	return box.merge(other)


func _hang_gate(title: String, spot: Vector3, turn: float) -> HallGate:
	var gate: HallGate = HallGate.make(_kit, spot, turn)

	rooms[title].add_child(gate, true)

	return gate


func _cut_words(listed: Array) -> void:
	var stone: CarvedStone = CarvedStone.new(listed[2], listed[3], listed[4])

	stone.position = listed[1]
	rooms[listed[0]].add_child(stone, true)


## listed: uma linha de HallsDressing.CHESTS.
func _leave_chest(listed: Array) -> void:
	var chest: DungeonChest = DungeonChest.make(_kit)

	chest.position = listed[1]
	chest.rotation_degrees.y = listed[2]
	chest.key = listed[3]
	chest.loot = {}
	chest.loot.merge(listed[4])
	chest.coins = listed[5]
	chests.append(chest)
	rooms[listed[0]].add_child(chest, true)


func _open_way_out() -> void:
	way_out = DungeonSwitch.make(LEAVE, LEAVE_REACH, PROMPT_HEIGHT)
	way_out.name = "WayOut"
	way_out.position = HallsDressing.WAY_OUT
	way_out.used.connect(
		func() -> void:
			way_out.reset()
			wants_out.emit()
	)
	rooms[FIRE_ROOM].add_child(way_out)


func _introduce(band: HallGuards) -> void:
	band.vacated.connect(_vacated)
	band.prey = hero
	band.ground = ground_at
	band.path = way_at


func _station_boss() -> void:
	fight = BossFight.new()
	fight.name = "BossFight"
	fight.ground = ground_at
	fight.room = arena()
	fight.placed.connect(_seat)
	fight.won.connect(_won)
	add_child(fight)
	fight.setup(BOSS, fight.room.middle, HallsDressing.ARENA.size.y * 0.5, hero)
	if BossLedger.is_defeated(BOSS):
		_open_portal()


## Quem está de saída vai pela porta de luz, e não pela de carvalho.
func is_crossing_the_light() -> bool:
	return _in_portal


func portal_position() -> Vector3:
	return to_global(HallsDressing.ARENA_CENTER)


func _won() -> void:
	_combat().keep_fallen.clear()
	_reset_on_entry = true
	_open_portal()


func _open_portal() -> void:
	portal_open = true
	# A vitória em cima do portal não deve pular a celebração.
	_in_portal = hero.global_position.distance_to(portal_position()) <= PORTAL_RADIUS
	portal.open(portal_position(), _here == ARENA_ROOM)
	portal_opened.emit(portal_position())


## O chefe espera sentado no trono (KeepDungeon.seat).
func _seat(boss: Boss) -> void:
	if portal_open:
		portal_open = false
		portal.close()
		portal_closed.emit()
	KeepDungeon.seat(
		boss, global_transform * HallsPlan.placed(HallsDressing.THRONE, HallsDressing.THRONE_TURN)
	)


## O herói de pé em spot (na planta), com o olhar para o fundo do salão.
func _stand(spot: Vector3) -> void:
	var walker: CharacterBody3D = hero as CharacterBody3D

	hero.global_transform = Transform3D(Basis(), to_global(spot))
	hero.reset_physics_interpolation()

	if walker != null:
		walker.velocity = Vector3.ZERO

	_combat().camera.look_toward(to_global(spot + LOOK_AHEAD))
	_combat().model.global_rotation.y = PI


func _combat() -> PlayerCombat:
	return hero.get_node(^"PlayerCombat") as PlayerCombat


func _origin() -> Vector2:
	return Vector2(global_position.x, global_position.z)
