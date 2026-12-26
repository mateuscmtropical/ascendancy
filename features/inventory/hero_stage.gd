class_name HeroStage
extends TextureRect
## The hero's own figure in the bag (as in Diablo 4 and Witcher 3): a second CharacterModel with the
## same body and hair as the player's, on a pedestal in a world of its own, so nothing of the game's
## world shows behind him. He breathes and his cloak swings while the bag pauses the game, wears and
## holds what the inventory says (mirror) and turns with a drag of the mouse. The weapons are always
## in his hands, even with the hero's own in their scabbard: here one looks at what is equipped.
## Only a two-handed grip puts the other weapon away, on his back or at his hip, as in the world.
## Built the first time the bag opens; with the bag closed he neither moves nor is drawn.

const MODEL_SCENE: PackedScene = preload("res://features/player/character_model.tscn")
const REST: StringName = &"ual1/Idle"
const TURN_PER_PIXEL: float = 0.012
const CAMERA_FOV_DEGREES: float = 26.0
const CAMERA_POSITION: Vector3 = Vector3(0.0, 1.2, 4.9)
const LOOK_AT: Vector3 = Vector3(0.0, 0.88, 0.0)
## He opens turned a little to his left: from straight ahead the scabbard at his hip stuck out
## sideways as far as the places round him; from here it points away behind him.
const FIRST_TURN: float = 0.33
## Each light: where it shines from, colour, energy, casts a shadow. A key high on one side, as the
## sun falls on the hero outside, so the folds of white cloth show (from the front they vanished); a
## faint cool fill on the other side and a rim from behind that cuts him out of the dark plate.
const LIGHTS: Array[Array] = [
	[Vector3(-1.9, 2.4, 2.1), Color(1.0, 0.95, 0.87), 0.8, true],
	[Vector3(2.4, 1.0, 2.0), Color(0.8, 0.87, 1.0), 0.3, false],
	[Vector3(1.6, 2.0, -2.6), Color(1.0, 0.86, 0.66), 0.8, false],
]
const SHADOW_REACH: float = 9.0
const AMBIENT_ENERGY: float = 0.65
## The game's own tone (hub.tscn), so cloth and iron keep the colours they have outside.
const TONEMAP_EXPOSURE: float = 0.95
const TONEMAP_WHITE: float = 1.4
const PEDESTAL_RADIUS: float = 0.56
const PEDESTAL_HEIGHT: float = 0.07
const PEDESTAL_STONE: Color = Color(0.2, 0.21, 0.25)

var _world: SubViewport = SubViewport.new()
var _figure: CharacterModel
var _worn: Dictionary[StringName, Node3D] = {}
var _held: Array[Node3D] = []
## The weapon models in the right and in the left hand ("" = none).
var _held_names: Array[String] = ["", ""]
var _hold_shown: WeaponPoses.Hold = WeaponPoses.Hold.FREE


func _ready() -> void:
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_DRAG
	_world.own_world_3d = true
	_world.transparent_bg = true
	_world.msaa_3d = get_viewport().msaa_3d
	add_child(_world)
	texture = _world.get_texture()
	_build_stage()
	visibility_changed.connect(_follow_visibility)
	_follow_visibility()
	# Deferred: the bag fits itself to the new window first (InventoryScreen).
	get_viewport().size_changed.connect(_fit_world, CONNECT_DEFERRED)
	GameSettings.setting_changed.connect(_on_setting_changed)


func _gui_input(event: InputEvent) -> void:
	var motion: InputEventMouseMotion = event as InputEventMouseMotion

	if motion == null or not motion.button_mask & MOUSE_BUTTON_MASK_LEFT or _figure == null:
		return

	_figure.rotation.y += motion.relative.x * TURN_PER_PIXEL
	accept_event()


## The figure takes hero's body and hair, and puts on and takes off until he wears what inventory
## wears, gripped as hands grip it. Without a hero (a bag in a test) the stage stays empty.
func mirror(inventory: Inventory, hero: CharacterModel, hands: WeaponHands = null) -> void:
	if hero == null:
		return

	var main: String = _model_name(inventory.equipped_in(ItemCatalog.Slot.MAIN_HAND))
	var off: String = _model_name(inventory.equipped_in(ItemCatalog.Slot.OFF_HAND))
	var is_off_blade: bool = _is_blade(inventory.equipped_in(ItemCatalog.Slot.OFF_HAND))

	_take_body_of(hero)
	PlayerOutfit.dress(_figure, inventory, _worn)
	_hold(
		main,
		off,
		is_off_blade,
		WeaponPoses.hold_of(
			main != "",
			off != "",
			hands != null and hands.is_two_handed(),
			hands != null and hands.hold() == WeaponPoses.Hold.SHIELD_TWO_HAND,
			is_off_blade
		)
	)


## The body on the stage, null until the bag first opens.
func figure() -> CharacterModel:
	return _figure


## The weapon models he holds: right hand, left hand.
func held_names() -> Array[String]:
	return _held_names


func viewport() -> SubViewport:
	return _world


func _take_body_of(hero: CharacterModel) -> void:
	if _figure == null:
		_figure = MODEL_SCENE.instantiate()
		_figure.body_scene = hero.body_scene
		_figure.hair_color = hero.hair_color
		_figure.rotation.y = FIRST_TURN
		_world.add_child(_figure)

		return

	if _figure.body_scene != hero.body_scene or _figure.hair_color != hero.hair_color:
		_figure.set_body(hero.body_scene, hero.hair_color)
		_held_names = ["", ""]


func _hold(main: String, off: String, is_off_blade: bool, hold: WeaponPoses.Hold) -> void:
	if [main, off] == _held_names and hold == _hold_shown:
		return

	for attachment in _held.filter(is_instance_valid):
		attachment.queue_free()

	_held.clear()
	_held_names = [main, off]
	_hold_shown = hold
	_mount(
		off,
		hold != WeaponPoses.Hold.TWO_HAND,
		WeaponMounts.sheathe_right if is_off_blade else WeaponMounts.sling,
		WeaponHands.OFF_BONE,
		WeaponHands.MAIN_GRIP_BASIS if is_off_blade else WeaponHands.OFF_GRIP_BASIS
	)
	_mount(
		main,
		hold != WeaponPoses.Hold.SHIELD_TWO_HAND,
		WeaponMounts.sheathe,
		WeaponHands.MAIN_BONE,
		WeaponHands.MAIN_GRIP_BASIS
	)

	if WeaponHands.SCABBARD_WEAPONS.has(main):
		_held.append(WeaponMounts.scabbard(_figure, main))

	if is_off_blade and WeaponHands.SCABBARD_WEAPONS.has(off):
		_held.append(WeaponMounts.scabbard(_figure, off, true))

	_figure.play_animation(
		REST if main + off == "" else WeaponPoses.stance_clip(hold, REST, main),
		1.0,
		WeaponHands.HOLD_BLEND_SECONDS
	)


## Whether the item is a weapon, not a shield.
static func _is_blade(item: StringName) -> bool:
	return ItemCatalog.slot_of(item) == ItemCatalog.Slot.MAIN_HAND


static func _model_name(item: StringName) -> String:
	return ItemCatalog.info(item).get("model", "").get_file().get_basename()


## Open: drawn every frame, as sharp as the screen, turned as at first. Closed: nothing runs.
func _follow_visibility() -> void:
	var is_shown: bool = is_visible_in_tree()

	_fit_world()
	_world.process_mode = Node.PROCESS_MODE_INHERIT if is_shown else Node.PROCESS_MODE_DISABLED
	_world.render_target_update_mode = (
		SubViewport.UPDATE_ALWAYS if is_shown else SubViewport.UPDATE_DISABLED
	)

	if is_shown and _figure != null:
		_figure.rotation.y = FIRST_TURN


## As many pixels as he takes on the screen.
func _fit_world() -> void:
	_world.size = Vector2i(size * get_global_transform().get_scale()).max(Vector2i.ONE)


func _on_setting_changed(setting: GameSettings.Setting) -> void:
	if setting == GameSettings.Setting.MSAA:
		_world.msaa_3d = get_viewport().msaa_3d


func _build_stage() -> void:
	var camera: Camera3D = Camera3D.new()
	var world: WorldEnvironment = WorldEnvironment.new()
	var environment: Environment = Environment.new()
	var sky: Sky = Sky.new()

	# Only lights and mirrors in the iron: the background stays clear.
	sky.sky_material = ProceduralSkyMaterial.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = AMBIENT_ENERGY
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_exposure = TONEMAP_EXPOSURE
	environment.tonemap_white = TONEMAP_WHITE
	environment.ssao_enabled = true
	world.environment = environment
	_world.add_child(world)
	camera.fov = CAMERA_FOV_DEGREES
	_world.add_child(camera)
	camera.look_at_from_position(CAMERA_POSITION, LOOK_AT)

	for light in LIGHTS:
		_add_light(light[0], light[1], light[2], light[3])

	_add_pedestal()


func _add_light(from: Vector3, color: Color, energy: float, casts_shadow: bool) -> void:
	var light: DirectionalLight3D = DirectionalLight3D.new()

	light.light_color = color
	light.light_energy = energy
	light.shadow_enabled = casts_shadow
	light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	light.directional_shadow_max_distance = SHADOW_REACH
	light.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	_world.add_child(light)
	light.look_at_from_position(from, Vector3.ZERO)


func _add_pedestal() -> void:
	var pedestal: MeshInstance3D = MeshInstance3D.new()
	var disc: CylinderMesh = CylinderMesh.new()
	var stone: StandardMaterial3D = StandardMaterial3D.new()

	disc.top_radius = PEDESTAL_RADIUS
	disc.bottom_radius = PEDESTAL_RADIUS * 1.05
	disc.height = PEDESTAL_HEIGHT
	stone.albedo_color = PEDESTAL_STONE
	stone.roughness = 0.85
	disc.material = stone
	pedestal.mesh = disc
	pedestal.position.y = -PEDESTAL_HEIGHT * 0.5
	_world.add_child(pedestal)


func _mount(
	weapon: String, is_in_hand: bool, stow: Callable, bone: StringName, grip: Basis
) -> void:
	var mounted: Node3D = WeaponMounts.mount(_figure, weapon, is_in_hand, stow, bone, grip)

	if mounted != null:
		_held.append(mounted.get_parent())
