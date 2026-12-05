class_name WildsForesight
extends RefCounted
## As contas (WildsFloraSweep) dos golpes que devem vir daqui a pouco, por quem os conjura.

## O estouro de agora e o do próximo círculo (BlastForecast).
const PER_CASTER: int = 2

var _sweeps_by_caster: Dictionary[int, Array] = {}


## caster deve dar este golpe: a conta dele começa (start), se já não vinha sendo feita. Devolve
## a conta que começou, ou null.
func foresee(
	hit: WildsFloraHit, contents: Array[WildsChunkContent], caster: int, start: Callable
) -> WildsFloraSweep:
	var sweeps: Array = _sweeps_by_caster.get_or_add(caster, [])

	if sweeps.any(func(sweep: WildsFloraSweep) -> bool: return sweep.foresees(hit, contents)):
		return null

	if sweeps.size() == PER_CASTER:
		sweeps.pop_front().cancel()

	sweeps.append(start.call(hit, contents))

	return sweeps.back()


## A conta do golpe que caster deu, se ele o previu (ou null); as outras dele são largadas. As dos
## outros ficam (o raio que cai na carga da explosão não larga a dela).
func take(hit: WildsFloraHit, contents: Array[WildsChunkContent], caster: int) -> WildsFloraSweep:
	var found: WildsFloraSweep = null

	for sweep: WildsFloraSweep in foreseen_by(caster):
		if found == null and sweep.foresees(hit, contents):
			found = sweep
		else:
			sweep.cancel()

	_sweeps_by_caster.erase(caster)

	return found


func foreseen_by(caster: int) -> Array:
	return _sweeps_by_caster.get(caster, [])


func is_empty() -> bool:
	return _sweeps_by_caster.is_empty()


func clear() -> void:
	for caster: int in _sweeps_by_caster.keys():
		_forget(caster)


func _forget(caster: int) -> void:
	for sweep: WildsFloraSweep in foreseen_by(caster):
		sweep.cancel()

	_sweeps_by_caster.erase(caster)
