class_name RoadParty
extends RefCounted
## Quem anda pelas estradas: que gente é, que bicho ou carroça vai junto, em que lugar da fila, a
## que passo, e se para de noite. A rodada (ROUND) espalha os tipos ao longo de cada estrada, para
## um encontro nunca repetir o anterior. Referência: as estradas de Red Dead Redemption 2, onde
## cada um que passa vai a algum lugar. Números do Claude, dono não escolheu nenhum.

enum Kind { PEDDLERS, PILGRIMS, PAIR, CARTERS, DROVERS, PATROL, COURIER }

const ROUND: Array[Kind] = [
	Kind.PEDDLERS,
	Kind.CARTERS,
	Kind.PILGRIMS,
	Kind.PATROL,
	Kind.DROVERS,
	Kind.PAIR,
	Kind.CARTERS,
	Kind.PATROL,
	Kind.PEDDLERS,
	Kind.COURIER,
]
## Metros por segundo.
const PACE: Dictionary[Kind, float] = {
	Kind.PEDDLERS: 1.25,
	Kind.PILGRIMS: 1.35,
	Kind.PAIR: 1.15,
	Kind.CARTERS: 1.4,
	Kind.DROVERS: 0.95,
	Kind.PATROL: 1.45,
	Kind.COURIER: 6.4,
}
## Seguem a noite toda, de lanterna.
const SLEEPLESS: Array[Kind] = [Kind.PATROL, Kind.COURIER]
## O mensageiro só faz sentido em estrada comprida.
const COURIER_ROAD: float = 1500.0
## Lugar de cada um na estrada: metros para o lado e para trás de quem vai à frente.
const RANKS: Dictionary[Kind, Array] = {
	Kind.PEDDLERS: [Vector2(0.0, 0.0), Vector2(-0.8, 1.6)],
	Kind.PILGRIMS: [Vector2(0.0, 0.0), Vector2(1.1, 1.0), Vector2(-0.2, 2.4)],
	Kind.PAIR: [Vector2(0.0, 0.0), Vector2(1.1, 1.0)],
	Kind.CARTERS: [Vector2(0.0, 0.0), Vector2(0.3, 7.2)],
	Kind.DROVERS: [Vector2(0.0, 0.0), Vector2(0.6, 8.6)],
	Kind.PATROL: [Vector2(0.0, 0.0), Vector2(0.9, 1.3), Vector2(-0.3, 2.6)],
	Kind.COURIER: [Vector2(0.0, 0.0)],
}
const BEAST_RANKS: Dictionary[Kind, Array] = {
	Kind.PEDDLERS: [Vector2(0.3, 3.4)],
	Kind.DROVERS: [Vector2(-0.6, 2.5), Vector2(0.8, 4.4), Vector2(-0.4, 6.4)],
	Kind.COURIER: [Vector2(0.0, 0.0)],
}
const HORSE: PackedScene = preload("res://art/town/farm/animals/horse.gltf")
const COW: PackedScene = preload("res://art/town/farm/animals/cow.gltf")
## O tamanho de cada vaca da fila: nenhuma igual à outra.
const COWS: Array[float] = [1.0, 0.92, 0.72]

## As roupas da patrulha, lidas uma vez só (PostSoldier.kit).
static var _kit: Array[Resource] = []


static func of_group(number: int, road_length: float) -> Kind:
	var kind: Kind = ROUND[number % ROUND.size()]

	return Kind.PAIR if kind == Kind.COURIER and road_length < COURIER_ROAD else kind


static func get_ready() -> void:
	if _kit.is_empty():
		_kit = PostSoldier.kit()


static func beasts_of(kind: Kind) -> Array[RoadBeast]:
	var beasts: Array[RoadBeast] = []

	match kind:
		Kind.PEDDLERS:
			beasts.append(RoadMule.new())
		Kind.COURIER:
			beasts.append(RoadBeast.new(HORSE, 1.0))
		Kind.DROVERS:
			for size in COWS:
				beasts.append(RoadBeast.new(COW, size))

	return beasts


static func new_person(walk: RoadWalk, index: int) -> RoadWalker:
	var number: int = walk.number * 2 + index
	var person: RoadWalker

	if walk.kind == Kind.PATROL:
		person = _new_guard(number, index)
	else:
		person = BeatWalker.new_walker(RoadWalker) as RoadWalker
		person.body_scene = VillageFolk.BODIES[number % VillageFolk.BODIES.size()]
		person.ready.connect(
			VillageFolk._dress.bind(person, VillageFolk.DYES[number % VillageFolk.DYES.size()])
		)

	person.name = "Traveller%d" % index
	person.hair_color = PlaceCrew.HAIR_COLORS[number % PlaceCrew.HAIR_COLORS.size()]
	person.animation_offset_seconds = number * 0.7

	return person


static func _new_guard(number: int, index: int) -> RoadWalker:
	var guard: PostSoldier = PostSoldier.new_soldier()

	guard.sex = "female" if number % 3 == 1 else "male"
	guard.arm = (PostSoldier.Arm.SWORD_AND_SHIELD if index == 2 else PostSoldier.Arm.SHEATHED_SWORD)
	# Quem vai à frente leva a lanterna e o rosto à mostra.
	guard.has_helmet = index > 0

	return guard
