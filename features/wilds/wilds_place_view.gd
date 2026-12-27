class_name WildsPlaceView
extends Node3D
## As peças dos lugares do plano (cidade, posto, acampamento) de um pedaço, na cena: um MultiMesh
## por malha de cada peça (WildsPlaceModels), cada um com o alcance dele e sumiço aos poucos; as
## peças pintadas e as massas de longe, que têm o mesmo material, entram juntas numa malha só por
## alcance. Os
## prédios únicos (loja) entram como modelo inteiro; a sombra só liga nos anéis de perto
## e a colisão (caixas num corpo só) só existe com o pedaço sólido. Os dados vêm de chunk.places.
## O streamer carrega 6 anéis de 64 m (~384 m): alcance maior que isso não tem efeito.

## Como um grupo de peças pintadas entra na sombra.
enum Shade { NONE, CASTS, ONLY }

const FLOATS: int = WildsChunk.TRANSFORM_FLOATS
## A sombra da forma simples fica por dentro da copa inteira: do tamanho dela, escurecia as folhas.
const SHADOW_FIT: Vector3 = Vector3(0.86, 0.9, 0.86)
const WORLD_LAYER: int = 1
const MASS_NAME: String = "FarMass"
## Metros da parede em que a casa de duas malhas troca para a de perto.
const CLOSE_RANGE: float = 24.0
const NOWHERE: Transform3D = Transform3D(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO)

var chunk: WildsChunk

var _shadow_casters: Array[GeometryInstance3D] = []
## A sombra das casas: a massa de longe delas, invisível, no lugar das oito ou dez superfícies.
var _shadow_masses: Array[GeometryInstance3D] = []
## As peças pintadas por [alcance, início do alcance, Shade], e uma peça de cada grupo.
var _painted: Dictionary[Vector3i, WildsPaintedMesh] = {}
var _painted_part: Dictionary[Vector3i, int] = {}
var _scene_bodies: Dictionary[CollisionObject3D, int] = {}
var _body: StaticBody3D
var _is_shadowed: bool = false
## What a blow took down here: Vector2i(part, index) (WildsCampBreakables).
var _gone: Dictionary[Vector2i, bool] = {}
## Vector2i(part, index) -> its box in _body.
var _boxes: Dictionary[Vector2i, CollisionShape3D] = {}
## Peças que ainda não estão na cena (raise_one).
var _unraised: Array[int] = []


## A vista das peças do pedaço; null se ele não tem nenhuma (o caso de quase todo o mundo).
static func build(chunk_data: WildsChunk) -> WildsPlaceView:
	var view: WildsPlaceView = begin(chunk_data)

	while view != null and not view.raise_one():
		pass

	return view


## A vista ainda vazia (ou null): cada raise_one põe uma peça.
static func begin(chunk_data: WildsChunk) -> WildsPlaceView:
	var view: WildsPlaceView

	if chunk_data.places.is_empty():
		return null

	view = WildsPlaceView.new()
	view.chunk = chunk_data
	view.name = "Places"

	if chunk_data.street_map != null:
		WildsRoadMap.show_place(chunk_data.street_map)

	view._unraised.assign(chunk_data.places.keys())

	return view


## Põe mais uma peça ou, com todas postas, desenha mais um grupo das pintadas; verdade no fim.
func raise_one() -> bool:
	if not _unraised.is_empty():
		var part: int = _unraised.pop_front()

		_add_part(part, chunk.places[part])

		return false

	if not _painted.is_empty():
		_draw_painted(_painted.keys()[0])

		return false

	set_shadowed(false)
	set_solid(false)

	return true


func set_shadowed(is_near: bool) -> void:
	var setting: GeometryInstance3D.ShadowCastingSetting = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if is_near
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)

	_is_shadowed = is_near

	for caster in _shadow_casters:
		caster.cast_shadow = setting

	for mass in _shadow_masses:
		mass.visible = is_near


func is_shadowed() -> bool:
	return _is_shadowed


func set_solid(is_solid: bool) -> void:
	for body in _scene_bodies:
		body.collision_layer = _scene_bodies[body] if is_solid else 0

	if is_solid == (_body != null):
		return

	if is_solid:
		_body = _box_body()
		add_child(_body)

		return

	_body.queue_free()
	_body = null
	_boxes.clear()


func is_solid() -> bool:
	return _body != null


## Quantas caixas de colisão o pedaço tem quando sólido.
func box_count() -> int:
	return 0 if _body == null else _body.get_child_count()


## Os desenhos (MultiMesh e modelos inteiros) deste pedaço.
func draws() -> Array[Node]:
	return get_children().filter(func(child: Node) -> bool: return child != _body)


## How many copies of part the chunk was born with.
func count_of(part: int) -> int:
	@warning_ignore("integer_division")
	return chunk.places[part].size() / FLOATS


## Where the copy index of part stands, in the chunk's space.
func place_of(part: int, index: int) -> Transform3D:
	return _transform_at(chunk.places[part], index)


## The copies of part up to reach metres from the foot spot, looked at from above, whatever their
## height (a banner hangs from the top of its pole).
func copies_at(part: int, spot: Vector3, reach: float) -> Array[Vector2i]:
	var found: Array[Vector2i] = []

	if not chunk.places.has(part):
		return found

	for index in count_of(part):
		var away: Vector3 = (place_of(part, index).origin - spot) * Vector3(1.0, 0.0, 1.0)

		if away.length() <= reach:
			found.append(Vector2i(part, index))

	return found


## Takes the copy index of part out of the scene, with its collision and its shadow.
func take_out(part: int, index: int) -> void:
	_gone[Vector2i(part, index)] = true

	for shown in draws():
		if shown.get_meta(&"part", -1) != part:
			continue

		if shown is MultiMeshInstance3D:
			(shown as MultiMeshInstance3D).multimesh.set_instance_transform(index, NOWHERE)
		elif shown.get_meta(&"index", -1) == index:
			_drop_model(shown)

	if _boxes.has(Vector2i(part, index)):
		_body.remove_child(_boxes[Vector2i(part, index)])
		_boxes[Vector2i(part, index)].queue_free()
		_boxes.erase(Vector2i(part, index))


func _drop_model(model: Node) -> void:
	_shadow_casters.assign(
		_shadow_casters.filter(
			func(caster: GeometryInstance3D) -> bool: return not model.is_ancestor_of(caster)
		)
	)

	for body: CollisionObject3D in model.find_children("*", "CollisionObject3D", true, false):
		_scene_bodies.erase(body)

	remove_child(model)
	model.queue_free()


func _add_part(part: int, transforms: PackedFloat32Array) -> void:
	var is_scene: bool = WildsPlaceParts.is_scene(part)

	if WildsPlaceParts.has_far_mass(part):
		_join(WildsPlaceParts.Part.PROXY, WildsPlaceModels.far_mesh_of(part), transforms)

	if WildsPlaceParts.has_far_mass(part) and not is_scene:
		_join(part, WildsPlaceModels.far_mesh_of(part), transforms, Shade.ONLY)

	if is_scene:
		_add_scenes(part, transforms)

		return

	if WildsPlaceParts.spec_of(part).has("painted"):
		var shade: Shade = Shade.CASTS if WildsPlaceParts.has_shadow(part) else Shade.NONE

		_join(part, WildsPlaceModels.meshes_of(part)[0][0], transforms, shade)
		_join_far(part, transforms)

		return

	if WildsPlaceParts.spec_of(part).has("close"):
		_add_two_level_houses(part, transforms)

		return

	for entry: Array in WildsPlaceModels.meshes_of(part):
		_add_multimesh(part, entry[0], _placed(transforms, entry[1]))

	if WildsPlaceParts.spec_of(part).has("distant"):
		_add_part(WildsPlaceParts.spec_of(part)["distant"], transforms)


## Peça pintada com forma simples própria: ela entra de longe e, de perto, só faz a sombra.
func _join_far(part: int, transforms: PackedFloat32Array) -> void:
	if not WildsPlaceParts.spec_of(part).has("far"):
		return

	var far: int = WildsPlaceParts.spec_of(part)["far"]
	var mesh: Mesh = WildsPlaceModels.meshes_of(far)[0][0]

	_join(far, mesh, transforms, Shade.CASTS)
	_join(part, mesh, transforms, Shade.ONLY, SHADOW_FIT)


## Guarda as cópias de uma malha pintada no grupo do alcance e da sombra dela.
func _join(
	part: int,
	mesh: Mesh,
	transforms: PackedFloat32Array,
	shade: Shade = Shade.NONE,
	fit: Vector3 = Vector3.ONE
) -> void:
	var key: Vector3i = Vector3i(
		roundi(WildsPlaceParts.range_of(part)), roundi(WildsPlaceParts.near_of(part)), shade
	)
	var group: WildsPaintedMesh = _painted.get_or_add(key, WildsPaintedMesh.new())

	_painted_part.get_or_add(key, part)

	@warning_ignore("integer_division")
	for index in transforms.size() / FLOATS:
		group.add_copy(
			mesh.get_meta(WildsPaintedMesh.ARRAYS_META),
			_transform_at(transforms, index).scaled_local(fit)
		)


func _draw_painted(key: Vector3i) -> void:
	var shown: MeshInstance3D = MeshInstance3D.new()
	var lists: Dictionary[int, Array] = {Shade.CASTS: _shadow_casters, Shade.ONLY: _shadow_masses}

	shown.mesh = _painted[key].commit()
	shown.name = "Painted_%d_%d_%d" % [key.x, key.y, key.z]

	if _painted_part[key] == WildsPlaceParts.Part.PROXY:
		shown.name = MASS_NAME

	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	if key.z == Shade.ONLY:
		shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY

	if lists.has(key.z):
		lists[key.z].append(shown)

	_fade(shown, _painted_part[key])
	shown.set_meta(&"part", _painted_part[key])
	add_child(shown)
	_painted.erase(key)


func _add_multimesh(part: int, mesh: Mesh, transforms: PackedFloat32Array) -> MultiMeshInstance3D:
	var multimesh: MultiMesh = MultiMesh.new()
	var instance: MultiMeshInstance3D = MultiMeshInstance3D.new()

	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	@warning_ignore("integer_division")
	multimesh.instance_count = transforms.size() / FLOATS
	multimesh.buffer = transforms
	instance.multimesh = multimesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.name = "%s_%d" % [WildsPlaceParts.name_of(part), get_child_count()]
	_fade(instance, part)

	if WildsPlaceParts.has_far_mass(part):
		instance.visibility_range_end = 0.0
		instance.visibility_parent = NodePath("../" + MASS_NAME)

	add_child(instance)
	instance.set_meta(&"part", part)

	if WildsPlaceParts.has_shadow(part) and not WildsPlaceParts.has_far_mass(part):
		_shadow_casters.append(instance)

	return instance


## Casa com duas malhas além da massa de longe: cada uma troca pela sua distância, não pela do
## pedaço, porque a de perto (dezenas de milhares de triângulos) só paga ao lado do jogador.
func _add_two_level_houses(part: int, transforms: PackedFloat32Array) -> void:
	var size: Vector3 = WildsPlaceParts.size_of(part)
	var reach: float = CLOSE_RANGE + Vector2(size.x, size.z).length() * 0.5

	@warning_ignore("integer_division")
	for index in transforms.size() / FLOATS:
		var placed: Transform3D = _transform_at(transforms, index)

		for entry: Array in WildsPlaceModels.close_meshes_of(part):
			_add_house(part, entry, placed).visibility_range_end = reach

		for entry: Array in WildsPlaceModels.meshes_of(part):
			_add_house(part, entry, placed).visibility_range_begin = reach


func _add_house(part: int, entry: Array, placed: Transform3D) -> MeshInstance3D:
	var shown: MeshInstance3D = MeshInstance3D.new()

	shown.mesh = entry[0]
	shown.transform = placed * entry[1]
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shown.name = "%s_%d" % [WildsPlaceParts.name_of(part), get_child_count()]
	shown.visibility_parent = NodePath("../" + MASS_NAME)
	shown.set_meta(&"part", part)
	add_child(shown)

	return shown


func _add_scenes(part: int, transforms: PackedFloat32Array) -> void:
	@warning_ignore("integer_division")
	for index in transforms.size() / FLOATS:
		var model: Node3D = WildsPlaceModels.scene_of(part).instantiate()

		model.transform = _transform_at(transforms, index)
		model.set_meta(&"part", part)
		model.set_meta(&"index", index)
		add_child(model)

		for shown: GeometryInstance3D in model.find_children(
			"*", "GeometryInstance3D", true, false
		):
			_fade(shown, part)
			_shadow_casters.append(shown)

		for body: CollisionObject3D in model.find_children("*", "CollisionObject3D", true, false):
			_scene_bodies[body] = body.collision_layer


## Alcance da peça (do meio do pedaço) com sumiço aos poucos. A massa de longe entra de uma vez, e a
## casa só aparece quando ela sai (visibility_parent): trocar aos poucos deixava a casa de vidro. A
## árvore de longe já está lá quando a de perto começa a sumir: senão ficava só o fantasma dela.
static func _fade(shown: GeometryInstance3D, part: int) -> void:
	var near: float = WildsPlaceParts.near_of(part)
	var margin: float = WildsPlaceParts.fade_of(part)

	shown.visibility_range_end = WildsPlaceParts.range_of(part) + WildsChunk.SIZE * 0.5
	shown.visibility_range_end_margin = margin
	shown.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF

	if near > 0.0:
		shown.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		shown.visibility_range_begin = near + WildsChunk.SIZE * 0.5
		shown.visibility_range_begin_margin = margin

		if part != WildsPlaceParts.Part.PROXY:
			shown.visibility_range_begin -= margin
			shown.visibility_range_begin_margin = 0.0


## As transformações com a malha no lugar dela dentro do modelo (a maioria já está na origem).
static func _placed(transforms: PackedFloat32Array, inside: Transform3D) -> PackedFloat32Array:
	var placed: PackedFloat32Array = PackedFloat32Array()

	if inside.is_equal_approx(Transform3D.IDENTITY):
		return transforms

	@warning_ignore("integer_division")
	for index in transforms.size() / FLOATS:
		var whole: Transform3D = _transform_at(transforms, index) * inside

		(
			placed
			. append_array(
				[
					whole.basis.x.x,
					whole.basis.y.x,
					whole.basis.z.x,
					whole.origin.x,
					whole.basis.x.y,
					whole.basis.y.y,
					whole.basis.z.y,
					whole.origin.y,
					whole.basis.x.z,
					whole.basis.y.z,
					whole.basis.z.z,
					whole.origin.z,
				]
			)
		)

	return placed


static func _transform_at(transforms: PackedFloat32Array, index: int) -> Transform3D:
	var at: int = index * FLOATS
	var basis: Basis = Basis(
		Vector3(transforms[at], transforms[at + 4], transforms[at + 8]),
		Vector3(transforms[at + 1], transforms[at + 5], transforms[at + 9]),
		Vector3(transforms[at + 2], transforms[at + 6], transforms[at + 10])
	)

	return Transform3D(basis, Vector3(transforms[at + 3], transforms[at + 7], transforms[at + 11]))


## Um corpo só com uma caixa por peça sólida (muro, casa, tenda, torre).
func _box_body() -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()

	body.name = "Body"
	body.collision_layer = WORLD_LAYER
	body.collision_mask = 0
	body.set_meta(GroundSurface.META_NAME, GroundSurface.Kind.STONE)

	for part: int in chunk.places:
		_add_boxes(body, part, chunk.places[part])

	return body


func _add_boxes(body: StaticBody3D, part: int, transforms: PackedFloat32Array) -> void:
	var collider: Array[Vector3] = WildsPlaceParts.collider_of(part)

	if collider[0] == Vector3.ZERO:
		return

	@warning_ignore("integer_division")
	for index in transforms.size() / FLOATS:
		var placed: Transform3D = _transform_at(transforms, index)
		var scale: Vector3 = placed.basis.get_scale()
		var shape_node: CollisionShape3D = CollisionShape3D.new()
		var shape: BoxShape3D = BoxShape3D.new()

		if _gone.has(Vector2i(part, index)):
			continue

		shape.size = collider[0] * scale
		shape_node.shape = shape
		shape_node.transform = Transform3D(placed.basis.orthonormalized(), placed * collider[1])
		body.add_child(shape_node)
		_boxes[Vector2i(part, index)] = shape_node
