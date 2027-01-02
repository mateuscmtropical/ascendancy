extends GutTest
## A claridade dos salões da masmorra fechada (KeepGloom, HallMoon, DungeonFlames). O dono jogou e
## disse "a dungeon em si achei muito escura": um terço da tela era quase preto, e a cripta tinha
## fogo só nas pontas. Aqui se soma a luz que chega ao piso de cada salão, como o motor soma.

const GRID: float = 2.0
## Menos que isto na tela era breu: ambiente e luzes, já com a exposição.
const FLOOR_LIGHT: float = 0.7
## Luz de fogo ou de janela que já se vê num piso, e quanto do piso tem de ter a dela.
const SEEN_LIGHT: float = 0.12
const SHARE_LIT: float = 0.8
const OVER_FLOOR: float = 0.05


func test_no_floor_of_the_halls_is_left_in_the_dark() -> void:
	var dark: Array = HallsPlan.ROOMS.keys().filter(
		func(title: String) -> bool:
			var ambient: float = KeepGloom.AMBIENT.get_luminance() * KeepGloom.AMBIENT_FORCE
			var least: float = _light_on_floor(title).min()

			return (ambient + least) * KeepGloom.BRIGHTNESS < FLOOR_LIGHT
	)

	assert_eq(dark, [])


func test_fire_and_moon_reach_most_of_every_hall() -> void:
	var dim: Array = HallsPlan.ROOMS.keys().filter(
		func(title: String) -> bool: return _share_lit(title) < SHARE_LIT
	)

	assert_eq(dim, [])


func _share_lit(title: String) -> float:
	var floors: Array = _light_on_floor(title)
	var lit: Array = floors.filter(func(light: float) -> bool: return light > SEEN_LIGHT)

	return float(lit.size()) / floors.size()


## A luz das luzes do salão em cada ponto do piso dele, de GRID em GRID metros.
func _light_on_floor(title: String) -> Array:
	var room: HallRoom = HallRoom.raise(title, DungeonKit.of_all(KeepHalls.KITS))
	var lights: Array = room.find_children("*", "Light3D", true, false)
	var found: Array = _floor_of(title).map(
		func(spot: Vector3) -> float:
			return lights.reduce(
				func(sum: float, light: Light3D) -> float: return sum + _reaching(light, spot), 0.0
			)
	)

	room.free()

	return found


static func _floor_of(title: String) -> Array:
	var box: AABB = HallsPlan.box_of(title)
	var wide: int = floori(box.size.x / GRID)
	var spots: Array = range(wide * floori(box.size.z / GRID)).map(
		func(index: int) -> Vector3:
			@warning_ignore("integer_division")
			var at: Vector2 = Vector2(index % wide + 0.5, index / wide + 0.5) * GRID
			var x: float = box.position.x + at.x
			var z: float = box.position.z + at.y

			return Vector3(x, HallsGround.height_at(x, z) + OVER_FLOOR, z)
	)

	return spots.filter(func(spot: Vector3) -> bool: return spot.is_finite())


## O que light deixa num piso plano em spot, sem contar sombra (get_omni_attenuation do motor).
static func _reaching(light: Light3D, spot: Vector3) -> float:
	var way: Vector3 = spot - light.position
	var reach: float = light.get_param(Light3D.PARAM_RANGE)
	var near: float = maxf(1.0 - pow(way.length() / reach, 4.0), 0.0)
	var force: float = light.light_color.get_luminance() * light.light_energy * near * near
	var facing: float = maxf(-way.normalized().y, 0.0)

	return force * facing / maxf(way.length(), 0.01) * _in_cone(light, way)


static func _in_cone(light: Light3D, way: Vector3) -> float:
	if light is not SpotLight3D:
		return 1.0

	var away: float = rad_to_deg((-light.basis.z).angle_to(way))

	return 1.0 if away < (light as SpotLight3D).spot_angle else 0.0
