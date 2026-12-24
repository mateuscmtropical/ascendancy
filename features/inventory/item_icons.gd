class_name ItemIcons
extends Node
## Cada item vira um ícone uma vez: o modelo num SubViewport transparente com mundo próprio, de
## frente, câmera ortogonal justa na caixa do modelo e luz quente de cima (o "render" do Genshin).
## O ícone nasce vazio e o modelo chega depois: uma thread lê o arquivo (o do caixote leva 0,6 s) e
## cada quadro monta um só, senão o saque de uma explosão travava o estouro.

## Chegou a imagem de mais um ícone (quem desenha à mão, sem TextureRect, redesenha).
signal picture_taken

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
	# A necklace hangs facing us; a ring leans over to show its stone.
	ItemCatalog.Slot.NECKLACE: Vector3(0.0, 0.25, 0.0),
	ItemCatalog.Slot.RING: Vector3(0.6, 0.45, 0.0),
}

## What glass, metal and glaze mirror: a pale window above, a warm horizon, a dark table below.
const MIRROR_TOP: Color = Color(0.72, 0.84, 1.0)
const MIRROR_HORIZON: Color = Color(1.0, 0.95, 0.86)
const MIRROR_TABLE: Color = Color(0.2, 0.17, 0.2)

## One for every icon: the mirror is drawn once, not once per item.
static var _mirror: Sky

var _textures: Dictionary[StringName, AtlasTexture] = {}
## Ícones à espera do modelo, o mais antigo na frente, e o que a thread está lendo (0: nenhum).
var _waiting: Array[StringName] = []
var _task: int = 0
var _model: PackedScene


func _ready() -> void:
	# As telas param o jogo enquanto estão abertas.
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)


func _process(_delta: float) -> void:
	if not OwnThreads.is_done(_task):
		return

	OwnThreads.wait_for(_task)
	_task = 0
	_take_picture(_waiting.pop_front(), _model)
	_model = null
	_load_next()


func _exit_tree() -> void:
	OwnThreads.wait_for(_task)


## Um ícone por tipo: a peça sorteada usa o do tipo dela (as estrelas vêm na cor do cartão).
func icon_for(rolled_item: StringName) -> Texture2D:
	var item: StringName = GearRoll.kind_of(rolled_item)
	var icon: AtlasTexture

	if _textures.has(item):
		return _textures[item]

	# Vazio até ter a imagem: montar o SubViewport já aqui esperava a thread de desenho.
	icon = AtlasTexture.new()
	icon.region = Rect2(Vector2.ZERO, ICON_SIZE)
	_textures[item] = icon
	_waiting.append(item)

	if _task == 0:
		_load_next()

	return icon


## Ainda falta modelo em algum ícone já pedido?
func is_busy() -> bool:
	return not _waiting.is_empty()


func _load_next() -> void:
	set_process(is_busy())

	if is_busy():
		_task = OwnThreads.start(_load.bind(ItemCatalog.info(_waiting[0])["model"]))


## Na thread.
func _load(path: String) -> void:
	_model = load(path)


func _take_picture(item: StringName, scene: PackedScene) -> void:
	var info: Dictionary = ItemCatalog.info(item)
	var viewport: SubViewport = SubViewport.new()
	var model: Node3D = scene.instantiate()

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
	_textures[item].atlas = viewport.get_texture()
	picture_taken.emit()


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
	var world: WorldEnvironment = WorldEnvironment.new()
	var environment: Environment = Environment.new()
	var center: Vector3 = bounds.get_center()

	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = maxf(bounds.size.x, bounds.size.y) * FRAME_MARGIN
	camera.position = center + Vector3(0.0, 0.0, bounds.size.z + 2.0)
	viewport.add_child(camera)
	viewport.add_child(_lamp(Vector3(-0.8, -0.65, 0.0), Color(1.0, 0.95, 0.85), 1.05))
	# From behind, so the outline stands out from the card.
	viewport.add_child(_lamp(Vector3(-0.35, 2.5, 0.0), Color(0.8, 0.9, 1.0), 0.8))
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.75, 0.8, 0.95)
	environment.ambient_light_energy = 0.75
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.sky = _mirror_sky()
	world.environment = environment
	viewport.add_child(world)


func _lamp(turned: Vector3, color: Color, energy: float) -> DirectionalLight3D:
	var lamp: DirectionalLight3D = DirectionalLight3D.new()

	lamp.rotation = turned
	lamp.light_color = color
	lamp.light_energy = energy

	return lamp


static func _mirror_sky() -> Sky:
	var look: ProceduralSkyMaterial

	if _mirror:
		return _mirror

	look = ProceduralSkyMaterial.new()
	look.sky_top_color = MIRROR_TOP
	look.sky_horizon_color = MIRROR_HORIZON
	look.ground_horizon_color = MIRROR_HORIZON.darkened(0.3)
	look.ground_bottom_color = MIRROR_TABLE
	look.ground_curve = 0.06
	look.sun_angle_max = 0.0
	_mirror = Sky.new()
	_mirror.sky_material = look
	_mirror.radiance_size = Sky.RADIANCE_SIZE_128

	return _mirror
