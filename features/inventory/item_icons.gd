class_name ItemIcons
extends Node
## Cada item vira um ícone uma vez: o modelo num SubViewport transparente com mundo próprio, de
## frente, câmera ortogonal justa na caixa do modelo e luz quente de cima (o "render" do Genshin).
## O ícone nasce vazio e o modelo chega depois: uma thread lê o arquivo (o do caixote leva 0,6 s) e
## cada quadro monta um só, senão o saque de uma explosão travava o estouro.

## Chegou a imagem de mais um ícone (quem desenha à mão, sem TextureRect, redesenha).
signal picture_taken

const ICON_SIZE: Vector2i = Vector2i(256, 256)
const SHARED_META: StringName = &"_shared_item_icons"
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

var _textures: Dictionary[StringName, AtlasTexture] = {}
## Ícones à espera do modelo, o mais antigo na frente, e o que a thread está lendo (0: nenhum).
var _waiting: Array[StringName] = []
var _task: int = 0
var _model: PackedScene


func _ready() -> void:
	# As telas param o jogo enquanto estão abertas.
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(is_busy())


## Um único cache de ícones para todas as telas da mesma cena (LootToast, inventário, loja e
## roda rápida), evitando duplicar SubViewports, World3D e modelos 3D.
static func shared_in(host: Node) -> ItemIcons:
	var owner: Node = _shared_owner(host)

	if owner.has_meta(SHARED_META):
		var existing: ItemIcons = owner.get_meta(SHARED_META) as ItemIcons

		if is_instance_valid(existing):
			return existing

	var icons: ItemIcons = ItemIcons.new()

	icons.name = &"SharedItemIcons"
	owner.set_meta(SHARED_META, icons)

	if owner == host or owner.is_node_ready():
		owner.add_child(icons)
	else:
		owner.add_child.call_deferred(icons)
		owner.tree_exiting.connect(
			func() -> void:
				if is_instance_valid(icons) and not icons.is_inside_tree():
					# The deferred child can still be executing its loader on an OwnThreads worker.
					# PREDELETE cannot join that job if Object.free() rejects a locked object.
					if icons._task != 0:
						icons._finish_load()
					icons.free(),
			CONNECT_ONE_SHOT
		)

	return icons


static func _shared_owner(host: Node) -> Node:
	var found: Node = host
	var step: Node = host.get_parent()

	while step != null and step is not Window:
		if step is Node3D:
			found = step

		step = step.get_parent()

	return found


func _process(_delta: float) -> void:
	if _task != 0:
		if not OwnThreads.is_done(_task):
			return

		_finish_load()
	elif _model == null:
		# Sem tela, o carregamento também fica para o quadro que vai montar o ícone.
		_load(_next_path())

	_take_picture(_waiting.pop_front(), _model)
	_model = null
	_load_next()


func _exit_tree() -> void:
	_finish_load()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_finish_load()


func _finish_load() -> void:
	if _task != 0:
		OwnThreads.wait_for(_task)
		_task = 0


## Um ícone por tipo: a peça sorteada usa o do tipo dela (as estrelas vêm na cor do cartão).
func icon_for(rolled_item: StringName) -> Texture2D:
	var item := GearRoll.kind_of(rolled_item)
	var icon: AtlasTexture

	if _textures.has(item):
		return _textures[item]

	# O conjunto usa a foto do modelo já vestido, sem pedir outra carga.
	if GearRoll.KeepSets.items.has(item):
		_textures[item] = icon_for(GearRoll.KeepSets.items[item]["worn"])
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

	# O renderer dummy do Godot 4.7.2 não protege os RIDs de malha entre threads.
	if is_busy() and DisplayServer.get_name() != "headless":
		_task = OwnThreads.start(_load.bind(_next_path()))


func _next_path() -> String:
	return ItemCatalog.info(_waiting[0])["model"]


func _load(path: String) -> void:
	_model = load(path)


func _take_picture(item: StringName, scene: PackedScene) -> void:
	if scene == null:
		return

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
