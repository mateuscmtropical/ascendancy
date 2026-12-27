extends SceneTree
## Assinaturas A/B do mundo jogável: comparar na mesma plataforma, Godot e semente.
## RGB do chão, orientações de galhos e material de pedras são visuais e não entram no contrato.

const TRANSFORM_STRIDE := 12  # Formato de três linhas de 4 floats do MultiMesh.
const WORLD_SEED := 20261128
const CELLS: Array[Vector2i] = [
	Vector2i(-14, -2),  # margem oeste da lagoa do mirante
	Vector2i(-13, -2),  # bacia e saída da lagoa
	Vector2i(-5, -7),  # margem de rio
	Vector2i(-2, -1),  # portão oeste da cidade inicial
	Vector2i(1, -1),  # portão leste, rua e beira dos campos
	Vector2i(1, -7),  # controle de terra seca
]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# Com --script, carregue as classes do jogo após os autoloads, não na compilação deste entrypoint.
	var clearing: Variant = load("res://world/wilds_clearing.gd").hub_default()
	var terrain: Variant = load("res://world/wilds_terrain.gd").new(WORLD_SEED, 0, clearing)
	var builder: Variant = load("res://world/wilds_chunk_builder.gd")
	var cells := {}

	for cell: Vector2i in CELLS:
		var chunk: Variant = builder.build(terrain, cell)
		cells["%d,%d" % [cell.x, cell.y]] = _contract(chunk)

	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		printerr("Expected a new output filename")
		quit(2)
		return

	var file := FileAccess.open(args[0], FileAccess.WRITE)
	if file == null:
		printerr("Cannot open output file for contract")
		quit(2)
		return

	file.store_string(JSON.stringify({"seed": WORLD_SEED, "cells": cells}))
	file.close()
	quit()


func _sum(bytes: PackedByteArray) -> String:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	if not bytes.is_empty():
		context.update(bytes)
	return context.finish().hex_encode()


func _groups(groups: Dictionary, origins_only: bool) -> Dictionary:
	var result := {}
	for kind: int in groups:
		var data: PackedFloat32Array = groups[kind]
		var payload: PackedByteArray

		if origins_only:
			var locations := PackedVector3Array()
			for offset in range(0, data.size(), TRANSFORM_STRIDE):
				locations.append(Vector3(data[offset + 3], data[offset + 7], data[offset + 11]))
			payload = locations.to_byte_array()
		else:
			payload = data.to_byte_array()

		@warning_ignore("integer_division")
		result[str(kind)] = [data.size() / TRANSFORM_STRIDE, _sum(payload)]
	return result


func _contract(chunk: Variant) -> Dictionary:
	var coverage := PackedFloat32Array()
	for color: Color in chunk.colors:
		coverage.append(color.a)

	var steps := PackedVector3Array()
	var spots: Array = chunk.low_obstacles.keys()
	spots.sort()
	for spot: Vector2 in spots:
		steps.append(Vector3(spot.x, chunk.low_obstacles[spot], spot.y))

	return {
		"heights": _sum(chunk.heights.to_byte_array()),
		"ground_points": _sum(chunk.vertices.to_byte_array()),
		"ground_normals": _sum(chunk.normals.to_byte_array()),
		"ground_triangles": _sum(chunk.indices.to_byte_array()),
		"collision": _sum(chunk.collision_heights.to_byte_array()),
		"wetness_and_bare_ground": _sum(coverage.to_byte_array()),
		"roads": _sum(chunk.roads),
		"obstacle_count": chunk.obstacles.size(),
		"obstacles_x_radius_z": _sum(chunk.obstacles.to_byte_array()),
		"obstacle_feet": _sum(chunk.obstacle_feet.to_byte_array()),
		"climbable_steps": _sum(steps.to_byte_array()),
		"water_vertex_count": chunk.water_vertices.size(),
		"water_points": _sum(chunk.water_vertices.to_byte_array()),
		"water_triangles": _sum(chunk.water_indices.to_byte_array()),
		"water_flow": _sum(chunk.water_colors.to_byte_array()),
		"flora_counts_and_origins": _groups(chunk.flora, true),
		"fruit_transforms": _groups(chunk.fruit, false),
		"building_transforms": _groups(chunk.places, false),
	}
