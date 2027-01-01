class_name KeepDoor
extends Node3D
## A porta de carvalho da masmorra fechada (KeepHalls), do lado de fora: quem chega perto escolhe
## se entra. Os salões ficam muito abaixo dela, longe da vista do mundo, e só são montados na
## primeira vez que alguém entra, com a tela escura. Sair pela mesma porta traz de volta a este
## degrau. A frente da porta é +z.

signal entered
signal left

const ENTER: String = "Enter the keep"
## De que distância se fala com ela, e a quantos metros da porta fica quem sai, de costas para ela.
const REACH: float = 2.8
const DOORSTEP: float = 2.6
## O convite fica entre a porta e o degrau, e nunca longe dela: [parte do degrau, parte do alcance].
const ASKED_AT: Vector2 = Vector2(0.45, 0.63)
## Por cima do cristal do carma (PlayerCombat.CRYSTAL_HEIGHT) de quem está diante dela, e grande: é
## aqui que se escolhe entrar ou não.
const PROMPT_HEIGHT: float = 3.3
const PROMPT_SIZE: float = 1.7
const PIECE: String = "halls_doors"
## Quanto abaixo da porta ficam os salões: mais que qualquer vista de lá de cima.
const DEPTH: float = 400.0
const LOOK_AWAY: Vector3 = Vector3(0.0, 1.6, 12.0)

var hero: Node3D
var day_night: DayNightCycle
var halls: KeepHalls
var give: DungeonSwitch
var titles: PlaceTitle = PlaceTitle.new()
## A magia de quem volta pela porta de luz do salão do trono.
var passage: LightPassage = LightPassage.new()

var _doorstep: Vector3


## Sem kit, a porta é só o lugar de entrar: quem a põe já tem folhas de madeira ali.
static func make(
	kit: DungeonKit = null, reach: float = REACH, doorstep: float = DOORSTEP
) -> KeepDoor:
	var door: KeepDoor = KeepDoor.new()

	door.name = "KeepDoor"
	door._doorstep = Vector3(0.0, 0.05, doorstep)
	door._build(kit, reach)

	return door


func enter() -> void:
	titles.pass_through(KeepHalls.TITLE, _go_in)


## Pela porta de carvalho a tela escurece; pela de luz, a magia o leva e a tela se enche dela.
func leave() -> void:
	if not halls.is_crossing_the_light():
		titles.pass_through("", _go_out)

		return

	passage.depart(hero as PlayerController, halls.portal)
	titles.pass_through("", _go_out_by_light, LightPassage.GLARE, LightPassage.FILL_AFTER)


func _build(kit: DungeonKit, reach: float) -> void:
	give = DungeonSwitch.make(ENTER, reach, PROMPT_HEIGHT, PROMPT_SIZE)
	give.name = "Enter"
	give.position.z = minf(_doorstep.z * ASKED_AT.x, reach * ASKED_AT.y)
	give.used.connect(enter)
	add_child(give)
	add_child(titles)
	add_child(passage)

	if kit == null:
		return

	var look: MeshInstance3D = MeshInstance3D.new()
	var solid: StaticBody3D = StaticBody3D.new()

	look.name = "Leaves"
	look.mesh = DungeonKeep.chilled(kit.mesh_of(PIECE))
	DungeonGate.add_solids(solid, kit.shapes_of(PIECE))
	look.add_child(solid)
	add_child(look)


func _go_in() -> void:
	if halls == null:
		_raise_halls()

	_combat().let_go_of_the_fight()
	halls.doorstep = to_global(_doorstep)
	halls.let_in()
	give.reset()
	entered.emit()


func _raise_halls() -> void:
	halls = KeepHalls.raise()
	halls.top_level = true
	add_child(halls)
	halls.global_position = global_position + Vector3.DOWN * DEPTH
	halls.take_in(hero, day_night)
	halls.wants_out.connect(leave)
	_combat().waking.connect(_on_waking)


func _on_waking(spot: Vector3) -> void:
	if halls.is_inside(hero.global_position) and spot.is_equal_approx(halls.doorstep):
		left.emit.call_deferred()


func _go_out() -> void:
	var walker: CharacterBody3D = hero as CharacterBody3D

	_combat().let_go_of_the_fight()
	hero.global_transform = Transform3D(Basis(), to_global(_doorstep))
	hero.reset_physics_interpolation()

	if walker != null:
		walker.velocity = Vector3.ZERO

	_combat().camera.look_toward(to_global(_doorstep + LOOK_AWAY))
	_combat().model.global_rotation.y = global_rotation.y
	left.emit()


func _go_out_by_light() -> void:
	_go_out()
	passage.arrive(to_global(_doorstep))


func _combat() -> PlayerCombat:
	return hero.get_node(^"PlayerCombat") as PlayerCombat
