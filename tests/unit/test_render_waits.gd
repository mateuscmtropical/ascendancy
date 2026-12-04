extends GutTest
## Chamadas que esperam a thread de desenho no estouro: GPUParticles3D que passa a visível pergunta
## à thread de desenho se está parada (particles_is_inactive) e o jogo espera a resposta, às vezes
## um quadro inteiro. O que acende no estouro acende sem trocar a visibilidade de partícula
## nenhuma, e fica com a mesma cara.

const BALL_SCENE: PackedScene = preload("res://features/combat/fireball.tscn")
const EXPLOSION_SCENE: PackedScene = preload("res://features/destruction/explosion_effect.tscn")
const FULL_ENERGY: float = 3000.0

var _stage: Node3D


func before_each() -> void:
	_stage = Node3D.new()
	add_child_autofree(_stage)


func after_each() -> void:
	for mark in get_tree().get_nodes_in_group(ScorchMark.GROUP):
		mark.remove_from_group(ScorchMark.GROUP)
		mark.free()


## A bola de fogo e o raio da tempestade (que é o estouro dela) acendiam o estouro inteiro de uma
## vez, e as quatro partículas dele esperavam a thread de desenho no quadro do golpe.
func test_a_fireball_bursts_without_any_particles_turning_visible() -> void:
	var ball: Fireball = BALL_SCENE.instantiate()
	var particles: Array[Node] = []
	var seen_before: Array[bool] = []

	_stage.add_child(ball)
	ball.global_position = Vector3(0.0, 3.0, 0.0)
	particles = ball.find_children("*", "GPUParticles3D", true, false)
	seen_before.assign(particles.map(func(node: Node) -> bool: return node.is_visible_in_tree()))
	await wait_physics_frames(2)

	ball.explode(ball.global_position, Vector3.UP, null)

	for index in particles.size():
		assert_eq(
			particles[index].is_visible_in_tree(),
			seen_before[index],
			"%s não troca de visível" % particles[index].name
		)


## Antes do golpe nada do estouro aparece; no golpe, o fogo, o clarão, a luz e as quatro partículas
## dele (agora já visíveis, sem nada aceso) estão na tela, como antes.
func test_the_burst_shows_the_same_things_as_before() -> void:
	var ball: Fireball = BALL_SCENE.instantiate()
	var shown: Array[String] = ["Fire", "Flash", "Light", "Blobs", "Sparks", "Embers", "Smoke"]

	_stage.add_child(ball)
	ball.global_position = Vector3(0.0, 3.0, 0.0)

	for part in ["Fire", "Flash", "Light"]:
		assert_false(ball.get_node("Burst/" + part).is_visible_in_tree(), part + " apagado no voo")

	for part in ["Blobs", "Sparks", "Embers", "Smoke"]:
		assert_false(ball.get_node("Burst/" + part).emitting, part + " sem soltar nada no voo")

	await wait_physics_frames(2)
	ball.explode(ball.global_position, Vector3.UP, null)

	for part in shown:
		assert_true(ball.get_node("Burst/" + part).is_visible_in_tree(), part + " aparece no golpe")

	for part in ["Blobs", "Sparks", "Embers", "Smoke"]:
		assert_true(ball.get_node("Burst/" + part).emitting, part + " solta no golpe")


## No quadro do estouro da explosão o clarão, as faíscas e o cogumelo (fogo da base, pedaços em
## brasa e o rastro deles) acendiam juntos: cinco esperas pela thread de desenho no pior quadro.
func test_the_blast_lights_up_without_any_particles_turning_visible() -> void:
	var effect: ExplosionEffect = EXPLOSION_SCENE.instantiate()
	var particles: Array[Node] = []
	var seen_before: Array[bool] = []

	_stage.add_child(effect)
	effect.play_charge(0.2)
	await wait_process_frames(2)
	particles = effect.find_children("*", "GPUParticles3D", true, false)
	seen_before.assign(particles.map(func(node: Node) -> bool: return node.is_visible_in_tree()))

	effect.play_blast(FULL_ENERGY)

	assert_gt(particles.size(), 4)

	for index in particles.size():
		assert_eq(
			particles[index].is_visible_in_tree(),
			seen_before[index],
			"%s não troca de visível" % particles[index].name
		)


## Na carga nada do estouro aparece: as partículas que já estão visíveis não soltam nada (parada e
## visível, a partícula não é desenhada); no estouro o clarão e o cogumelo aparecem como antes.
func test_before_the_blast_its_particles_stand_still_and_nothing_shows() -> void:
	var effect: ExplosionEffect = EXPLOSION_SCENE.instantiate()
	var cloud: MushroomCloud

	_stage.add_child(effect)
	effect.play_charge(0.2)
	await wait_process_frames(2)
	cloud = effect.get_node("Mushroom")

	for node in effect.find_children("*", "GPUParticles3D", true, false):
		var particles: GPUParticles3D = node

		if particles.is_visible_in_tree() and not effect.get_node("Charge").is_ancestor_of(node):
			assert_false(particles.emitting, "%s parada até o estouro" % particles.name)

	assert_false(effect.get_node("Blast/Flash").is_visible_in_tree(), "clarão apagado na carga")
	assert_false(cloud._body.is_visible_in_tree(), "cogumelo escondido na carga")
	assert_false(cloud._fire_light.is_visible_in_tree(), "luz do fogo apagada na carga")

	effect.play_blast(FULL_ENERGY)

	assert_true(effect.get_node("Blast/Flash").is_visible_in_tree(), "clarão no estouro")
	assert_true(cloud.is_visible_in_tree(), "cogumelo no estouro")
	assert_true(cloud._smoke_balls.get_parent().is_visible_in_tree(), "partes do cogumelo à vista")
