extends BladeTrail
## O metal desenha o arco. A ponta deixa um fio luminoso mais curto, visível
## mesmo na estocada em que a lâmina inteira passa na mesma linha.
const LimbRibbon = preload("res://features/player/limb_ribbon.gd")
const GOLD := Color(1.0, 0.43, 0.09)
const ICE := Color(0.12, 0.56, 1.0)
const EDGE: Array[Vector3] = [Vector3(1.22, 1.27, 0.62)]

var glint: LimbRibbon
var _special := false
var _dagger := false
var _lance := false
var _elapsed := 0.0
var _side := 1.0


func prepare(
	model: CharacterModel, weapon: WieldedWeapon, off: bool, strong: bool, thrust: bool
) -> void:
	_special = weapon.moveset != FighterMoves.Moveset.CUT and not weapon.is_tidewake
	if not _special:
		return

	# Sem faixa unindo a recuperação da arma ao próximo ataque.
	_bases.clear()
	_tips.clear()
	_ages.clear()
	if glint == null:
		glint = LimbRibbon.new()
		glint.model = model
		glint.clearance = 0.08
		glint.taper = 0.68
		glint.shine(1.9)
		add_child(glint)

	_dagger = weapon.moveset == FighterMoves.Moveset.STAB
	_elapsed = 0.0
	_side = -1.0 if off else 1.0
	var spear := weapon.moveset == FighterMoves.Moveset.THRUST
	_lance = spear and thrust
	var cold := spear or (_dagger and off)
	aged_color = ICE if cold else GOLD
	color = Color(0.78, 0.95, 1, 0.57) if cold else Color(1, 0.93, 0.73, 0.57)
	taper = 0.62
	overreach = 0.0
	echoes = []
	shine(1.65 if strong else 1.32)
	if _dagger:
		inner_share = 0.28 if thrust else 0.13
		life_seconds = 0.17 if strong else 0.135
		overreach = 0.12
		if not thrust:
			echoes = EDGE
	elif spear:
		inner_share = 0.64
		life_seconds = 0.16
	else:
		inner_share = 0.48 if weapon.is_blunt else 0.23
		life_seconds = 0.18 if weapon.is_blunt else 0.23
		if weapon.is_blunt:
			aged_color = Color(0.62, 0.34, 0.19)
			color.a = 0.36
		elif strong:
			echoes = EDGE

	glint.life_seconds = life_seconds * 0.77
	glint.aged_color = aged_color
	glint.color = Color(color.lightened(0.6), 0.78 if strong else 0.58)
	glint.width = 0.062 if thrust else 0.033
	if strong:
		glint.width *= 1.35
	glint.follow(_tip, _tip)
	glint.start_cut()


func stop_cut() -> void:
	super()
	if glint != null:
		glint.stop_cut()


## A troca do toque pela carga cancela o golpe leve antes do contato.
## O arco que já começou não deve terminar por cima da arma recolhida.
func interrupt() -> void:
	if not _special:
		return
	stop_cut()
	_bases.clear()
	_tips.clear()
	_ages.clear()
	_strip.clear_surfaces()
	glint._clear_samples()
	glint._strip.clear_surfaces()
	_special = false
	_dagger = false
	_lance = false


func follow(base: Node3D, tip: Node3D) -> void:
	interrupt()
	super(base, tip)


func _process(delta: float) -> void:
	if _dagger and not _ages.is_empty():
		_elapsed += delta
	super(delta)


## Lâminas duplas, 7,7–8,6 s. Lasquinhas de luz se soltam da borda externa.
## Amostrar por tempo mantém a quantidade e a origem no mundo a 30 e 60 Hz.
func _draw_strip() -> void:
	super()
	# Ao apagar o rastro, as duas últimas amostras ainda simulam avanço.
	# O clarão só existe enquanto entra uma amostra nova da ponta.
	if _lance and is_cutting_now() and _tips.size() >= 2:
		_spear_flash()
	if not _dagger or _tips.size() < 2:
		return
	var camera := get_viewport().get_camera_3d()
	var view := camera.global_basis.z if camera else glint.model.global_basis.x
	var opened := false
	var index := 1
	for flash in 8:
		var age := _elapsed - (0.018 + flash * 0.024)
		if age > _ages[0]:
			continue
		if age < _ages[-1]:
			break
		while index < _ages.size() - 1 and _ages[index] > age:
			index += 1
		var span := _ages[index - 1] - _ages[index]
		var step := _tips[index] - _tips[index - 1]
		if span <= 0.0 or step.length() < 1.5 * span:
			continue
		var at := _tips[index - 1] + step * ((_ages[index - 1] - age) / span)
		if glint.model.to_local(at).z < glint.clearance:
			continue
		var along := step.slide(view).normalized()
		if along.is_zero_approx():
			continue
		if not opened:
			_strip.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _material)
			opened = true
		var across := view.cross(along) * (_side if flash % 2 == 0 else -_side)
		var center := at + across * (0.015 + age * 0.83) + step.normalized() * age * 0.38
		var fresh := 1.0 - age / life_seconds
		_flake(center, along, across, fresh)
		# Segundo fio, mais fino, perto da lâmina. As duas mãos cruzam
		# e deixam dois pares de pontos (weapons-combat-effects, 8,5 s).
		if flash % 2 == 0:
			_flake(at - across * (0.025 + age * 0.3), along, across, fresh * 0.7)
	if opened:
		_strip.surface_end()


func _flake(at: Vector3, along: Vector3, across: Vector3, fresh: float) -> void:
	var tip := along * 0.037 * fresh
	var edge := across * 0.012 * fresh
	_strip.surface_set_color(Color(_aged(fresh), 0.83 * fresh * fresh))
	# Seis vértices por lasca, sem criar uma lista temporária por triângulo.
	_strip.surface_add_vertex(at + tip)
	_strip.surface_add_vertex(at + edge)
	_strip.surface_add_vertex(at - edge)
	_strip.surface_add_vertex(at - tip)
	_strip.surface_add_vertex(at - edge)
	_strip.surface_add_vertex(at + edge)


## Lança, 14–15,5 s. A faceta clara se alonga somente quando a ponta
## avança. A cauda permanece dentro do trecho já percorrido pela arma.
func _spear_flash() -> void:
	var tip := _tips[-1]
	var shaft := (tip - _bases[-1]).normalized()
	var dt := _ages[-2] - _ages[-1]
	var stroke := (tip - _tips[-2]).dot(shaft)
	if dt <= 0.0 or stroke <= dt or glint.model.to_local(tip).z < glint.clearance:
		return
	var camera := get_viewport().get_camera_3d()
	var view := camera.global_basis.z if camera else glint.model.global_basis.x
	var across := view.cross(shaft).normalized()
	var span := clampf((tip - _tips[0]).dot(shaft), 0.0, 0.66)
	if across.is_zero_approx() or span < 0.055:
		return
	var fresh := (1.0 - _ages[-1] / life_seconds) * smoothstep(1.0, 5.0, stroke / dt)
	var wing := across * minf(0.082, span * 0.26) * fresh
	var shoulder := tip - shaft * span * 0.31
	_strip.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _material)
	_strip.surface_set_color(Color(aged_color, 0.0))
	_strip.surface_add_vertex(tip - shaft * span)
	_strip.surface_set_color(Color(aged_color, 0.6 * fresh))
	_strip.surface_add_vertex(shoulder + wing)
	_strip.surface_add_vertex(shoulder - wing)
	_strip.surface_set_color(Color(Color.WHITE, fresh))
	_strip.surface_add_vertex(tip)
	_strip.surface_end()
