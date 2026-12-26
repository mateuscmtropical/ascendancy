extends SceneTree
## Relevo do andar inteiro numa grade, para o traçador de estradas (tools_src/plan_roads.py):
## escreve <saída>.bin (float32 por casa, linha por linha: altura, serra 0 a 1, mata 0 a 1, água
## 0 ou 1) e <saída>.json (lado, metros por casa, trechos de rio com largura e nível, lugares do
## plano).

const STEP: float = 20.0


func _initialize() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var terrain: WildsTerrain = WildsTerrain.new(Wilds.DEFAULT_SEED, 0, WildsClearing.hub_default())
	var half: float = WildsTerrain.WORLD_HALF_SIZE
	var side: int = int(half * 2.0 / STEP) + 1
	var cells: PackedFloat32Array = PackedFloat32Array()
	var binary: FileAccess = FileAccess.open(out + ".bin", FileAccess.WRITE)
	var strips: PackedFloat32Array = terrain.rivers.water_strips_in(
		Rect2(-half, -half, half * 2.0, half * 2.0)
	)

	for index in side * side:
		@warning_ignore("integer_division")
		var x: float = (index % side) * STEP - half
		@warning_ignore("integer_division")
		var z: float = (index / side) * STEP - half

		(
			cells
			. append_array(
				[
					terrain.height_at(x, z),
					terrain.mountain_share(x, z),
					terrain.forest_share(x, z),
					float(terrain.is_water_at(x, z)),
				]
			)
		)

	binary.store_buffer(cells.to_byte_array())
	binary.close()

	(
		FileAccess
		. open(out + ".json", FileAccess.WRITE)
		. store_string(
			(
				JSON
				. stringify(
					{
						"side": side,
						"step": STEP,
						"half": half,
						"strip_floats": WildsRivers.STRIP_FLOATS,
						"strips": Array(strips),
						"lake_water": terrain.great_lake.water,
						"places": terrain.clearing.pads.places.map(_place_entry),
					}
				)
			)
		)
	)
	print("SURVEY %d x %d, %d strips" % [side, side, strips.size() / WildsRivers.STRIP_FLOATS])
	quit()


func _place_entry(place: WildsPlace) -> Dictionary:
	return {
		"name": place.name,
		"kind": WildsPlace.Kind.keys()[place.kind],
		"x": place.center.x,
		"z": place.center.y,
		"core": place.core_half,
		"clear": place.clear_half,
		"ring": place.ring,
		"level": place.levels[0],
	}
