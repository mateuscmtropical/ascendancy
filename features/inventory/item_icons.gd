class_name ItemIcons
extends Node
## Cada item vira um ícone uma vez: o modelo num SubViewport transparente com mundo próprio, de
## frente, câmera ortogonal justa na caixa do modelo e luz quente de cima (o "render" do Genshin).

const ICON_SIZE: Vector2i = Vector2i(256, 256)
const FRAME_MARGIN: float = 1.15
## Arma deitada na diagonal, ponta para cima e para a direita, como nos cartões de arma.
const WEAPON_TILT: Vector3 = Vector3(0.0, 0.35, -0.75)
const MATERIAL_TILT: Vector3 = Vector3(0.35, 0.5, 0.0)
## Roupa de frente, um pouco virada, como no manequim de uma loja.
const APPAREL_TILT: Vector3 = Vector3(0.1, 0.45, 0.0)
const TILT_BY_TAB: Dictionary[ItemCatalog.Tab, Vector3] = {
	ItemCatalog.Tab.WEAPONS: WEAPON_TILT,
	ItemCatalog.Tab.APPAREL: APPAREL_TILT,
}
## Luvas vêm nas duas mãos abertas em T: de lado, uma cobre a outra e o par enche o ícone.
const TILT_BY_SLOT: Dictionary[ItemCatalog.Slot, Vector3] = {
	ItemCatalog.Slot.HANDS: Vector3(0.1, 1.4, 0.0),
}

var _textures: Dictionary[StringName, Texture2D] = {}


## Um ícone por tipo: a peça sorteada usa o do tipo dela (as estrelas vêm na cor do cartão).
func icon_for(rolled_item: StringName) -> Texture2D:
	var item: StringName = GearRoll.kind_of(rolled_item)
	var info: Dictionary = ItemCatalog.ITEMS[item]
	var viewport: SubViewport
	var model: Node3D

	if _textures.has(item):
		return _textures[item]

	viewport = SubViewport.new()
	model = load(info["model"]).instantiate()

	viewport.size = ICON_SIZE
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(viewport)
	viewport.add_child(model)
	model.rotation = TILT_BY_SLOT.get(
		info.get("slot", ItemCatalog.Slot.NONE), TILT_BY_TAB.get(info["tab"], MATERIAL_TILT)
	)
	_light_and_frame(viewport, _bounds_of(model))
	_textures[item] = viewport.get_texture()

	return _textures[item]


func _bounds_of(model: Node3D) -> AABB:
	var bounds: AABB = AABB()
	var meshes: Array[Node] = model.find_children("*", "MeshInstance3D", true, false)

	for mesh in meshes:
		var visual: MeshInstance3D = mesh
		var box: AABB = visual.global_transform * visual.get_aabb()

		bounds = box if bounds.size.is_zero_approx() else bounds.merge(box)

	return bounds


func _light_and_frame(viewport: SubViewport, bounds: AABB) -> void:
	var camera: Camera3D = Camera3D.new()
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	var world: WorldEnvironment = WorldEnvironment.new()
	var environment: Environment = Environment.new()
	var center: Vector3 = bounds.get_center()

	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = maxf(bounds.size.x, bounds.size.y) * FRAME_MARGIN
	camera.position = center + Vector3(0.0, 0.0, bounds.size.z + 2.0)
	viewport.add_child(camera)
	sun.rotation = Vector3(-0.8, 0.5, 0.0)
	sun.light_color = Color(1.0, 0.95, 0.85)
	viewport.add_child(sun)
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.75, 0.8, 0.95)
	environment.ambient_light_energy = 0.9
	world.environment = environment
	viewport.add_child(world)
