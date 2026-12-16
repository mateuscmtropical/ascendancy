extends GutTest
## O talho do corte (WildsScarGround.cut_trench) varre só as amostras debaixo da pegada da lâmina,
## e o chão sai igual, amostra por amostra, ao de varrer o chão inteiro: é o mesmo talho com menos
## conta (o corte riscado gastava 379 ms de script em 105 fatias; ver BASTAO_magias_perf).

const SIZE: float = 48.0
const SLOPE_RISE: float = 20.0
const HALF_WIDTH: float = 3.0
const BLADE_LENGTH: float = 30.0
## Trecho do tamanho dos que o corte manda (CleaveSpell.SEGMENT_LENGTH) com a lâmina larga do risco.
const SEGMENT_LENGTH: float = 5.5
const WIDE_HALF_WIDTH: float = 12.0
## Rumo, altura de saída, inclinação (graus) e meia largura de cada lâmina conferida.
const BLADES: Array[Array] = [
	[Vector3(0.0, 0.0, 1.0), 2.0, 0.0, HALF_WIDTH],
	[Vector3(0.0, 0.0, 1.0), 2.0, 30.0, HALF_WIDTH],
	[Vector3(0.0, 0.0, 1.0), 4.0, -55.0, WIDE_HALF_WIDTH],
	[Vector3(0.6, 0.0, 1.0), 3.0, 20.0, HALF_WIDTH],
	[Vector3(-1.0, 0.0, 0.3), 6.0, 80.0, WIDE_HALF_WIDTH],
	[Vector3(0.0, -0.3, 1.0), 10.0, 0.0, HALF_WIDTH],
	[Vector3(0.4, -0.2, 1.0), 12.0, 89.0, WIDE_HALF_WIDTH],
	[Vector3(0.3, 0.15, 1.0), 1.0, -40.0, WIDE_HALF_WIDTH],
	[Vector3(0.6, 0.0, 1.0), 3.0, 0.0, HALF_WIDTH],
]
## A lâmina de BLADES deitada e sem inclinação que corre na diagonal da grade: fora da faixa dela
## nem a vala alcança.
const LEVEL_DIAGONAL_BLADE: int = 8
## Resumo das alturas do chão depois do talho de cada lâmina de BLADES (_digest).
const DUG_DIGESTS: PackedStringArray = [
	"21717320795db618",
	"dcedbbbd97c9bde7",
	"6975d6611d7942f5",
	"4766c44243aa56fa",
	"5b6db2827baa1eac",
	"2e36f297a1ecf1b1",
	"d9a5c558ccae773b",
	"a251ae3ef8c97ba3",
	"fbb624c2638790b4",
]


func test_the_swept_trench_is_the_same_ground_as_sweeping_every_sample() -> void:
	for blade_index in BLADES.size():
		var ground: WildsScarGround = _ground()
		var blade: Impact = _blade(blade_index)
		var flat: PackedFloat32Array = ground._heights.duplicate()
		var expected: PackedFloat32Array = _dug_everywhere(ground, blade)

		ground.cut_trench(blade, blade)

		assert_gt(_differing(expected, flat), 0, "a lâmina %d cava alguma coisa" % blade_index)
		assert_eq(_differing(ground._heights, expected), 0, "o mesmo chão (%d)" % blade_index)


## O que é igual para o trecho inteiro sai do laço das amostras (TrenchBlade): o chão cavado é o
## mesmo, byte a byte, de quando cada amostra refazia os eixos da lâmina (resumos tirados do código
## de antes, commit 37cf46a0), com a lâmina inteira e com um trecho de um corte de três lâminas.
func test_the_prepared_blade_digs_byte_for_byte_the_same_trench() -> void:
	for blade_index in BLADES.size():
		var ground: WildsScarGround = _ground()
		var whole: Impact = _blade(blade_index)
		var segment: Impact

		whole.parts = [_blade(0), _blade(blade_index), _blade(5)]
		segment = _segment_of(whole, 11.0)
		segment.parts = whole.parts
		ground.cut_trench(_blade(blade_index), _blade(blade_index))
		ground.cut_trench(segment, whole)

		assert_eq(_digest(ground._heights), DUG_DIGESTS[blade_index], "lâmina %d" % blade_index)


## Na encosta o talho pintava de terra queimada metade das amostras do quadrado em volta da lâmina
## que ela nem tocava: a altura voltava arredondada de um Vector3 e ficava um décimo de mícron
## abaixo do chão, o bastante para contar como cavada.
func test_ground_the_blade_never_reaches_is_neither_dug_nor_burnt() -> void:
	var ground: WildsScarGround = _ground()
	var blade: Impact = _blade(LEVEL_DIAGONAL_BLADE)
	var per_side: int = ground._samples_per_side
	var before: PackedFloat32Array = ground._heights.duplicate()
	var touched_outside: int = 0

	ground.cut_trench(blade, blade)

	for index in per_side * per_side:
		@warning_ignore("integer_division")
		var sample: Vector2 = Vector2(index % per_side, index / per_side)
		var point: Vector2 = sample / ground.vertices_per_meter - Vector2.ONE * SIZE / 2.0
		var burn: int = ground._mask[index * BlastGround.MASK_CHANNELS + BlastGround.BURN_CHANNEL]
		var is_touched: bool = burn > 0 or ground._heights[index] != before[index]
		var is_under_blade: bool = CutTrench.blade_at(blade, point).x != INF

		touched_outside += int(is_touched and not is_under_blade)

	assert_eq(touched_outside, 0, "fora da faixa da lâmina nada muda")
	assert_gt(_differing(ground._heights, before), 100, "e dentro dela o talho abre")


func test_each_segment_of_a_wide_blade_sweeps_only_what_lies_under_it() -> void:
	var ground: WildsScarGround = _ground()
	var segment: Impact = _segment_of(_blade(2), 11.0)
	var footprint: Rect2 = CutTrench.footprint(segment)
	var margin: Vector2 = Vector2.ONE * WildsScarArea.SWEEP_MARGIN
	var samples: Vector2 = footprint.size * ground.vertices_per_meter + margin
	var middle: Vector3 = Vector3(footprint.get_center().x, 0.0, footprint.get_center().y)
	var square: Rect2i = ground._sample_area(
		ground._sample_position(middle), footprint.size.length() / 2.0
	)
	var swept: Rect2i = ground.trench_area(segment)

	assert_gt(swept.get_area(), 0)
	assert_lte(float(swept.get_area()), samples.x * samples.y, "só a pegada, com a folga")
	assert_lt(swept.get_area(), square.get_area() * 0.6, "bem menos que o quadrado de antes")


func test_a_small_sweep_takes_fewer_frame_slices() -> void:
	assert_eq(WildsScarArea.slices_of(0.0).size(), 1, "sempre uma faixa, para o chão subir")
	assert_eq(WildsScarArea.slices_of(WildsScarArea.SAMPLES_PER_SLICE).size(), 1)
	assert_eq(WildsScarArea.slices_of(WildsScarArea.SAMPLES_PER_SLICE * 2.5).size(), 3)
	assert_eq(WildsScarArea.slices_of(2500.0)[2], Vector2i(2, 3))


## O talho de blade cavado em todas as amostras do chão (menos a fileira da borda, que emenda com
## o chão em volta): a conta de cut_trench sem escolher onde varrer.
func _dug_everywhere(ground: WildsScarGround, blade: Impact) -> PackedFloat32Array:
	var per_side: int = ground._samples_per_side
	var heights: PackedFloat32Array = ground._heights.duplicate()
	var corner: Vector2 = -Vector2.ONE * SIZE / 2.0

	for index in per_side * per_side:
		@warning_ignore("integer_division")
		var sample: Vector2i = Vector2i(index % per_side, index / per_side)
		var meters: Vector2 = Vector2(sample) / ground.vertices_per_meter
		var base: float = ground.relief.height_at(meters)
		var height: float = base + heights[index]
		var rough: float = CraterProfile.roughness(sample, ground.vertices_per_meter)
		var dug: float = CutTrench.dug_height(blade, blade, corner + meters, height, rough)
		var is_inside: bool = Rect2i(1, 1, per_side - 2, per_side - 2).has_point(sample)

		if is_inside and dug < height:
			heights[index] = dug - base

	return heights


func _digest(heights: PackedFloat32Array) -> String:
	var bytes: String = heights.to_byte_array().hex_encode()

	return bytes.sha256_text().left(16)


## Em quantas amostras os dois chãos diferem (comparação exata).
func _differing(heights: PackedFloat32Array, other: PackedFloat32Array) -> int:
	var count: int = 0

	for index in heights.size():
		count += int(heights[index] != other[index])

	return count


## O trecho de whole que começa a along metros da saída dela.
func _segment_of(whole: Impact, along: float) -> Impact:
	var start: Vector3 = whole.origin + whole.direction * along
	var segment: Impact = Impact.new(start, whole.direction, whole.radius, 3000.0, SEGMENT_LENGTH)

	segment.half_width = whole.half_width
	segment.roll = whole.roll
	segment.whole = whole

	return segment


func _blade(index: int) -> Impact:
	var start: Vector3 = Vector3(0.0, BLADES[index][1], -15.0)
	var blade: Impact = Impact.new(start, BLADES[index][0], 0.7, 3000.0, BLADE_LENGTH)

	blade.roll = deg_to_rad(BLADES[index][2])
	blade.half_width = BLADES[index][3]

	return blade


## Encosta que sobe para +Z e para +X, com uma dobra no meio.
func _ground() -> WildsScarGround:
	var ground: WildsScarGround = WildsScarGround.new()
	var heights: PackedFloat32Array = [0.0, 3.0, 6.0, 4.0, 9.0, 11.0, SLOPE_RISE, 14.0, SLOPE_RISE]

	ground.size = SIZE
	ground.vertices_per_meter = 2.0
	ground.has_grass = false
	ground.relief = GroundRelief.new(heights, SIZE / 2.0, 3)

	return add_child_autofree(ground)
