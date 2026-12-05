class_name WildsScarDrafts
extends RefCounted
## Os chões das explosões que devem vir (WildsScars.foresee_blast), prontos fora da cena: o da
## explosão de agora e o da do próximo círculo (BlastForecast).

const MAX_DRAFTS: int = 2

var _scars: WildsScars
var _drafts: Array[WildsScarDraft] = []


func _init(scars: WildsScars) -> void:
	_scars = scars


## Começa a fazer o chão da explosão, se ela vai abrir um e ele ainda não está feito.
func add(center: Vector3, fireball: float, caster: Node3D) -> void:
	var area: Rect2 = _scars.area_to_open(center, fireball)
	var replaced: Array[WildsScar] = WildsScarArea.touching(_scars.scars(), area)
	var crater: Vector2 = Vector2(
		WildsTownEdge.fit_crater(_scars.town(), center, fireball * ExplosionSpell.CRATER_SHARE),
		fireball * ExplosionSpell.CRATER_DEPTH_SHARE
	)
	var scar: WildsScar

	if not area.has_area() or crater.x == 0.0 or not replaced.all(_is_placed):
		return

	if not is_instance_valid(caster) or _find(center, fireball) != null:
		return

	scar = _scars.make_scar(area)

	if scar == null:
		return

	if _drafts.size() == MAX_DRAFTS:
		_drop(_drafts.pop_front())

	_drafts.append(
		WildsScarDraft.new(
			scar, Vector4(center.x, center.y, center.z, fireball), crater, caster, replaced
		)
	)


## O chão já feito para a explosão, que agora é de quem pediu (null sem nenhum); os outros saem.
func take(center: Vector3, fireball: float) -> WildsScarDraft:
	var found: WildsScarDraft = _find(center, fireball)

	if found != null:
		_drafts.erase(found)
		clear()

	return found


## A cratera prevista de scar aparece agora, na hora do estouro, sem esperar as plantas na fila. Com
## o chão ainda fora da cena ela espera a vez dele na fila (atrás de quem o põe na cena), e a
## previsão fica no chão até lá: ao entrar, ele acende o fogo e conta as plantas para ela.
func show(scar: WildsScar) -> void:
	if _is_placed(scar):
		scar.show_draft()
	else:
		_scars.push(_show_if_placed.bind(scar))


## O queimado do estouro veio com a cratera prevista: a previsão está gasta. Também espera a vez da
## cratera, se ela ainda não apareceu.
func spend(scar: WildsScar) -> void:
	if _is_placed(scar):
		scar.draft = null
	else:
		_scars.push(_spend_later.bind(scar))


## O chão do mundo mudou: os que não servem mais são feitos de novo.
func renew() -> void:
	for draft in _drafts:
		_scars.foresee_blast(draft.center, draft.fireball, draft.caster)


func clear() -> void:
	_drafts.map(_drop)
	_drafts.clear()


func _find(center: Vector3, fireball: float) -> WildsScarDraft:
	var area: Rect2 = _scars.area_to_open(center, fireball)
	var replaced: Array[WildsScar] = WildsScarArea.touching(_scars.scars(), area)

	for draft in _drafts:
		if draft.serves(center, fireball, area, replaced):
			return draft

	return null


func _show_if_placed(scar: WildsScar) -> void:
	if _is_placed(scar):
		scar.show_draft()


func _spend_later(scar: WildsScar) -> void:
	if is_instance_valid(scar):
		scar.draft = null


func _is_placed(scar: WildsScar) -> bool:
	return is_instance_valid(scar) and scar.is_inside_tree()


func _drop(draft: WildsScarDraft) -> void:
	_scars.discard(draft.scar, draft.task)
