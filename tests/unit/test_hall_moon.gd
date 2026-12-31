extends GutTest
## O luar da masmorra fechada (HallMoon): cada vitral virado para a lua desenha o dele no piso do
## próprio salão, e a cripta, sem nenhum virado para ela, recebe a claridade da rosácea do fundo.

const NEAR: float = 0.01
const BELOW_RING: float = 0.2


func test_every_glass_that_sees_the_moon_is_drawn_on_the_floor_of_its_own_hall() -> void:
	var astray: Array = []

	for title in HallsPlan.ROOMS:
		astray.append_array(_panes_of(title).filter(_is_astray.bind(title)))

	assert_eq(astray, [])
	assert_eq(_panes_of("Hall of oaths").size(), 6, "five windows and the wheel")
	assert_eq(_panes_of("Throne hall").size(), 8)
	assert_eq(_panes_of("Low way").size(), 0)


func test_the_crypt_gets_the_light_of_its_wheel() -> void:
	var moon: HallMoon = _moon_of("Crypt")
	var foot: Vector3 = Vector3.DOWN * HallMoon.LONG * 0.5
	var end: Vector3 = (moon.beams[0] as Transform3D) * foot

	assert_eq(moon.panes[HallMoon.ROSE_PANES].size(), 1)
	assert_eq(moon.panes[HallMoon.WINDOW_PANES].size(), 0)
	assert_lt(end.y, HallsPlan.ROOMS["Crypt"]["level"], "the shaft reaches the floor")


## O pé da janela cai mais perto da parede que a ponta dela.
func test_the_glass_lies_the_way_the_light_runs() -> void:
	var panes: Transform3D = _panes_of("Hall of oaths")[0]
	var top: Vector3 = panes * Vector3(0.0, 0.0, -0.5)
	var sill: Vector3 = panes * Vector3(0.0, 0.0, 0.5)

	assert_gt(top.z, sill.z + 3.0, "away from the north wall")
	assert_lt(top.x, sill.x, "and to the west, where the moon shines")
	assert_gt(panes.basis.determinant(), 0.0)


## O Decal do motor só desenha certo de caixa reta: com os do luar, tortos, o vitral saía no chão
## cortado em quadrados.
func test_no_decal_of_the_keep_lies_askew() -> void:
	var askew: Array = []

	for title in HallsPlan.ROOMS:
		askew.append_array(
			_moon_of(title).find_children("*", "Decal", true, false).filter(_is_askew)
		)

	assert_eq(askew, [])


## Dentro do aro, a luz fazia dos braços dele uma sombra do tamanho do salão (era assim no trono).
func test_every_chandelier_lights_from_below_its_own_ring() -> void:
	var ring: AABB = DungeonKit.of(HallsPlan.KIT).mesh_of(HallMoon.CORONA).get_aabb()
	var hooks: Array = []

	for title in HallsPlan.ROOMS:
		hooks.append_array(HallsDressing.pieces_of(title).filter(_is_corona))

	assert_eq(hooks.size(), 11)
	assert_eq(hooks.filter(_is_lit_from_inside.bind(ring)), [])


static func _is_corona(piece: Array) -> bool:
	return piece[0] == HallMoon.CORONA


static func _is_lit_from_inside(hook: Array, ring: AABB) -> bool:
	return (
		HallMoon.lamp_under(hook[1]).y > ((hook[1] as Transform3D) * ring).position.y - BELOW_RING
	)


func _moon_of(title: String) -> HallMoon:
	return autofree(HallMoon.over(title, []))


## Onde cai cada vidro desenhado no chão do cômodo.
func _panes_of(title: String) -> Array:
	var found: Array = []

	_moon_of(title).panes.values().map(found.append_array)

	return found


static func _is_askew(decal: Decal) -> bool:
	return not decal.transform.basis.orthonormalized().is_equal_approx(
		decal.transform.basis.scaled_local(decal.transform.basis.get_scale().inverse())
	)


## A janela do canto acerta a parede: fora do próprio salão só vale onde não há outro.
static func _is_astray(panes: Transform3D, title: String) -> bool:
	var at: Vector3 = panes.origin
	var ground: float = HallsGround.height_at(at.x, at.z)
	var is_level: bool = is_nan(ground) or absf(at.y - HallMoon.PANES_LIFT - ground) < NEAR

	return HallsPlan.room_at(at) not in [title, ""] or not at.is_finite() or not is_level
