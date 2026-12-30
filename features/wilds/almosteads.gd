class_name Almosteads
extends Node3D
## As aldeias dos slimes grandes do andar 1 (AlmosteadGround diz onde): cada uma é montada quando
## o herói chega perto da clareira dela e desfeita depois que ele se afasta. Quem mora nelas
## entra pelos cercados (CreaturePen): não saem de lá. Números do Claude.

const LOOK_SECONDS: float = 0.25
const WAKE: float = 330.0
const SLEEP: float = 400.0
## Os grandes, cada um fazendo o que gente faria ali (o da mesa, o da roupa, o do poço, o que
## olha a trilha), e os pequenos em volta do poço: à direita, à frente, para onde olha (à
## direita, à frente).
const GREAT: Array[Array] = [
	[Vector2(9.0, 12.4), Vector2(9.0, 14.5)],
	[Vector2(-7.6, 17.2), Vector2(-7.6, 14.5)],
	[Vector2(-7.2, -3.4), Vector2.ZERO],
	[Vector2(2.6, 21.5), Vector2(0.0, 60.0)],
]
const YOUNG: Array[Vector2] = [
	Vector2(7.6, 1.0),
	Vector2(6.0, -6.4),
	Vector2(-3.2, 8.2),
	Vector2(-8.4, 3.2),
	Vector2(2.4, -9.6)
]
## De onde os moradores não saem.
const TERRITORY: float = 27.0

var ground: Callable

var _day_night: DayNightCycle
var _listener: Node3D
var _raised: Dictionary[int, Almostead] = {}
var _left: float = 0.0


func _init(world_ground: Callable, day_night: DayNightCycle, listener: Node3D) -> void:
	name = "Almosteads"
	ground = world_ground
	_day_night = day_night
	_listener = listener


func _process(delta: float) -> void:
	_left -= delta

	if _left <= 0.0:
		_left = LOOK_SECONDS
		look_around(Vector2(_listener.global_position.x, _listener.global_position.z))


func look_around(here: Vector2) -> void:
	for home in AlmosteadGround.homes():
		var away: float = home.at.distance_to(here)

		if _raised.has(home.number):
			if away > SLEEP:
				_raised[home.number].queue_free()
				_raised.erase(home.number)
		elif away < WAKE:
			_raised[home.number] = Almostead.new(home, ground, _day_night)
			add_child(_raised[home.number])


func raised() -> Array[Almostead]:
	return _raised.values()


## Os moradores, para CreatureRings. walked: o chão com as crateras.
func beast_pens(walked: Callable) -> Array[CreaturePen]:
	var found: Array[CreaturePen] = []

	for home in AlmosteadGround.homes():
		var great: CreaturePen = _pen(home, Creature.Species.SLIME_BRUTE, walked)
		var young: CreaturePen = _pen(home, Creature.Species.SLIME, walked)

		for stand: Array in GREAT:
			var at: Vector2 = home.beside(stand[0].x, stand[0].y)
			var way: Vector2 = home.beside(stand[1].x, stand[1].y) - at

			great.spots.append(at)
			great.facings.append(rad_to_deg(atan2(way.x, way.y)))

		for spot in YOUNG:
			young.spots.append(home.beside(spot.x, spot.y))

		found.append(great)
		found.append(young)

	return found


func _pen(
	home: AlmosteadGround.Home, species: Creature.Species, walked: Callable
) -> Waysides.FieldPen:
	var pen: Waysides.FieldPen = Waysides.FieldPen.new()

	pen.name = "Almostead%d%s" % [home.number, Creature.Species.find_key(species)]
	pen.ground = walked
	pen.species = species
	pen.area = Rect2(home.at - Vector2.ONE * TERRITORY, Vector2.ONE * TERRITORY * 2.0)
	add_child(pen)

	return pen
