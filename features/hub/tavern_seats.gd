class_name TavernSeats
extends RefCounted
## Quem frequenta a taverna à noite e onde cada um senta ou fica de pé, na ordem em que as noites
## chamam gente: 8 a 14 fregueses, sempre em grupos de dois ou três (mesa, balcão, mesa alta,
## terraço, lareira) e o menestrel no palco. Coordenadas do plano da taverna
## (tools_src/tavern_layout.py): u atravessa a fachada (x do nó), d entra no lote (z = -d); a
## porta fica em u 7,1, a rampa sobe pela parede da direita até o terraço (1,25 m acima do salão).

const FLOOR_Y: float = 0.05
const TERRACE_Y: float = 1.3
## Onde a rua começa para quem vem a pé (x do nó), 6 m em frente à fachada.
const STREET_WEST: Vector3 = Vector3(-26.0, 0.0, 6.0)
const STREET_EAST: Vector3 = Vector3(32.0, 0.0, 6.0)
## Do meio da rua até o batente da porta (u 7,1), e dali para dentro.
const DOOR_OUTSIDE: Vector3 = Vector3(7.1, 0.0, 2.5)
const DOOR_INSIDE: Vector3 = Vector3(7.1, FLOOR_Y, -0.8)
## Corredor livre entre as mesas da esquerda e as da direita (u 3,85, 1,3 m de largura).
const LANE_U: float = 3.85
const GROUP_STAGE: StringName = &"stage"
const SITTING_TALKING: StringName = &"ual1/Sitting_Talking"
const SITTING_IDLE: StringName = &"ual1/Sitting_Idle"
const STANDING_TALKING: StringName = &"ual1/Idle_Talking"
const STANDING_ARMS: StringName = &"ual2/Idle_FoldArms"


## Os 14 lugares, na ordem em que as noites os enchem (a noite mais fraca chama os 8 primeiros).
static func roster() -> Array[Dictionary]:
	var seats: Array[Dictionary] = []

	seats.append_array(_stage_and_tables())
	seats.append_array(_bar_and_terrace())

	return seats


static func _stage_and_tables() -> Array[Dictionary]:
	return [
		_entry(&"bard", &"adventurer_female", Color(0.55, 0.27, 0.15), GROUP_STAGE, _stage_way()),
		_entry(
			&"villager",
			&"villager_male",
			Color(0.1, 0.08, 0.07),
			&"table_1",
			_sit(3.18, 2.53, 2.23, 2.53, [_p(LANE_U, 1.0)], SITTING_TALKING)
		),
		_entry(
			&"villager",
			&"villager_female",
			Color(0.62, 0.42, 0.22),
			&"table_1",
			_sit(2.23, 1.58, 2.23, 2.53, [_p(2.23, 1.0)], SITTING_IDLE)
		),
		_entry(
			&"adventurer",
			&"adventurer_male",
			Color(0.32, 0.21, 0.14),
			&"barrel",
			_sit(4.35, 2.5, 5.2, 2.5, [_p(4.35, 1.0)], STANDING_TALKING)
		),
		_entry(
			&"adventurer",
			&"adventurer_female",
			Color(0.16, 0.12, 0.1),
			&"barrel",
			_sit(6.05, 2.5, 5.2, 2.5, [_p(6.05, 1.0)], STANDING_ARMS)
		),
		_entry(
			&"villager",
			&"villager_female",
			Color(0.85, 0.7, 0.45),
			&"table_2",
			_sit(3.18, 5.78, 2.23, 5.78, _lane_to(5.78), SITTING_TALKING)
		),
		_entry(
			&"villager",
			&"villager_male",
			Color(0.62, 0.6, 0.58),
			&"table_2",
			_sit(2.23, 4.83, 2.23, 5.78, _lane_to(4.83), SITTING_IDLE)
		),
	]


static func _bar_and_terrace() -> Array[Dictionary]:
	return [
		_entry(
			&"adventurer",
			&"adventurer_male",
			Color(0.08, 0.07, 0.07),
			&"bar",
			_sit(-0.2, 3.96, -3.0, 3.96, _then(_lane_to(4.0), [_p(0.5, 4.0)]), SITTING_IDLE)
		),
		_entry(
			&"villager",
			&"villager_male",
			Color(0.45, 0.3, 0.18),
			&"bar",
			_sit(-0.2, 7.8, -3.0, 7.8, _then(_lane_to(7.4), [_p(0.5, 7.4)]), SITTING_TALKING)
		),
		_entry(
			&"villager",
			&"villager_female",
			Color(0.2, 0.13, 0.1),
			&"terrace",
			_sit_up(4.8, 11.85, 4.8, 12.8, _then(_terrace_way(), [_p(5.9, 10.6, TERRACE_Y)]))
		),
		_entry(
			&"villager",
			&"villager_male",
			Color(0.5, 0.35, 0.2),
			&"terrace",
			_sit_up(3.85, 12.8, 4.8, 12.8, _then(_terrace_way(), [_p(5.9, 10.6, TERRACE_Y)]))
		),
		_entry(
			&"adventurer",
			&"adventurer_female",
			Color(0.7, 0.3, 0.15),
			&"table_3",
			_sit(4.53, 5.78, 5.48, 5.78, _lane_to(5.78), SITTING_TALKING)
		),
		_entry(
			&"adventurer",
			&"adventurer_male",
			Color(0.25, 0.18, 0.12),
			&"table_3",
			_sit(5.48, 6.73, 5.48, 5.78, _then(_lane_to(7.4), [_p(5.48, 7.4)]), SITTING_IDLE)
		),
		_entry(
			&"villager",
			&"villager_male",
			Color(0.72, 0.72, 0.7),
			&"hearth",
			_sit_up(
				1.8,
				11.95,
				1.8,
				13.5,
				_then(_terrace_way(), [_p(5.9, 10.6, TERRACE_Y), _p(1.8, 10.6, TERRACE_Y)])
			)
		),
	]


static func _stage_way() -> Dictionary:
	var way: Array[Vector3] = _then(
		_terrace_way(), [_p(3.0, 10.8, TERRACE_Y), _p(-1.35, 11.4, TERRACE_Y)]
	)

	return _seat(-1.35, 12.5, 1.0, 4.0, way, STANDING_TALKING, TERRACE_Y)


## Mesma subida para o terraço: da porta pela rampa da parede da direita.
static func _terrace_way() -> Array[Vector3]:
	return [_p(7.65, 2.3), _p(7.65, 8.3, TERRACE_Y), _p(6.8, 9.7, TERRACE_Y)]


static func _then(way: Array[Vector3], extra: Array[Vector3]) -> Array[Vector3]:
	var joined: Array[Vector3] = way.duplicate()

	joined.append_array(extra)

	return joined


## Da porta pelo corredor até a altura d da mesa (u do corredor).
static func _lane_to(d: float) -> Array[Vector3]:
	return [_p(LANE_U, 1.0), _p(LANE_U, d)]


static func _sit(
	u: float, d: float, look_u: float, look_d: float, way: Array[Vector3], animation: StringName
) -> Dictionary:
	return _seat(u, d, look_u, look_d, way, animation, FLOOR_Y)


static func _sit_up(
	u: float, d: float, look_u: float, look_d: float, way: Array[Vector3]
) -> Dictionary:
	return _seat(u, d, look_u, look_d, way, SITTING_IDLE, TERRACE_Y)


static func _seat(
	u: float,
	d: float,
	look_u: float,
	look_d: float,
	way: Array[Vector3],
	animation: StringName,
	height: float
) -> Dictionary:
	return {
		"seat": _p(u, d, height),
		"facing": atan2(look_u - u, -look_d + d),
		"way": way,
		"animation": animation,
	}


static func _entry(
	archetype: StringName, body: StringName, hair: Color, group: StringName, seat: Dictionary
) -> Dictionary:
	var entry: Dictionary = seat.duplicate()

	entry["archetype"] = archetype
	entry["body"] = body
	entry["hair"] = hair
	entry["group"] = group

	return entry


## Ponto do plano (u, d) no espaço do nó da taverna.
static func _p(u: float, d: float, height: float = FLOOR_Y) -> Vector3:
	return Vector3(u, height, -d)
