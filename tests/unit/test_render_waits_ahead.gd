extends GutTest
## O que o estouro e o começo da carga não podem pedir à thread de desenho (o jogo espera a
## resposta, às vezes um quadro inteiro): copiar malha e material de shader, ler de volta o que
## ninguém pôs e acender partícula escondida. Tudo fica pronto antes, com a mesma cara de sempre.

const WORLD_SEED: int = 4242
const STRONG: float = 3000.0
const UNCOLORED_BLOCK_PARAMETERS: Array[StringName] = [
	&"edge_width",
	&"blotch_strength",
	&"blotch_scale",
	&"grain_strength",
	&"grain_scale",
	&"grain_axis",
]
const BLOCK_SHADER_CODE: String = "res://art/shaders/breakable_block.gdshaderinc"
const GLOW_SCENE: PackedScene = preload("res://features/player/hand_glow.tscn")


## Um estouro logo depois de abrir o mundo (ou de mudar uma opção de imagem), antes de a fila de
## uma espécie por quadro acabar, deixava as malhas de queda para serem copiadas no golpe.
func test_a_blast_before_the_species_are_prepared_leaves_nothing_to_copy_later() -> void:
	var streamer: WildsStreamer = add_child_autoqfree(WildsStreamer.new())
	var spell: ExplosionSpell = autofree(ExplosionSpell.new())
	var spawn: Vector3
	var target: Vector3
	var made: int

	streamer.open_world(WORLD_SEED)
	spawn = Wilds.find_spawn(streamer.terrain)
	streamer.load_around(spawn)
	target = spawn + Vector3(40.0, 0.0, 0.0)
	target.y = streamer.height_at(target.x, target.z) + ExplosionSpell.BLAST_HEIGHT
	streamer.breakables._unprepared_kinds = WildsFlora.Kind.values()
	WildsFallingGroup._falling_by_mesh.clear()

	streamer.breakables.take_world_impact(
		Impact.new(target, Vector3.DOWN, ExplosionSpell.radius_for(STRONG), STRONG), spell
	)
	made = WildsFallingGroup._falling_by_mesh.size()
	streamer.breakables.flush_jobs()

	assert_true(streamer.breakables._unprepared_kinds.is_empty(), "todas as espécies prontas")
	assert_gt(made, 0, "as malhas de queda saem na preparação")
	assert_eq(WildsFallingGroup._falling_by_mesh.size(), made, "o golpe não copia nenhuma")


## O material de bloco já nasce com a versão com fuligem pronta e com todos os valores postos (os
## de fábrica do shader): o estouro não monta nada nem lê de volta da thread de desenho o que
## ninguém pôs.
func test_a_block_material_is_born_with_its_soot_ready() -> void:
	var material: ShaderMaterial = BreakablePiece.make_material(Color.RED, Color.BLUE)
	var shader_code: String = FileAccess.get_file_as_string(BLOCK_SHADER_CODE)
	var factory: RegEx = RegEx.new()

	assert_true(SootyMaterials.is_ready(material))

	for parameter in UNCOLORED_BLOCK_PARAMETERS:
		factory.compile("uniform float %s[^=;]*= ([0-9.]+);" % parameter)

		if factory.search(shader_code) != null:
			assert_almost_eq(
				material.get_shader_parameter(parameter),
				factory.search(shader_code).get_string(1).to_float(),
				0.0001,
				"%s com o valor de fábrica do shader" % parameter
			)
		else:
			assert_not_null(material.get_shader_parameter(parameter), str(parameter))


## A bola da mão acende no começo de cada carga: as partículas dela já estão visíveis e paradas, e
## acender não troca a visibilidade de nenhuma (partícula que passa a visível espera a thread de
## desenho).
func test_igniting_the_hand_glow_turns_no_particles_visible() -> void:
	var glow: HandGlow = add_child_autofree(GLOW_SCENE.instantiate())
	var particles: Array[Node] = glow.find_children("*", "GPUParticles3D", true, false)
	var seen_before: Array[bool] = []

	glow.clear()
	seen_before.assign(particles.map(func(node: Node) -> bool: return node.is_visible_in_tree()))
	glow.ignite()

	assert_eq(particles.size(), 3)
	assert_true(glow.is_awake())

	for index in particles.size():
		assert_true(seen_before[index], "%s já visível em descanso" % particles[index].name)
		assert_true(
			particles[index].is_visible_in_tree(), "%s segue visível" % particles[index].name
		)

	assert_true(glow.get_node("Orb").is_visible_in_tree(), "a bola aparece")
	glow.clear()
	assert_false(glow.get_node("Orb").is_visible_in_tree(), "e some no descanso")
	assert_false(glow.get_node("Light").is_visible_in_tree())
