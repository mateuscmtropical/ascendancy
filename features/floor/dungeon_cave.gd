class_name DungeonCave
extends RefCounted
## O que só as masmorras cavadas no morro têm, lido da planta: o escuro de dentro (sondas que trocam
## o ambiente do céu por um tom baixo, DARK), a água parada (WATER) e as quedas d'água (FALLS).

const WATER: Material = preload("res://art/materials/water.tres")
const FALL: ShaderMaterial = preload("res://art/materials/water_curtain.tres")
## Metros em que o ambiente de dentro se mistura com o de fora, na borda de cada sonda.
const PROBE_BLEND: float = 2.5


static func dress(place: Node3D, constants: Dictionary) -> void:
	for room: Array in constants.get("DARK", []):
		place.add_child(_probe(room))

	for pool: Array in constants.get("WATER", []):
		place.add_child(_pool(pool))

	for fall: Array in constants.get("FALLS", []):
		place.add_child(_fall(fall))


## room: [caixa, cor do ambiente, força].
static func _probe(room: Array) -> ReflectionProbe:
	var probe: ReflectionProbe = ReflectionProbe.new()
	var box: AABB = room[0]

	probe.name = "Dark"
	probe.position = box.get_center()
	probe.size = box.size
	probe.interior = true
	probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	probe.ambient_color = room[1]
	probe.ambient_color_energy = room[2]
	probe.blend_distance = PROBE_BLEND
	probe.cull_mask = 0
	probe.update_mode = ReflectionProbe.UPDATE_ONCE

	return probe


## pool: [meio da superfície, tamanho (x, z)].
static func _pool(pool: Array) -> MeshInstance3D:
	var surface: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()

	plane.size = pool[1]
	surface.name = "Water"
	surface.mesh = plane
	surface.material_override = WATER
	surface.position = pool[0]
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	return surface


## fall: [alto da queda, altura, largura, giro em graus].
static func _fall(fall: Array) -> MeshInstance3D:
	var sheet: MeshInstance3D = MeshInstance3D.new()
	var quad: QuadMesh = QuadMesh.new()
	var look: ShaderMaterial = FALL.duplicate()

	quad.size = Vector2(fall[2], fall[1])
	look.set_shader_parameter(&"stream_length_meters", fall[1])
	sheet.name = "Fall"
	sheet.mesh = quad
	sheet.material_override = look
	sheet.position = fall[0] - Vector3.UP * fall[1] * 0.5
	sheet.rotation_degrees.y = fall[3]
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	return sheet
