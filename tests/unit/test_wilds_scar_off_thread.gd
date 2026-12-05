extends GutTest
## O chão de cratera previsto é cavado numa thread, fora da cena (WildsScarGround.foresee_blast):
## ali a thread não pode mexer no nó (o _process dele), só nos números.

const WORLD_SEED: int = 4242
const FIREBALL: float = 20.0

var _streamer: WildsStreamer
var _scars: WildsScars
var _spawn: Vector3
var _caster: ExplosionSpell


func before_each() -> void:
	_streamer = add_child_autoqfree(WildsStreamer.new())
	_streamer.open_world(WORLD_SEED)
	_scars = WildsScars.new()
	_scars.streamer = _streamer
	add_child_autoqfree(_scars)
	_spawn = Wilds.find_spawn(_streamer.terrain)
	_streamer.load_around(_spawn)
	_caster = add_child_autoqfree(ExplosionSpell.new())
	_caster.global_position = _spawn + Vector3(0.0, 0.0, 18.0)


func after_each() -> void:
	_scars.restore()
	_scars.flush_jobs()


func test_the_thread_that_digs_the_foreseen_ground_leaves_the_node_alone() -> void:
	var draft: WildsScarDraft

	_scars.foresee_blast(_spawn, FIREBALL, _caster)
	_scars.flush_jobs()
	draft = _scars._drafts._drafts[0]
	OwnThreads.wait_for(draft.task)

	assert_gt(draft.heights.size(), 0, "a thread cavou")
	assert_false(draft.scar.is_inside_tree(), "o chão segue fora da cena")
	assert_false(draft.scar.ground.is_processing(), "e a thread não ligou o _process dele")
