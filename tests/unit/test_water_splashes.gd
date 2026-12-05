extends GutTest
## Tamanho do respingo pela força da batida e o teto de emissores (WaterSplashes).


func test_size_grows_with_strength() -> void:
	assert_eq(WaterSplashes.size_of(0.1), WaterSplashes.Size.DROPLETS)
	assert_eq(WaterSplashes.size_of(1.2), WaterSplashes.Size.SPLASH)
	assert_eq(WaterSplashes.size_of(2.5), WaterSplashes.Size.PLUNGE)
	assert_eq(WaterSplashes.size_of(WaterHits.MAX_STRENGTH), WaterSplashes.Size.COLUMN)


func test_many_splashes_never_add_emitters() -> void:
	var splashes: WaterSplashes = add_child_autofree(WaterSplashes.new())
	var before: int = splashes.get_child_count()

	for index in 60:
		splashes.splash(Vector3(index, 0.0, 0.0), float(index % 4))

	splashes.blast_effects(Vector3.ZERO, true, 1500.0)

	assert_eq(splashes.get_child_count(), before, "o custo tem teto: emissores reaproveitados")
	assert_eq(before, WaterSplashes.DROP_POOL_SIZE + WaterSplashes.MIST_POOL_SIZE)
