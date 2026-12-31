class_name SealedKeep
extends Dungeon
## O castelo das armaduras vivas no mundo (chefe boss_2), fechado: a casca dele (KeepShell), sem a
## escada de cerco que pulava o muro, e o portão das treze espadas, diante do qual o herói escolhe
## se entra (KeepDoor). A masmorra de dentro é a KeepHalls, com o chefe, as armaduras e o baú; aqui
## fora não há posto nem luta.

const GONE: Array[String] = ["Siege stair"]
## O portão (oath_gate) na planta do castelo, e para onde olha a frente dele.
const GATE: Vector3 = Vector3(0.0, 12.8, 16.0)
const GATE_TURN: float = -90.0
## As espadas fincadas vão até 4,7 m do portão: fala-se com ele do meio delas, e quem sai pisa
## depois.
const REACH: float = 4.6
const DOORSTEP: float = 6.4
## O que ladeia o portão, no espaço dele (a frente é +z): [peça, lugar, giro, tamanho].
const FRONT: Array[Array] = [
	["brazier", Vector3(-5.6, 0.0, 3.4), 0.0, 1.5],
	["brazier", Vector3(5.6, 0.0, 3.4), 0.0, 1.5],
	["keep_standard", Vector3(-6.4, 0.0, 6.4), 20.0, 1.4],
	["keep_standard", Vector3(6.4, 0.0, 6.4), -20.0, 1.4],
]

var keep: KeepShell
var door: KeepDoor


func arena_center() -> Vector3:
	return door.global_position


## A luta é lá dentro (KeepHalls), e só existe depois que ele entra.
func station_boss(hero: Node3D) -> BossFight:
	door.hero = hero

	return null


func guard_pens() -> Array[CreaturePen]:
	return []


func follow_sky(day_night: DayNightCycle) -> void:
	door.day_night = day_night


func _build() -> void:
	var front: Transform3D = HallsPlan.placed(GATE, GATE_TURN)

	rotation.y = PI
	_kit = DungeonKit.of_all(DungeonKeep.KITS)
	keep = KeepShell.raise(GONE)
	add_child(keep)
	door = KeepDoor.make(null, REACH, DOORSTEP)
	door.transform = front
	add_child(door)
	_body.name = "Solid"
	add_child(_body)
	FRONT.map(_dress_front.bind(front))
	add_child(DungeonFlames.make(FRONT.map(_burning.bind(front)), DungeonKeep.FIRES))


func _dress_front(listed: Array, front: Transform3D) -> void:
	_place(
		listed[0], front * HallsPlan.placed(listed[1], listed[2], Vector3.ONE * float(listed[3]))
	)


static func _burning(listed: Array, front: Transform3D) -> Array:
	return [listed[0], front * (listed[1] as Vector3), GATE_TURN + float(listed[2])]
