class_name DungeonCave
extends Node3D
## Uma caverna de chefe: a pele de rocha (tools_src/build_boss_caves.py), o ar escuro
## lá de dentro, os feixes de luz das fendas, os brilhos e as poças. A planta descreve
## tudo na constante CAVE:
## - skin: o .glb da pele, com a colisão; look: o que muda no material
##   (art/shaders/cave_rock.gdshader);
## - air: as caixas em que a câmera está lá dentro; dark: a cor e a força da luz
##   ambiente de lá;
## - shafts: [alto do feixe, raio no chão, comprimento, cor, força da luz no chão];
## - glows: [lugar, cor, alcance, força]; pools: [meio, raio, fundura, e o
##   que muda na água (art/shaders/bog_water.gdshader)].

const ROCK: Shader = preload("res://art/shaders/cave_rock.gdshader")
const SHAFT: Shader = preload("res://art/shaders/cave_shaft.gdshader")
const BOG: Shader = preload("res://art/shaders/bog_water.gdshader")
const RIPPLE_A: Texture2D = preload("res://art/textures/water_ripple_a.tres")
const RIPPLE_B: Texture2D = preload("res://art/textures/water_ripple_b.tres")
const NOISE: Texture2D = preload("res://art/materials/cave_noise.tres")
## Uma casca grosseira dentro da rocha (tools_src/cave_mesh.py, occluder), ao lado da pele.
const OCCLUDER: String = "_occluder.tres"
const HERO_CHEST: float = 1.3
const SEEN: float = 240.0
const SHAFT_SEEN: float = 90.0
const FADE_SECONDS: float = 1.2
## O feixe é mais estreito em cima.
const SHAFT_NARROW: float = 0.55
const SHAFT_SIDES: int = 24
const POOL_SIDES: int = 48
const GLOW_FADE: Vector2 = Vector2(45.0, 15.0)
const FOG_COLOR: Color = Color(0.05, 0.055, 0.07)
const FOG_DENSITY: float = 0.009


## O escuro lá de dentro: várias caixas, e a rocha vista de fora clareia quando a câmera entra.
class Air:
	extends GloomZone

	var boxes: Array = []
	var rock: ShaderMaterial
	## Quem a câmera segue; sem ele a rocha não tapa nada.
	var hero: Node3D
	## A rocha tapa o que há lá fora, só para quem está dentro: de fora, o morro é que manda.
	var hides: OccluderInstance3D = OccluderInstance3D.new()

	func _init() -> void:
		hides.visible = false
		add_child(hides)

	func _process(delta: float) -> void:
		var was: float = amount

		super(delta)
		hides.visible = _is_camera_inside() and _is_camera_in_the_open()

		if amount != was:
			rock.set_shader_parameter(&"outside_dark", 1.0 - amount)

	func _is_camera_inside() -> bool:
		var camera: Camera3D = get_viewport().get_camera_3d()

		if camera == null:
			return false

		var spot: Vector3 = to_local(camera.global_position)

		return boxes.any(func(room: AABB) -> bool: return room.has_point(spot))

	## Num tremor ou num corte a câmera pode entrar na parede. De lá a pele não aparece (é vista
	## pelas costas), mas a casca taparia a caverna inteira: ela só vale com o herói à vista.
	func _is_camera_in_the_open() -> bool:
		if not is_instance_valid(hero):
			return false

		var from: Vector3 = hero.global_position + Vector3.UP * HERO_CHEST
		var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			from, get_viewport().get_camera_3d().global_position, Destruction.WORLD_LAYER
		)

		return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


var air: Air = Air.new()
var rock: ShaderMaterial = ShaderMaterial.new()


func _init(cave: Dictionary) -> void:
	name = "Cave"
	_carve(cave)
	_shade(cave)

	for shaft: Array in cave.get("shafts", []):
		_let_light_in(shaft)

	for glow: Array in cave.get("glows", []):
		add_child(_lamp(glow[0], glow[1], glow[2], glow[3]))

	for pool: Array in cave.get("pools", []):
		_flood(pool)


func _carve(cave: Dictionary) -> void:
	var skin: Node3D = (load(cave["skin"]) as PackedScene).instantiate()
	var look: Dictionary = cave.get("look", {})

	rock.shader = ROCK
	rock.set_shader_parameter(&"detail_noise", NOISE)

	for key: String in look:
		rock.set_shader_parameter(key, look[key])

	skin.name = "Skin"
	add_child(skin)

	for mesh: MeshInstance3D in skin.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = rock
		# A pele é vista por dentro: sem os dois lados o sol atravessaria o teto.
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		mesh.visibility_range_end = SEEN


func _shade(cave: Dictionary) -> void:
	var dark: Array = cave["dark"]

	air.boxes = cave["air"]
	air.hides.occluder = load((cave["skin"] as String).replace(".glb", OCCLUDER))
	air.rock = rock
	air.fade_seconds = FADE_SECONDS
	air.clouds = 0.0
	air.light_energy = 0.0
	air.ambient_color = dark[0]
	air.ambient_energy = dark[1]
	air.ambient_from_sky = 0.0
	air.fog_color = FOG_COLOR
	air.fog_density = FOG_DENSITY
	add_child(air)


func _let_light_in(shaft: Array) -> void:
	var beam: MeshInstance3D = MeshInstance3D.new()
	var cone: CylinderMesh = CylinderMesh.new()
	var look: ShaderMaterial = ShaderMaterial.new()
	var pool: SpotLight3D = SpotLight3D.new()
	var radius: float = shaft[1]
	var long: float = shaft[2]

	look.shader = SHAFT
	look.set_shader_parameter(&"dust_noise", NOISE)
	look.set_shader_parameter(&"shaft_color", shaft[3])
	look.set_shader_parameter(&"height", long)
	cone.top_radius = radius * SHAFT_NARROW
	cone.bottom_radius = radius
	cone.height = long
	cone.radial_segments = SHAFT_SIDES
	cone.cap_top = false
	cone.cap_bottom = false
	cone.material = look
	beam.mesh = cone
	beam.position = shaft[0] + Vector3.DOWN * long * 0.5
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.visibility_range_end = SHAFT_SEEN
	add_child(beam)
	pool.position = shaft[0]
	pool.rotation.x = -PI * 0.5
	pool.light_color = shaft[3]
	pool.light_energy = shaft[4]
	pool.spot_range = long * 1.5
	pool.spot_angle = rad_to_deg(atan2(radius * 1.25, long))
	pool.spot_attenuation = 0.4
	pool.distance_fade_enabled = true
	pool.distance_fade_begin = SHAFT_SEEN - 20.0
	pool.distance_fade_length = 20.0
	add_child(pool)


func _lamp(at: Vector3, color: Color, reach: float, energy: float) -> OmniLight3D:
	var lamp: OmniLight3D = OmniLight3D.new()

	lamp.position = at
	lamp.light_color = color
	lamp.omni_range = reach
	lamp.light_energy = energy
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = GLOW_FADE.x
	lamp.distance_fade_length = GLOW_FADE.y

	return lamp


func _flood(pool: Array) -> void:
	var water: WaterPool = WaterPool.new()
	var surface: MeshInstance3D = MeshInstance3D.new()
	var look: ShaderMaterial = ShaderMaterial.new()

	look.shader = BOG
	look.set_shader_parameter(&"detail_noise", NOISE)
	look.set_shader_parameter(&"ripple_normal_a", RIPPLE_A)
	look.set_shader_parameter(&"ripple_normal_b", RIPPLE_B)

	for key: String in pool[3]:
		look.set_shader_parameter(key, pool[3][key])

	surface.mesh = _shore(pool[1], look)
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	surface.visibility_range_end = SHAFT_SEEN
	water.radius = pool[1]
	water.depth = pool[2]
	water.surface_material = look
	water.position = pool[0]
	water.add_child(surface)
	add_child(water)


## A lâmina d'água de uma poça: redonda por alto, com enseadas; radius é o mais longe que ela vai.
static func _shore(radius: float, look: Material) -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()

	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.UP)
	tool.set_tangent(Plane(1.0, 0.0, 0.0, 1.0))
	tool.add_vertex(Vector3.ZERO)

	for side in POOL_SIDES:
		var angle: float = TAU * side / POOL_SIDES
		# O raio também sorteia as enseadas, sempre as mesmas.
		var bay: float = (
			sin(angle * 2.0 + radius * 7.0) * 0.5 + sin(angle * 3.0 + radius * 13.0) * 0.32
		)
		var reach: float = radius * (0.88 + 0.12 * (bay + sin(angle * 7.0 + radius) * 0.18))

		tool.add_vertex(Vector3(cos(angle), 0.0, sin(angle)) * reach)
		tool.add_index(0)
		tool.add_index(side + 1)
		tool.add_index((side + 1) % POOL_SIDES + 1)

	tool.set_material(look)

	return tool.commit()
