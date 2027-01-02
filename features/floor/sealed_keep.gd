class_name SealedKeep
extends Dungeon
## O castelo das armaduras vivas no mundo (chefe boss_2), fechado: a casca dele (KeepShell), sem a
## escada de cerco que pulava o muro, e o portão das treze espadas (tools_src/gate_of_swords.py),
## diante do qual o herói escolhe se entra (KeepDoor), entre a torre e o torreão da casa de portão
## (tools_src/build_dungeon_kit_gatehouse.py). A masmorra de dentro é a KeepHalls, com o chefe, as
## armaduras e o baú; aqui fora ficam as que caíram e as mais fracas (KeepYard).

const GATEHOUSE: String = "res://art/dungeons/gatehouse_kit.glb"
const KITS: Array[String] = DungeonKeep.KITS + [GATEHOUSE, HallFlames.KIT]
## O portão na planta do castelo, e para onde olha a frente dele. A planta ainda guarda ali o
## antigo (oath_gate), de que só ficou o sólido (KeepShell.OUTER).
const GATE: Vector3 = Vector3(0.0, 12.8, 16.0)
const GATE_TURN: float = -90.0
## As espadas fincadas vão até 5,6 m do portão, em duas alas: fala-se com ele do corredor entre
## elas, e quem sai pisa longe o bastante para a câmera atrás dele também passar: a 6,4 m ela via o
## mundo por entre os elmos.
const REACH: float = 4.6
const DOORSTEP: float = 10.4
## O que cerca o portão, no espaço dele (a frente é +z): [peça, lugar, giro, tamanho].
const FRONT: Array[Array] = [
	["gate_doors", Vector3.ZERO, 0.0, 1.0],
	["gate_vigil", Vector3.ZERO, 0.0, 1.0],
	["gate_bridge", Vector3.ZERO, 0.0, 1.0],
	["gate_tower", Vector3(-8.5, 0.0, 3.4), 0.0, 1.0],
	["gate_turret", Vector3(6.0, 0.0, 2.5), 0.0, 1.0],
	["oath_banner_a", Vector3(-8.5, 13.0, 7.62), 0.0, 2.6],
	["hall_brazier", Vector3(-5.2, 0.0, 9.4), 0.0, 1.6],
	["hall_brazier", Vector3(5.6, 0.0, 9.4), 0.0, 1.6],
	["keep_standard", Vector3(-6.8, 0.0, 15.0), 12.0, 1.5],
	["keep_standard", Vector3(6.8, 0.0, 15.0), -12.0, 1.5],
	["keep_standard", Vector3(-7.2, 0.0, 25.0), 8.0, 1.5],
	["keep_standard", Vector3(7.2, 0.0, 25.0), -8.0, 1.5],
]

var keep: KeepShell
var door: KeepDoor
var yard: KeepYard


func arena_center() -> Vector3:
	return door.global_position


## A luta é lá dentro (KeepHalls), e só existe depois que ele entra.
func station_boss(hero: Node3D) -> BossFight:
	door.hero = hero

	return null


func guard_pens() -> Array[CreaturePen]:
	return [yard.pen]


func follow_sky(day_night: DayNightCycle) -> void:
	door.day_night = day_night


func _build() -> void:
	var front: Transform3D = HallsPlan.placed(GATE, GATE_TURN)

	rotation.y = PI
	_kit = DungeonKit.of_all(KITS)
	keep = KeepShell.raise(ArmorKeepPlan.GONE)
	add_child(keep)
	door = KeepDoor.make(null, REACH, DOORSTEP)
	door.transform = front
	add_child(door)
	_body.name = "Solid"
	add_child(_body)
	FRONT.map(_dress_front.bind(front))
	add_child(HallFlames.kindle(FRONT.map(_burning.bind(front))))
	yard = KeepYard.make(_kit, front, transform)
	add_child(yard)


## Com a pedra fria do resto do castelo.
func _dress_front(listed: Array, front: Transform3D) -> void:
	_place(listed[0], _front_place(listed, front))

	var shown: MeshInstance3D = get_child(-1) as MeshInstance3D

	shown.mesh = DungeonKeep.chilled(shown.mesh)


static func _front_place(listed: Array, front: Transform3D) -> Transform3D:
	return front * HallsPlan.placed(listed[1], listed[2], Vector3.ONE * float(listed[3]))


static func _burning(listed: Array, front: Transform3D) -> Array:
	return [listed[0], _front_place(listed, front)]
