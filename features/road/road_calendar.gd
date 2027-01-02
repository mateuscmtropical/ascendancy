class_name RoadCalendar
extends RefCounted
## O que acontece nas estradas e quando: cada trecho de estrada tem, em cada turno do relógio do
## mundo, um encontro (emboscada, pedágio ou lasca da corrente) num ponto sorteado, plano, seco e
## longe de casa. É só conta, igual para todo jogador. O que o jogador decidiu fica guardado por
## encontro (outcomes) e vai para o disco (RoadLedger). Números do Claude, dono não escolheu.

enum Kind { AMBUSH, TOLL, SPLINTER, GETAWAY }

const STRETCH: float = 1300.0
const LEAST_ROAD: float = 700.0
const SHIFT_SECONDS: float = 720.0
const SALT: int = 4022
## Turnos em que uma decisão ainda conta: a banca do carroceiro salvo (RoadStand) fica três.
const SHIFTS_KEPT: int = 3
## O encontro fica nesta parte do meio do trecho.
const INNER: Vector2 = Vector2(0.18, 0.82)
const TRIES: int = 8
const NEEDED: Dictionary[Kind, float] = {
	Kind.AMBUSH: 4.5, Kind.TOLL: 4.0, Kind.SPLINTER: 3.0, Kind.GETAWAY: 3.0
}
## Os três primeiros se revezam em toda parte; no leste, uma emboscada em cada duas vira a carroça
## roubada (RoadGetaway).
const TURNS: int = 3
const SAVED: StringName = &"saved"
const PAID: StringName = &"paid"
const BEATEN: StringName = &"beaten"
const TAKEN: StringName = &"taken"
const LOST: StringName = &"lost"
## Vencidos tantos pedágios, ninguém mais cobra nas estradas do andar (missão The Toll).
const TOLLS_TO_BREAK: int = 2


## Um encontro marcado.
class Meeting:
	var stretch: int
	var shift: int
	var kind: Kind
	var line: RoadLine
	var travelled: float
	## No meio da pista (pedágio e carroça roubada) ou ao lado dela (os outros).
	var spot: Vector2

	func id() -> String:
		return "%d:%d" % [stretch, shift]


var ground: RoadGround
## Encontro -> o que o jogador fez dele.
var outcomes: Dictionary[String, StringName] = {}
## Pedágios vencidos na luta, em todas as sessões.
var tolls_beaten: int = 0
## Segundos de estrada vividos antes desta sessão, em dias inteiros (RoadLedger).
var days_before: float = 0.0

## Os trechos: [linha, começo, comprimento].
var _stretches: Array[Array] = []
var _meetings: Dictionary[String, Meeting] = {}


func _init(lines: Array[RoadLine], road_ground: RoadGround) -> void:
	ground = road_ground

	for line in lines:
		var count: int = maxi(roundi(line.length / STRETCH), 1) if line.length > LEAST_ROAD else 0

		for index in count:
			_stretches.append([line, line.length * index / count, line.length / count])


func stretch_count() -> int:
	return _stretches.size()


## O turno em que o trecho está: cada um vira na sua hora.
func shift_of(stretch: int, clock: float) -> int:
	return floori(clock_of(clock) / SHIFT_SECONDS + fposmod(stretch * 0.381, 1.0))


static func kind_of(stretch: int, shift: int) -> Kind:
	return posmod(stretch + shift, TURNS) as Kind


## Os trechos que passam a menos de `reach` de spot.
func stretches_near(spot: Vector2, reach: float) -> Array[int]:
	var found: Array[int] = []
	var previous: RoadLine
	var along: float = INF

	for index in _stretches.size():
		var line: RoadLine = _stretches[index][0]
		# _init põe os trechos de cada estrada juntos. A projeção pertence à linha inteira,
		# não ao trecho: não medir a mesma curva de novo, nem a estrada toda fora do alcance.
		if line != previous:
			along = line.nearest(spot) if line.could_reach(spot, reach) else INF
			previous = line

		if along == INF:
			continue

		var start: float = _stretches[index][1]
		var closest: float = clampf(along, start, start + _stretches[index][2])

		if line.point_at(closest).distance_to(spot) < reach:
			found.append(index)

	return found


## O encontro do trecho no turno, ou nulo se nenhum ponto serve.
func meeting(stretch: int, shift: int) -> Meeting:
	var id: String = "%d:%d" % [stretch, shift]

	if not _meetings.has(id):
		_meetings[id] = _place(stretch, shift)

	return _meetings[id]


func are_tolls_broken() -> bool:
	return tolls_beaten >= TOLLS_TO_BREAK


func outcome_of(met: Meeting) -> StringName:
	return outcomes.get(met.id(), &"")


## A hora das estradas na hora do mundo.
func clock_of(clock: float) -> float:
	return clock + days_before


## Os decididos que ainda mudam alguma coisa: o resto já virou de turno faz tempo.
func fresh_outcomes(clock: float) -> Dictionary:
	var fresh: Dictionary = {}

	for id in outcomes:
		if shift_of(int(id.get_slice(":", 0)), clock) - int(id.get_slice(":", 1)) <= SHIFTS_KEPT:
			fresh[id] = outcomes[id]

	return fresh


func _place(stretch: int, shift: int) -> Meeting:
	var dice: RandomNumberGenerator = RandomNumberGenerator.new()
	var met: Meeting = Meeting.new()
	var line: RoadLine = _stretches[stretch][0]

	dice.seed = hash(Vector3i(stretch, shift, SALT))
	met.stretch = stretch
	met.shift = shift
	met.kind = kind_of(stretch, shift)
	met.line = line

	# A Old Barrow não passa debaixo de uma cancela.
	if met.kind == Kind.TOLL and line.half >= WildsTrails.BARROW_HALF:
		met.kind = Kind.AMBUSH

	if met.kind == Kind.AMBUSH and _is_getaway(stretch, shift):
		met.kind = Kind.GETAWAY

	for _try in TRIES:
		var share: float = dice.randf_range(INNER.x, INNER.y)
		var travelled: float = _stretches[stretch][1] + _stretches[stretch][2] * share

		if met.kind in [Kind.TOLL, Kind.GETAWAY]:
			met.travelled = travelled
			met.spot = line.point_at(travelled)

			if ground.is_good(met.spot, NEEDED[met.kind]):
				return met
		else:
			var beside: Vector3 = ground.beside_road(line, travelled, NEEDED[met.kind])

			if beside != Vector3.INF:
				met.travelled = beside.z
				met.spot = Vector2(beside.x, beside.y)

				return met

	return null


## Estrada do leste, longe do caminho da Old Barrow, numa volta sim e outra não.
func _is_getaway(stretch: int, shift: int) -> bool:
	var line: RoadLine = _stretches[stretch][0]
	var middle: float = _stretches[stretch][1] + _stretches[stretch][2] * 0.5

	return (
		line.half < WildsTrails.BARROW_HALF
		and line.point_at(middle).x > 0.0
		and posmod(floori(float(stretch + shift) / TURNS), 2) == 1
	)
