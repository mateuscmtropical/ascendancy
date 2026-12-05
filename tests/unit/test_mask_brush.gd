extends GutTest
## A pincelada pronta do fogo (features/destruction/mask_brush.gd) deixa a mesma máscara que a conta
## amostra por amostra.

const SIZE: float = 24.0
const BURN: int = BlastGround.BURN_CHANNEL
const HEAT: int = BlastGround.HEAT_CHANNEL
## Raio (m), canal e força: as quatro pinceladas de uma célula de fogo de 1 m (a brasa soma, o
## queimado só sobe: quem decide é o canal).
const STROKES: Array[Array] = [
	[0.9, BURN, 0.3],
	[0.9, HEAT, 1.0],
	[1.2, BURN, 0.9],
	[0.9, HEAT, -1.0],
]
## Duas metades: a conta amostra por amostra.
const HALVES: Array[Vector2i] = [Vector2i(0, 2), Vector2i(1, 2)]


func test_every_stroke_of_the_fire_leaves_the_same_mask() -> void:
	var stamped: BlastGround = _ground()
	var sampled: BlastGround = _ground()

	for stroke in STROKES:
		_paint_cells(stamped, stroke, [BlastGround.WHOLE])
		_paint_cells(sampled, stroke, HALVES)

		assert_eq(stamped._mask, sampled._mask, str(stroke))

	assert_eq(stamped._brushes.size(), STROKES.size(), "usou as pinceladas prontas")
	assert_eq(sampled._brushes.size(), 0)
	assert_gt(stamped.burn_at(Vector3(0.5, 0.0, 0.5)), 0.8)


func test_the_stroke_respects_the_border_and_who_is_kept_clear() -> void:
	var caster: Node3D = add_child_autofree(Node3D.new())
	var ground: BlastGround = _ground()
	var corner: Vector3 = Vector3(SIZE / 2.0 - 0.5, 0.0, SIZE / 2.0 - 0.5)

	ground.keep_clear_of = caster
	ground.keep_clear_radius = 2.0
	ground.scorch(Vector3(1.5, 0.0, 0.5), 1.2, 1.0)
	ground.scorch(corner, 1.2, 1.0)

	assert_eq(ground.burn_at(Vector3(1.5, 0.0, 0.5)), 0.0, "perto dela não queima")
	assert_gt(ground.burn_at(corner), 0.9)
	assert_eq(ground.burn_at(Vector3(SIZE / 2.0, 0.0, SIZE / 2.0 - 0.5)), 0.0, "a borda fica")


func _ground() -> BlastGround:
	var ground: BlastGround = BlastGround.new()

	ground.size = SIZE
	ground.vertices_per_meter = WildsScar.VERTICES_PER_METER
	ground.has_grass = false
	add_child_autofree(ground)

	return ground


## Três células vizinhas, para as pinceladas se cobrirem.
func _paint_cells(ground: BlastGround, stroke: Array, slices: Array[Vector2i]) -> void:
	for spot in 3 * slices.size():
		@warning_ignore("integer_division")
		var center: Vector3 = Vector3(0.5 + spot / slices.size(), 0.0, 0.5)

		ground._paint(center, stroke[0], stroke[1], stroke[2], slices[spot % slices.size()])
