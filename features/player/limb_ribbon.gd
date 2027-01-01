extends BladeTrail
## A faixa de uma mão ou de um pé tem só um ponto de contato. As bordas não
## acompanham a rotação do tornozelo ou do pulso, que virava a fita do avesso.
const STEPS := 18
const MIN_TRAVEL := 0.025

var model: CharacterModel
var width: float
var clearance: float


func start_cut() -> void:
	_clear_samples()
	super()


func _clear_samples() -> void:
	_bases.clear()
	_tips.clear()
	_ages.clear()


## O marcador está no punho ou no peito do pé. O BladeTrail o lê em frame_pre_draw
## depois de todos os modificadores do esqueleto, inclusive durante a pausa de impacto.
func _draw_strip() -> void:
	while not _tips.is_empty() and model.to_local(_tips[0]).z < clearance:
		_bases.remove_at(0)
		_tips.remove_at(0)
		_ages.remove_at(0)
	if not _tips.is_empty() and model.to_local(_tips[-1]).z < clearance:
		_clear_samples()
	if _tips.size() < 2 or _tips[0].distance_to(_tips[-1]) < MIN_TRAVEL:
		_strip.clear_surfaces()
		return
	super()


## Uma só curva quadrática com a ponta presa ao marcador. A média do desvio
## das amostras em relação à corda dá a curvatura sem copiar as quinas entre quadros.
func _lay_places() -> void:
	_place_tips.clear()
	_place_bases.clear()
	_place_freshness.clear()
	var first := _tips[0]
	var last := _tips[-1]
	var path := last - first
	var axis := path.normalized()
	var bend := Vector3.ZERO
	for point in _tips:
		bend += (point - first).slide(axis)
	bend = (bend * (3.0 / _tips.size())).limit_length(path.length() * 0.55)
	var camera := get_viewport().get_camera_3d()
	var view := camera.global_basis.z if camera else model.global_basis.x
	# Limitar a curva também na projeção da câmera de jogo. De frente,
	# a curva em profundidade não pode dobrar a faixa sobre ela mesma.
	var projected := view.cross(path).length()
	bend = bend.limit_length(projected * 0.38)
	var normal := view.cross(axis).normalized()
	if normal.is_zero_approx():
		normal = model.global_basis.y
	for step in STEPS + 1:
		var t := float(step) / STEPS
		var center := first.lerp(last, t) + bend * (2 * t * (1 - t))
		var tangent := path + bend * (2 - 4 * t)
		var across := view.cross(tangent).normalized()
		if across.is_zero_approx():
			across = normal
		var edge := across * (width * 0.5)
		var age := lerpf(_ages[0], _ages[-1], t)
		_place_tips.append(center + edge)
		_place_bases.append(center - edge)
		_place_freshness.append((1.0 - age / life_seconds) * smoothstep(0.0, taper, t))
