extends GutTest
## Marcas das magias no chão do mundo gerado (features/wilds/wilds_spell_marks.gd,
## wilds_crater_water.gd, wilds_tree_fire.gd e o corte em wilds_grass.gd): bola de fogo no chão
## comum abre cova e fogo, no alto não; o corte deita a relva na linha da lâmina; a água some nas
## crateras e volta quando o chão sara; árvore queimada segue em chamas.

const WORLD_SEED: int = 4242
const FIREBALL_ENERGY: float = 1600.0
const STRONG: float = 3000.0

var _streamer: WildsStreamer
var _scars: WildsScars
var _grass: WildsGrass
var _spawn: Vector3


func before_each() -> void:
	_streamer = add_child_autoqfree(WildsStreamer.new())
	_streamer.open_world(WORLD_SEED)
	_scars = WildsScars.new()
	_scars.streamer = _streamer
	add_child_autoqfree(_scars)
	_grass = WildsGrass.new()
	_grass.streamer = _streamer
	add_child_autoqfree(_grass)
	_scars.grass = _grass
	_spawn = Wilds.find_spawn(_streamer.terrain)
	_streamer.load_around(_spawn)
	_spawn.y = _streamer.height_at(_spawn.x, _spawn.z)


func after_each() -> void:
	WildsCraterWater.clear()


func test_a_fireball_on_plain_ground_opens_a_scorched_pit_with_fire() -> void:
	var fireball: Fireball = autofree(Fireball.new())
	var radius: float = Fireball.radius_for(FIREBALL_ENERGY)

	_scars._marks.take_world_impact(
		Impact.new(_spawn, Vector3.DOWN, radius, FIREBALL_ENERGY), fireball
	)
	_scars.flush_jobs()

	assert_eq(_scars.scars().size(), 1, "abre um chão de cratera")
	assert_lt(
		_scars.scars()[0].ground.height_at(_spawn),
		_streamer.height_at(_spawn.x, _spawn.z) - 0.05,
		"cova no meio"
	)
	assert_gt(_scars.burning_cell_count(), 0, "o capim pega fogo")


## A bola voa sozinha: quem a jogou pode sair antes do estouro. Guardar o nó apagado como quem
## fica fora do fogo (WildsScars.keep_clear_of) era erro de script, e a marca não saía.
func test_a_fireball_whose_caster_is_gone_still_marks_the_ground() -> void:
	var fireball: Fireball = autofree(Fireball.new())
	var caster: Node3D = Node3D.new()
	var radius: float = Fireball.radius_for(FIREBALL_ENERGY)

	fireball.caster = caster
	caster.free()
	_scars._marks.take_world_impact(
		Impact.new(_spawn, Vector3.DOWN, radius, FIREBALL_ENERGY), fireball
	)
	_scars.flush_jobs()

	assert_eq(_scars.scars().size(), 1, "abre o chão de cratera")
	assert_null(_scars.keep_clear_of, "ninguém para deixar de fora")


func test_a_fireball_high_above_the_ground_leaves_it_alone() -> void:
	var fireball: Fireball = autofree(Fireball.new())
	var high: Vector3 = _spawn + Vector3.UP * 6.0

	_scars._marks.take_world_impact(Impact.new(high, Vector3.DOWN, 3.0, FIREBALL_ENERGY), fireball)
	_scars.flush_jobs()

	assert_eq(_scars.scars().size(), 0, "bateu num tronco no alto: o chão fica")


func test_a_cut_lays_the_grass_down_along_the_blade() -> void:
	var blade: Impact = Impact.new(_spawn, Vector3.RIGHT, 0.7, 2000.0, 12.0)
	var material: ShaderMaterial = _grass._material

	blade.half_width = 3.0
	Destruction.strike(blade, add_child_autoqfree(Node3D.new()))

	assert_eq(_grass.cut_count(), 1)
	assert_eq(material.get_shader_parameter(&"cut_count"), 1)
	assert_eq(
		material.get_shader_parameter(&"cut_lines")[0],
		Vector4(_spawn.x, _spawn.z, _spawn.x + 12.0, _spawn.z)
	)


func test_old_cuts_give_way_to_new_ones() -> void:
	for cut in WildsGrass.MAX_CUTS + 3:
		_grass.cut_along(_spawn, _spawn + Vector3.RIGHT * cut, 2.0)

	assert_eq(_grass.cut_count(), WildsGrass.MAX_CUTS)


func test_water_hides_inside_a_crater_and_comes_back_when_it_heals() -> void:
	var material: ShaderMaterial = WildsCraterWater.WATER_MATERIAL
	var scar: WildsScar

	_scars.dig_crater(_spawn, 4.0, 1.0)
	_scars.flush_jobs()
	scar = _scars.scars()[0]

	assert_eq(material.get_shader_parameter(&"crater_count"), 1)
	assert_almost_eq(WildsCraterWater.circles()[0].z, 4.0 * BlastGround.RIM_REACH, 0.001)

	scar.ground.restore()

	await wait_process_frames(2)

	assert_eq(material.get_shader_parameter(&"crater_count"), 0, "a água volta")


func test_a_tree_charred_by_the_blast_keeps_burning() -> void:
	var breakables: WildsBreakables = _streamer.breakables
	var spell: ExplosionSpell = add_child_autoqfree(ExplosionSpell.new())
	var tree: Vector3 = _first_tree()
	var fire_reach: float = ExplosionEffect.blast_radius_of(STRONG) * ExplosionSpell.FIRE_SHARE
	var center: Vector3 = tree + Vector3.LEFT * (fire_reach - 0.5)
	var weak: Impact = Impact.new(center, Vector3.DOWN, 1.0, STRONG)

	breakables.take_world_impact(weak, spell)
	breakables.flush_jobs()

	assert_gt(
		breakables.find_children("*", "", true, false).filter(_is_tree_fire).size(),
		0,
		"a árvore queimada segue em chamas"
	)


func _is_tree_fire(node: Node) -> bool:
	return node is WildsTreeFire


func _first_tree() -> Vector3:
	for view: WildsChunkView in _streamer.views_in(Rect2(-1.0e4, -1.0e4, 2.0e4, 2.0e4)):
		var key: int = _tree_key(view.chunk)

		if key >= 0:
			return view.chunk.origin() + view.content().base_transform(key, 0).origin

	return Vector3.ZERO


func _tree_key(chunk: WildsChunk) -> int:
	for key: int in chunk.flora:
		if WildsFloraBreaker.sort_of(WildsFlora.kind_of(key)) == WildsFloraBreaker.Sort.TREE:
			return key

	return -1


func test_fire_spreading_on_the_ground_sets_a_standing_tree_alight() -> void:
	var breakables: WildsBreakables = _streamer.breakables
	var tree: Vector3 = _first_tree()

	breakables.burn_at(tree + Vector3.RIGHT * 0.5)
	breakables.flush_jobs()

	assert_gt(breakables.get_children().filter(_is_tree_fire).size(), 0, "o tronco pega fogo")
	assert_true(
		breakables.damage_of(_chunk_of(tree)).values().has(WildsBreakables.Damage.CHARRED),
		"fica tronco preto"
	)


func _chunk_of(point: Vector3) -> Vector2i:
	return Vector2i(floori(point.x / WildsChunk.SIZE), floori(point.z / WildsChunk.SIZE))
