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


## Antes do golpe nada do estouro aparece; no golpe, a bola de fogo redonda (Fire) e a bola de
## poder (Core) com as espirais (BurstSwirl), o clarão, a luz e as quatro partículas dele (agora já
## visíveis, sem nada aceso) estão na tela; a fumaça só solta quando a bola de poder começa a sumir
## (antes ela a cobria de marrom).
func test_the_burst_shows_the_same_things_as_before() -> void:
	var ball: Fireball = BALL_SCENE.instantiate()
	var shown: Array[String] = [
		"Fire", "Core", "BurstSwirl", "Flash", "Light", "Blobs", "Sparks", "Embers", "Smoke"
	]

	_stage.add_child(ball)
	ball.global_position = Vector3(0.0, 3.0, 0.0)

	for part in ["Fire", "Core", "BurstSwirl", "Flash", "Light"]:
		assert_false(ball.get_node("Burst/" + part).is_visible_in_tree(), part + " apagado no voo")

	for part in ["Blobs", "Sparks", "Embers", "Smoke"]:
		assert_false(ball.get_node("Burst/" + part).emitting, part + " sem soltar nada no voo")

	await wait_physics_frames(2)
	ball.explode(ball.global_position, Vector3.UP, null)

	for part in shown:
		assert_true(ball.get_node("Burst/" + part).is_visible_in_tree(), part + " aparece no golpe")

	for part in ["Blobs", "Sparks", "Embers"]:
		assert_true(ball.get_node("Burst/" + part).emitting, part + " solta no golpe")

	assert_false(ball.get_node("Burst/Smoke").emitting, "a fumaça espera a bola de poder")

	await wait_seconds(Fireball.CORE_OPEN_SECONDS + Fireball.CORE_HOLD_SECONDS + 0.1)

	assert_true(ball.get_node("Burst/Smoke").emitting, "e sai quando ela começa a sumir")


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


## A árvore que tomba troca a malha do grupo pela versão que cai (WildsFallingGroup.falling_mesh),
## feita com duplicate(), que lê a malha de volta da placa: ela tem de estar pronta antes do
## estouro para todo grupo de árvore do mundo carregado, não na primeira queda.
func test_every_tree_group_has_its_falling_mesh_ready_before_any_fall() -> void:
	var streamer: WildsStreamer = WildsStreamer.new()
	var groups: Array[MultiMeshInstance3D] = []
	var spawn: Vector3

	_stage.add_child(streamer)
	streamer.open_world(4242)
	spawn = Wilds.find_spawn(streamer.terrain)
	streamer.load_around(spawn)

	for frame in WildsFlora.Kind.size() + 1:
		streamer.breakables._process(0.0)

	for view in streamer.views_in(Rect2(spawn.x, spawn.z, 0.0, 0.0).grow(WildsChunk.SIZE * 3.0)):
		groups.append_array(_tree_groups(view.content()))

	assert_gt(groups.size(), 0)

	for group in groups:
		assert_true(
			WildsFallingGroup._falling_by_mesh.has(group.multimesh.mesh),
			"%s pronta antes da queda" % group.multimesh.mesh.resource_name
		)


func _tree_groups(content: WildsChunkContent) -> Array[MultiMeshInstance3D]:
	var groups: Array[MultiMeshInstance3D] = []

	for key: int in content.chunk().flora:
		var sort: WildsFloraBreaker.Sort = WildsFloraBreaker.sort_of(WildsFlora.kind_of(key))

		if sort == WildsFloraBreaker.Sort.TREE:
			groups.assign(groups + content.groups_of(key))

	return groups
