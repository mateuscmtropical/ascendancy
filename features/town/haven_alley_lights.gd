class_name HavenAlleyLights
extends Node3D
## A luz dos becos e quintais de Glasshaven. São mais de mil lanternas e dezenas de fogos: umas
## poucas luzes andam para os pontos mais perto do jogador e acendem devagar ao chegar. As
## lanternas (WildsHavenPlan.lanterns) só de noite; os fogos (hearths) sempre, tremendo.
## Números do Claude; o dono não escolheu nenhum.

const LANTERN_COLOR: Color = Color(1.0, 0.7, 0.38)
const FIRE_COLOR: Color = Color(1.0, 0.5, 0.2)
const LANTERN_COUNT: int = 12
const FIRE_COUNT: int = 3
const LANTERN_ENERGY: float = 1.7
const FIRE_ENERGY: float = 1.9
const LANTERN_REACH: float = 8.0
const FIRE_REACH: float = 6.5
const SEEN_FROM: float = 44.0
## Metros de lado das casas da grade que diz o que está perto.
const CELL: float = 22.0
const LOOK_SECONDS: float = 0.35
const RISE_PER_SECOND: float = 1.6
const FLICKER: float = 0.22

var _place: WildsPlace
var _listener: Node3D
var _day_night: DayNightCycle
var _spots: PackedVector3Array
var _by_cell: Dictionary[Vector2i, PackedInt32Array] = {}
var _lights: Array[OmniLight3D] = []
## O ponto de cada luz (-1: livre), quanto dela está aceso e se deve apagar.
var _at: Array[int] = []
var _shares: Array[float] = []
var _wanted: Array[int] = []
var _energy: float
var _is_fire: bool
var _look_left: float = 0.0
var _clock: float = 0.0


func _init(
	place: WildsPlace,
	spots: PackedVector3Array,
	count: int,
	listener: Node3D,
	day_night: DayNightCycle
) -> void:
	top_level = true
	_place = place
	_spots = spots
	_listener = listener
	_day_night = day_night
	_is_fire = day_night == null
	_energy = FIRE_ENERGY if _is_fire else LANTERN_ENERGY

	for index in spots.size():
		var cell: Vector2i = _cell_of(spots[index].x, spots[index].z)
		var kept: PackedInt32Array = _by_cell.get(cell, PackedInt32Array())

		kept.append(index)
		_by_cell[cell] = kept

	for index in count:
		var light: OmniLight3D = OmniLight3D.new()

		light.light_color = FIRE_COLOR if _is_fire else LANTERN_COLOR
		light.omni_range = FIRE_REACH if _is_fire else LANTERN_REACH
		light.omni_attenuation = 1.1
		light.visible = false
		add_child(light)
		_lights.append(light)
		_at.append(-1)
		_shares.append(0.0)


static func lanterns(
	place: WildsPlace, listener: Node3D, day_night: DayNightCycle
) -> HavenAlleyLights:
	var lights: HavenAlleyLights = HavenAlleyLights.new(
		place, WildsHavenPlan.of(place).lanterns, LANTERN_COUNT, listener, day_night
	)

	lights.name = "AlleyLanterns"

	return lights


## Os fogos das oficinas: sem ciclo do dia, sempre acesos.
static func hearths(place: WildsPlace, listener: Node3D) -> HavenAlleyLights:
	var lights: HavenAlleyLights = HavenAlleyLights.new(
		place, WildsHavenPlan.of(place).hearths, FIRE_COUNT, listener, null
	)

	lights.name = "YardFires"

	return lights


func _process(delta: float) -> void:
	_look_left -= delta
	_clock += delta

	if _look_left <= 0.0:
		_look_left = LOOK_SECONDS
		look_around()

	for index in _lights.size():
		if _at[index] >= 0:
			_glow(index, delta)


## Escolhe os pontos mais perto de quem olha e dá uma luz livre a cada um que não tem.
func look_around() -> void:
	_wanted = nearest(_listener.global_position, _lights.size())

	for spot in _wanted:
		var free: int = _at.find(-1)

		if _at.has(spot) or free < 0:
			continue

		_at[free] = spot
		_lights[free].position = _point_of(spot)
		_lights[free].light_energy = 0.0
		_lights[free].visible = true


## Os índices dos `count` pontos mais perto, dentro de SEEN_FROM; nenhum com a lanterna apagada.
func nearest(here: Vector3, count: int) -> Array[int]:
	var found: Array[int] = []
	var middle: Vector2i = _cell_of(here.x, here.z)
	var reach: int = ceili(SEEN_FROM / CELL)

	if _night() <= 0.01:
		return found

	for x in range(-reach, reach + 1):
		for z in range(-reach, reach + 1):
			for index in _by_cell.get(middle + Vector2i(x, z), PackedInt32Array()):
				if _away(index, here) < SEEN_FROM:
					found.append(index)

	found.sort_custom(func(a: int, b: int) -> bool: return _away(a, here) < _away(b, here))

	return found.slice(0, count)


## Quantas estão acesas agora (testes).
func lit_count() -> int:
	return _lights.filter(func(light: OmniLight3D) -> bool: return light.visible).size()


func _glow(index: int, delta: float) -> void:
	var goal: float = 1.0 if _wanted.has(_at[index]) else 0.0
	var tremble: float = 1.0

	_shares[index] = move_toward(_shares[index], goal, RISE_PER_SECOND * delta)

	if _is_fire:
		tremble += FLICKER * sin(_clock * 11.0 + index * 2.1) * sin(_clock * 6.3 + index)

	_lights[index].light_energy = _energy * _shares[index] * _night() * tremble

	if goal == 0.0 and _shares[index] == 0.0:
		_lights[index].visible = false
		_at[index] = -1


func _night() -> float:
	return 1.0 if _is_fire else _day_night.lamp_amount()


func _point_of(spot: int) -> Vector3:
	var here: Vector3 = _spots[spot]
	var floor_height: float = (
		_place.floor_at(here.x, here.z) + _place.layout.relief(Vector2(here.x, here.z))
	)

	return Vector3(here.x, floor_height + here.y, here.z)


func _away(spot: int, here: Vector3) -> float:
	return Vector2(_spots[spot].x - here.x, _spots[spot].z - here.z).length()


static func _cell_of(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x / CELL), floori(z / CELL))
