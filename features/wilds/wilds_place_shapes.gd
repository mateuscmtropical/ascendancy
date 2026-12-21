class_name WildsPlaceShapes
extends RefCounted
## Monta a malha das peças de WildsPlaceForms: cada forma com a cor no vértice, tudo numa malha só
## (WildsPaintedMesh). Origem no meio da base; o cordão de bandeirinhas, no meio da linha dos nós.
## O que pede escultura (feno, mercadoria, flor, pinheiro) vem de um glTF com a cor no vértice
## (tools_src/build_village_goods.py) e entra na mesma malha.

const SCULPTED_FOLDER: String = "res://art/town/village_goods/"

const ROUND_SIDES: int = 10
const BALL_RINGS: int = 4
## Cordão de bandeirinhas: quantas, o passo entre elas e quanto o meio dele cai.
const FLAGS: int = 9
const FLAG_STEP: float = 0.9
const FLAG_SIZE: Vector3 = Vector3(0.34, 0.42, 0.03)
const FLAG_COLORS: Array[Color] = [
	WildsPlaceForms.RED_CLOTH,
	WildsPlaceForms.LINEN,
	WildsPlaceForms.BLUE_CLOTH,
	WildsPlaceForms.HAY
]
const SAG: float = 0.5


static func mesh_of(shape: StringName) -> ArrayMesh:
	var painted: WildsPaintedMesh = WildsPaintedMesh.new()

	if is_sculpted(shape):
		_add_sculpted(painted, load(sculpted_path(shape)))

	else:
		for form: Array in _forms_of(shape):
			_add_form(painted, form)

	return painted.commit(true)


static func is_sculpted(shape: StringName) -> bool:
	return shape != &"bunting" and not WildsPlaceForms.FORMS.has(shape)


static func sculpted_path(shape: StringName) -> String:
	return SCULPTED_FOLDER + shape + ".gltf"


static func _add_sculpted(painted: WildsPaintedMesh, scene: PackedScene) -> void:
	var model: Node = scene.instantiate()
	var shown: MeshInstance3D = model.find_children("*", "MeshInstance3D", true, false)[0]

	painted.add_surface(
		shown.mesh.surface_get_arrays(0),
		Transform3D.IDENTITY,
		WildsPaintedMesh.tint_of(Color.WHITE)
	)
	model.free()


static func _forms_of(shape: StringName) -> Array:
	return _bunting() if shape == &"bunting" else WildsPlaceForms.FORMS[shape]


static func _bunting() -> Array:
	var forms: Array = []

	for index in FLAGS:
		var along: float = (index - (FLAGS - 1) * 0.5) * FLAG_STEP
		var share: float = along / (FLAGS * FLAG_STEP * 0.5)
		var drop: float = SAG * (share * share - 1.0)
		var lean: float = rad_to_deg(atan(2.0 * SAG * share / (FLAGS * FLAG_STEP * 0.5)))
		var flag: Vector3 = Vector3(along, drop - FLAG_SIZE.y * 0.5, 0.0)

		forms.append(
			[
				WildsPlaceForms.Form.BOX,
				Vector3(FLAG_STEP * 1.02, 0.03, 0.03),
				Vector3(along, drop, 0.0),
				WildsPlaceForms.DARK_WOOD,
				Vector3(0.0, 0.0, lean)
			]
		)
		forms.append(
			[
				WildsPlaceForms.Form.PRISM,
				FLAG_SIZE,
				flag,
				FLAG_COLORS[index % FLAG_COLORS.size()],
				Vector3(180.0, 0.0, 0.0)
			]
		)

	return forms


static func _add_form(painted: WildsPaintedMesh, form: Array) -> void:
	var degrees: Vector3 = form[4] if form.size() > 4 else Vector3.ZERO
	var turn: Basis = Basis.from_euler(degrees * PI / 180.0)
	var tint: Color = WildsPaintedMesh.tint_of(form[3])

	painted.add_surface(
		_primitive_of(form[0]).get_mesh_arrays(),
		Transform3D(turn * Basis.from_scale(form[1]), form[2]),
		tint
	)


## A forma de lado 1, com o meio na origem.
static func _primitive_of(form: WildsPlaceForms.Form) -> PrimitiveMesh:
	var makers: Dictionary[WildsPlaceForms.Form, Callable] = {
		WildsPlaceForms.Form.BOX: BoxMesh.new,
		WildsPlaceForms.Form.PRISM: PrismMesh.new,
		WildsPlaceForms.Form.CYLINDER: _round.bind(0.5),
		WildsPlaceForms.Form.CONE: _round.bind(0.0),
		WildsPlaceForms.Form.BALL: _ball,
	}

	return makers[form].call()


static func _round(top_radius: float) -> CylinderMesh:
	var mesh: CylinderMesh = CylinderMesh.new()

	mesh.height = 1.0
	mesh.bottom_radius = 0.5
	mesh.top_radius = top_radius
	mesh.radial_segments = ROUND_SIDES
	mesh.rings = 1

	return mesh


static func _ball() -> SphereMesh:
	var mesh: SphereMesh = SphereMesh.new()

	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 8
	mesh.rings = BALL_RINGS - 1

	return mesh
