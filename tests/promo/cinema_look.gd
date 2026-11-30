class_name CinemaLook
extends Node
## Aparência de cinema do trailer (tests/promo/world_action.tscn): gráficos no máximo com o 3D
## em 1,5x, avisos de tela escondidos e a noite clareada com uma luz de preenchimento nela.

const PROMPT_NODE_NAME: String = "Prompt"
## Noite de cinema: o ciclo do jogo deixa a noite escura de jogar; no vídeo o ambiente não desce
## deste piso e a exposição sobe um pouco, para ela e o vale lerem à luz da lua. Roda depois do
## ciclo (prioridade maior), que refaz os valores a cada quadro.
const NIGHT_AMBIENT_FLOOR: float = 1.25
const NIGHT_EXPOSURE_LIFT: float = 1.5
const NIGHT_LIFT_PRIORITY: int = 10
## Luz de preenchimento da noite (a "lua de estúdio"): fica entre a câmera e ela, um pouco acima,
## para o rosto e a roupa não virarem silhueta contra o céu.
const FILL_COLOR: Color = Color(0.72, 0.8, 1.0)
const FILL_ENERGY: float = 3.52
const FILL_RANGE: float = 9.0
const FILL_TOWARD_CAMERA: float = 2.6
const FILL_HEIGHT: float = 2.4
## Só no vídeo: o 3D sai em 1,5x e é reduzido para 1080p (grama, folha e bordas sem serrilhado).
const SUPERSAMPLE_SCALE: float = 1.5
const PREVIEW_SCALE: float = 0.5
const PREVIEW_ARGUMENT: String = "--preview"
const RECORDING_QUALITY: Dictionary[GameSettings.Setting, int] = {
	GameSettings.Setting.MSAA: 3,
	GameSettings.Setting.SCREEN_SPACE_AA: 2,
	GameSettings.Setting.SHADOWS: 3,
	GameSettings.Setting.AMBIENT_OCCLUSION: 1,
	GameSettings.Setting.INDIRECT_LIGHT: 1,
	GameSettings.Setting.GLOW: 1,
}

var _player: Node3D
var _rig: Camera3D
var _environment: Environment
var _fill: OmniLight3D = OmniLight3D.new()


func setup(hub: Node, player: Node3D, rig: Camera3D) -> void:
	_player = player
	_rig = rig

	# Transparência e não hide(): a mula volta a mostrar o aviso sozinha quando ela chega perto.
	for prompt in hub.find_children(PROMPT_NODE_NAME, "Label3D", true, false):
		(prompt as GeometryInstance3D).transparency = 1.0

	_environment = (hub.get_node("WorldEnvironment") as WorldEnvironment).environment
	_fill.light_color = FILL_COLOR
	_fill.omni_range = FILL_RANGE
	_fill.shadow_enabled = false
	hub.add_child(_fill)
	process_priority = NIGHT_LIFT_PRIORITY

	_choose_render_quality()


func _process(_delta: float) -> void:
	var toward_camera: Vector3 = (_rig.global_position - _player.global_position) * Vector3(1, 0, 1)
	var is_night: bool = _environment.ambient_light_energy < NIGHT_AMBIENT_FLOOR

	_fill.light_energy = FILL_ENERGY if is_night else 0.0
	_fill.global_position = (
		_player.global_position
		+ toward_camera.normalized() * FILL_TOWARD_CAMERA
		+ Vector3.UP * FILL_HEIGHT
	)

	if is_night:
		_environment.ambient_light_energy = NIGHT_AMBIENT_FLOOR
		_environment.tonemap_exposure = maxf(
			_environment.tonemap_exposure, DayNightCycle.NIGHT_EXPOSURE * NIGHT_EXPOSURE_LIFT
		)


## Final: gráficos no máximo e 3D em 1,5x. Prévia (--preview): 3D em meia resolução e sem os
## extras caros, só para conferir enquadramento e ação depressa.
func _choose_render_quality() -> void:
	var is_preview: bool = PREVIEW_ARGUMENT in OS.get_cmdline_user_args()

	get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	get_viewport().scaling_3d_scale = PREVIEW_SCALE if is_preview else SUPERSAMPLE_SCALE

	if is_preview:
		return

	for setting in RECORDING_QUALITY:
		GameSettings.choose(setting, RECORDING_QUALITY[setting])

	get_viewport().scaling_3d_scale = SUPERSAMPLE_SCALE
