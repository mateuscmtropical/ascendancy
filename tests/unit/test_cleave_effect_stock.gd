extends GutTest
## O efeito do corte sem trabalho no quadro do golpe: as lâminas (CleaveEffect) já esperam prontas
## na cena (CleaveEffectStock) e nenhuma partícula delas troca de visível, nem na saída nem no que a
## lâmina cruza (GPUParticles3D que passa a visível espera a thread de desenho). O que aparece é o
## mesmo de antes.

const EFFECT_SCENE: PackedScene = preload("res://features/destruction/cleave_effect.tscn")
const ENERGY: float = 3000.0
const SEEN_IN_FLIGHT: PackedStringArray = ["Flash", "Light", "Slash", "Wake/Glow"]
const HIT_PARTICLES: PackedStringArray = ["Dust", "Chips", "Sparks"]
## Passos de física para o estoque encher do zero: uma lâmina ou um estouro por passo.
const FILL_STEPS: int = CleaveEffectStock.SIZE * CleaveEffect.MAX_HITS + 2

var _stage: Node3D


func before_each() -> void:
	_stage = Node3D.new()
	add_child_autofree(_stage)


func test_the_blade_flies_and_bursts_without_any_particles_turning_visible() -> void:
	var effect: CleaveEffect = _stocked_effect()
	var particles: Array[Node] = effect.find_children("*", "GPUParticles3D", true, false)
	var seen_before: Array = particles.map(_is_seen)

	effect.play(_blade())
	effect._burst_at(Vector3(0.0, 1.4, -6.0))
	effect._burst_at(Vector3(0.0, 1.4, -9.0))

	assert_eq(particles.size(), 2 + CleaveEffect.MAX_HITS * HIT_PARTICLES.size())
	assert_eq(particles.map(_is_seen), seen_before, "nenhuma partícula troca de visível")
	assert_true(seen_before.all(func(seen: bool) -> bool: return seen), "todas já à vista")


func test_nothing_of_the_blade_shows_before_it_is_cast() -> void:
	var effect: CleaveEffect = _effect()

	for part in SEEN_IN_FLIGHT:
		assert_false(effect.get_node(part).is_visible_in_tree(), part + " apagado à espera")

	for node in effect.find_children("*", "GPUParticles3D", true, false):
		assert_false((node as GPUParticles3D).emitting, "%s parada à espera" % node.name)

	assert_false(effect.get_node("Scar").is_visible_in_tree(), "sem risco de luz à espera")


func test_the_cast_blade_shows_what_it_always_showed() -> void:
	var effect: CleaveEffect = _effect()

	effect.play(_blade())

	for part in SEEN_IN_FLIGHT:
		assert_true(effect.get_node(part).is_visible_in_tree(), part + " aparece no golpe")

	assert_true(effect.get_node("Wake/Dust").emitting, "poeira no rastro")
	assert_true(effect.get_node("Wake/Sparkles").emitting, "faíscas no rastro")
	assert_gt(effect.get_node("Light").light_energy, 0.0, "clarão de luz na saída")


## O corte riscado voa como uma fita só (CleaveRibbon): os trechos não mostram meia-lua.
func test_a_drawn_stretch_still_hides_its_crescent() -> void:
	var effect: CleaveEffect = _effect()

	effect.shows_blade = false
	effect.play(_blade())

	assert_false(effect.get_node("Slash").is_visible_in_tree())
	assert_true(effect.get_node("Flash").is_visible_in_tree())


func test_each_thing_the_blade_crosses_gets_its_own_burst_and_scar() -> void:
	var effect: CleaveEffect = _effect()
	var points: Array[Vector3] = [Vector3(0.0, 1.4, -6.0), Vector3(1.0, 1.4, -9.0)]
	var scars: Array[Node] = []
	var bursting: Array[Node3D] = []

	effect.play(_blade())
	points.map(effect._burst_at)
	scars = effect.find_children("*", "Decal", false, false).filter(_is_seen)
	bursting.assign(effect._bursts.filter(_is_bursting))

	assert_eq(bursting.size(), points.size(), "um estouro por coisa cruzada")
	assert_eq(scars.size(), points.size(), "e um risco de luz")

	for index in points.size():
		assert_almost_eq(bursting[index].global_position, points[index], Vector3.ONE * 0.001)
		assert_almost_eq(scars[index].global_position, points[index], Vector3.ONE * 0.001)

		for particles in HIT_PARTICLES:
			assert_true(bursting[index].get_node(particles).emitting, particles + " solta")


func test_the_stock_fills_a_little_each_step_and_the_cut_takes_ready_blades() -> void:
	var stock: CleaveEffectStock = CleaveEffectStock.new()
	var taken: Array[CleaveEffect] = []

	_stage.add_child(stock)
	await wait_physics_frames(3)
	assert_eq(stock.waiting_count(), 1, "uma lâmina ou um estouro por passo, não tudo de uma vez")
	assert_false(stock.is_full())
	await wait_physics_frames(FILL_STEPS)
	assert_true(stock.is_full(), "uma lâmina completa por lâmina do corte riscado")
	assert_eq(stock.get_child_count(), CleaveEffectStock.SIZE, "e para de fazer mais")

	for _blade_index in CleaveEffectStock.SIZE:
		taken.append(stock.take())

	assert_eq(stock.get_child_count(), CleaveEffectStock.SIZE, "o golpe não monta nenhuma")
	assert_eq(stock.waiting_count(), 0)
	assert_true(taken.all(func(effect: CleaveEffect) -> bool: return effect.has_all_bursts()))

	taken.append(stock.take())
	assert_true(taken[-1].is_inside_tree(), "sem estoque, a lâmina é feita na hora")

	taken.map(func(effect: CleaveEffect) -> void: effect.free())
	stock.refill()
	await wait_physics_frames(FILL_STEPS)
	assert_true(stock.is_full(), "a carga seguinte enche de novo")


## Golpe solto antes de o estoque acabar de montar a lâmina: ela termina de se montar no play.
func test_a_blade_taken_half_built_still_bursts_on_everything_it_crosses() -> void:
	var effect: CleaveEffect = _effect()

	assert_false(effect.has_all_bursts())
	effect.play(_blade())

	assert_true(effect.has_all_bursts())
	assert_eq(effect._bursts.size(), CleaveEffect.MAX_HITS)


func test_a_cast_cleave_puts_no_new_blade_in_the_scene() -> void:
	var spell: CleaveSpell = CleaveSpell.new()
	var nodes_before: int

	spell.aim_from = _stage
	_stage.add_child(spell)
	await wait_physics_frames(FILL_STEPS)
	nodes_before = _effect_node_count()
	assert_eq(_blade_count(), CleaveEffectStock.SIZE + 1, "as do estoque e a do aquecimento")

	spell._slash(ENERGY)

	assert_eq(_effect_node_count(), nodes_before, "o golpe não monta lâmina nem partícula")
	assert_eq(spell._effects.waiting_count(), CleaveEffectStock.SIZE - 1)


## Lâminas e partículas delas na cena.
func _effect_node_count() -> int:
	return _blade_count() + _stage.find_children("*", "GPUParticles3D", true, false).size()


func _blade_count() -> int:
	return _stage.find_children("*", "CleaveEffect", true, false).size()


func _effect() -> CleaveEffect:
	var effect: CleaveEffect = EFFECT_SCENE.instantiate()

	_stage.add_child(effect)

	return effect


## Uma lâmina como o estoque a entrega: com todos os estouros montados.
func _stocked_effect() -> CleaveEffect:
	var effect: CleaveEffect = _effect()

	for _burst in CleaveEffect.MAX_HITS - 1:
		effect.build_burst()

	return effect


func _blade() -> Impact:
	var blade: Impact = Impact.new(Vector3(0.0, 1.4, 0.0), Vector3.FORWARD, 0.7, ENERGY, 20.0)

	blade.half_width = CleaveEffect.width_of(ENERGY) / 2.0

	return blade


static func _is_seen(node: Node) -> bool:
	return (node as Node3D).is_visible_in_tree()


static func _is_bursting(burst: Node3D) -> bool:
	return (burst.get_child(0) as GPUParticles3D).emitting
