extends Node3D
## Vistas da taverna (plano em tools_src/tavern_layout.py) para conferir a casa cheia.
## Argumentos: --view=layout|hall|terrace|street|stage|stage_side
## [--player-to=u,d] (leva o jogador para lá,
## no espaço da taverna, para os fregueses aparecerem) [--time-of-day=0..1 do DayNightCycle].
## layout é de cima, ortogonal e sem o prédio; os outros olham de dentro ou da rua.

const TAVERN_PATH: NodePath = ^"Hub/Shops/Shop04Tavern"
const VIEW_ARGUMENT: String = "--view="
const PLAYER_ARGUMENT: String = "--player-to="
## Por vista: onde a câmera fica e para onde olha (u, altura, d do plano da taverna).
const VIEWS: Dictionary[String, Array] = {
	"hall": [Vector3(7.6, 2.6, 1.0), Vector3(1.0, 0.9, 7.0)],
	"terrace": [Vector3(-2.2, 3.4, 9.0), Vector3(4.8, 1.8, 12.8)],
	"street": [Vector3(13.0, 1.7, -9.0), Vector3(7.1, 1.2, 0.0)],
	"stage": [Vector3(-0.2, 2.35, 10.6), Vector3(-1.1, 2.0, 13.2)],
	"stage_side": [Vector3(-2.5, 2.2, 11.4), Vector3(-1.1, 1.9, 13.2)],
}

var _view: String = "layout"


func _ready() -> void:
	var tavern: Node3D = get_node(TAVERN_PATH)

	for argument in OS.get_cmdline_user_args():
		if argument.begins_with(VIEW_ARGUMENT):
			_view = argument.trim_prefix(VIEW_ARGUMENT)

		if argument.begins_with(PLAYER_ARGUMENT):
			_move_player.call_deferred(tavern, argument.trim_prefix(PLAYER_ARGUMENT))

	_show_view.call_deferred(tavern)


func _move_player(tavern: Node3D, text: String) -> void:
	var plan: PackedFloat64Array = text.split_floats(",")

	get_node("Hub/Player").global_position = (
		tavern.global_position + Vector3(plan[0], 0.2, -plan[1])
	)


func _show_view(tavern: Node3D) -> void:
	var camera: Camera3D = $Top

	if _view == "layout":
		tavern.get_node("Building").hide()
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = 24.0
		camera.global_position = tavern.global_position + Vector3(0.0, 30.0, -9.5)
		camera.make_current()

		return

	var spec: Array = VIEWS[_view]
	var from: Vector3 = spec[0]
	var to: Vector3 = spec[1]

	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = 75.0
	camera.global_position = tavern.to_global(Vector3(from.x, from.y, -from.z))
	camera.look_at(tavern.to_global(Vector3(to.x, to.y, -to.z)))
	camera.make_current()
