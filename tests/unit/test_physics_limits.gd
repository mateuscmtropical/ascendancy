extends GutTest
## O mundo inteiro cabe na física. Com o limite padrão do Jolt (10240 corpos) as duas cidades juntas
## passavam dele, os últimos pisos ficavam sem colisão e o herói caía através da praça de Glasshaven.

const SETTING: String = "physics/jolt_physics_3d/limits/max_bodies"
const ROOM: int = 40000


func test_there_is_room_for_every_body_of_the_first_floor() -> void:
	assert_gt(int(ProjectSettings.get_setting(SETTING)), ROOM)
