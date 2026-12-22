class_name DungeonLava
extends Area3D
## Um lago de lava da masmorra: o lume que escorre (dungeon_lava.gdshader), a luz quente de baixo e
## o dano de quem cai nele, uma parte da vida a cada TICK_SECONDS, sem defesa: em dois segundos
## mata, como a lava do Dark Souls. Números do Claude.

const SHADER: Shader = preload("res://features/floor/dungeon_lava.gdshader")
const PLAYER_LAYER: int = 2
const HEALTH_SHARE: float = 0.26
const TICK_SECONDS: float = 0.5
const LIGHT_COLOR: Color = Color(1.0, 0.42, 0.14)
const LIGHT_ENERGY: float = 5.0
const LIGHT_RISE: float = 3.0
const LIGHT_FADE_BEGIN: float = 90.0
const LIGHT_FADE_LENGTH: float = 30.0

static var _look: ShaderMaterial

var _seconds: float = 0.0


## area: o lago em metros da planta (x, z); height: a altura do lume.
static func make(area: Rect2, height: float) -> DungeonLava:
	var lava: DungeonLava = DungeonLava.new()
	var solid: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	var middle: Vector2 = area.get_center()

	box.size = Vector3(area.size.x, height, area.size.y)
	solid.shape = box
	solid.position.y = -height * 0.5
	lava.name = "Lava"
	lava.collision_layer = 0
	lava.collision_mask = PLAYER_LAYER
	lava.position = Vector3(middle.x, height, middle.y)
	lava.add_child(solid)
	lava.add_child(_surface(area.size))
	lava.add_child(_light(area.size))

	return lava


func _physics_process(delta: float) -> void:
	_seconds += delta

	if _seconds < TICK_SECONDS:
		return

	_seconds = 0.0

	for hero in get_overlapping_bodies():
		_burn(hero.get_node_or_null(^"PlayerCombat") as PlayerCombat)


func _burn(hero: PlayerCombat) -> void:
	if hero != null and not hero.vitals.is_dead():
		hero.vitals.take_damage(hero.vitals.maximum(Vitals.Pool.HEALTH) * HEALTH_SHARE)


static func _surface(size: Vector2) -> MeshInstance3D:
	var shown: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()

	if _look == null:
		_look = ShaderMaterial.new()
		_look.shader = SHADER

	plane.size = size
	plane.material = _look
	shown.mesh = plane
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	return shown


static func _light(size: Vector2) -> OmniLight3D:
	var light: OmniLight3D = OmniLight3D.new()

	light.light_color = LIGHT_COLOR
	light.light_energy = LIGHT_ENERGY
	light.omni_range = size.length() * 0.7
	light.position.y = LIGHT_RISE
	light.distance_fade_enabled = true
	light.distance_fade_begin = LIGHT_FADE_BEGIN
	light.distance_fade_length = LIGHT_FADE_LENGTH

	return light
