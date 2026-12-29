extends GutTest
## O material que pinta o horizonte tem furo circular próprio, mas não pode cobrir a cratera
## visível fora dele. Exercita o mesmo streamer, fila de impactos e materiais usados em Wilds.

const SEED: int = 4242
const FIREBALL: float = 34.0

var _streamer: WildsStreamer
var _scars: WildsScars
var _far: WildsHorizon
var _spawn: Vector3


func before_each() -> void:
	_streamer = add_child_autoqfree(WildsStreamer.new())
	_streamer.open_world(SEED)
	_far = add_child_autoqfree(WildsHorizon.new())
	_far.streamer = _streamer
	_scars = WildsScars.new()
	_scars.streamer = _streamer
	add_child_autoqfree(_scars)
	_spawn = Wilds.find_spawn(_streamer.terrain)
	_streamer.load_around(_spawn)


func after_each() -> void:
	_scars.restore()
	_scars.flush_jobs()


func _blast(at: Vector3, fireball: float) -> WildsScar:
	_scars.dig_crater(
		at, fireball * ExplosionSpell.CRATER_SHARE, fireball * ExplosionSpell.CRATER_DEPTH_SHARE
	)
	_scars.scorch(at, fireball * ExplosionSpell.SCORCH_SHARE, 1.0)
	_scars.flush_jobs()
	return _scars._scar_at(at)


func test_distant_ground_does_not_cover_the_bottom_after_the_camera_moves_away() -> void:
	var active: WildsScar = _blast(_spawn, FIREBALL)
	var camera: Camera3D = add_child_autofree(Camera3D.new())
	var terrain_y: float = WildsHorizon.surface_height(_streamer.terrain, _spawn.x, _spawn.z)
	var floor_y: float = active.ground.height_at(_spawn)
	var distant: ShaderMaterial = _far._material
	var near_ground: ShaderMaterial = WildsGroundCutouts.GROUND_MATERIAL

	camera.position = _spawn + Vector3.RIGHT * 119.0
	_streamer.load_around(camera.position)
	_far._open_hole_at(camera.position)

	gut.p(
		(
			"semente %d, XZ (%.2f, %.2f), fundo %.3f, horizonte %.3f, furo %.1f m"
			% [SEED, _spawn.x, _spawn.z, floor_y, terrain_y, _far.hole_radius()]
		)
	)
	assert_gt(terrain_y, floor_y, "a superfície antiga realmente esconde o fundo")
	assert_gt(camera.position.distance_to(_spawn), _far.hole_radius(), "fora do furo circular")
	assert_ne(distant, near_ground, "não copiar o furo móvel do horizonte para o chão próximo")
	assert_eq(distant.get_shader_parameter(&"hole_radius"), _far.hole_radius())
	assert_eq(distant.get_shader_parameter(&"bare_patch_share"), 0.0)
	_assert_same_cuts(distant, 1)
	active.ground.restore()
	await wait_process_frames(2)
	_assert_same_cuts(distant, 0)


func test_two_independent_cuts_and_new_horizon_share_the_current_mask() -> void:
	var first: WildsScar = _blast(_spawn, 3.0)
	var other: WildsScar = _blast(_spawn + Vector3.RIGHT * 40.0, 3.0)
	var late: WildsHorizon = add_child_autoqfree(WildsHorizon.new())

	assert_ne(first, other)
	late.streamer = _streamer
	_assert_same_cuts(_far._material, 2)
	_assert_same_cuts(late._material, 2)
	assert_ne(late._material, _far._material, "horizontes têm câmera independente")
	first.ground.restore()
	await wait_process_frames(2)
	_assert_same_cuts(_far._material, 1)


func _assert_same_cuts(material: ShaderMaterial, count: int) -> void:
	var expected: PackedVector4Array = _scars.cutouts()

	assert_eq(expected.size(), count)
	assert_eq(material.get_shader_parameter(&"cutout_count"), count)
	if count == 0:
		return
	var bounds: Variant = material.get_shader_parameter(&"cutout_bounds")
	assert_true(bounds is Vector4)
	if bounds is Vector4:
		var region: Vector4 = bounds
		for cut in expected:
			assert_true(region.x <= cut.x and region.y <= cut.y)
			assert_true(region.z >= cut.z and region.w >= cut.w)
	var actual: Variant = material.get_shader_parameter(&"cutout_rects")
	assert_true(actual is PackedVector4Array)
	if actual is PackedVector4Array:
		assert_eq((actual as PackedVector4Array).slice(0, count), expected)
	assert_eq(
		material.get_shader_parameter(&"town_rect_count"),
		WildsTownEdge.shader_rect_count(_scars.town())
	)
