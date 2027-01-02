class_name Boot
extends Node
## A entrada do jogo: tela de carregamento na frente enquanto o andar carrega numa thread e os
## shaders compilam, para nada disso acontecer com quem joga já andando. Primeiro as opções gráficas
## salvas valem (GameSettings: esta é a cena principal) e o motor vê os recursos que elas ligam
## (RenderPrimer); só então o mundo carrega, já com as pipelines certas. O mundo entra na cena por
## trás da tela, ela espera ele parar de compilar e sai.
## --wilds (depois de --) abre o mundo gerado sem a vila, e --keep também, diante do portão da
## masmorra fechada (KeepVisit); as outras opções são de cada cena.

signal finished

const HUB: String = "res://features/hub/hub.tscn"
const WILDS: String = "res://features/wilds/wilds.tscn"
const WILDS_ARGUMENT: String = "--wilds"
## O de KeepVisit.ARGUMENT, sem citar a classe: ela traria a masmorra antes da tela de carregamento.
const KEEP_ARGUMENT: String = "--keep"
## Quanto da barra é carregar o arquivo; depois vem a abertura em etapas e o aquecimento final.
const LOADING_SHARE: float = 0.6
const STAGED_END_SHARE: float = 0.94
## Tanto tempo sem compilar nada: está quente. Passado o limite, entra assim mesmo.
const QUIET_SECONDS: float = 0.7
const MESH_WARMING_LIMIT: float = 20.0
const WARMING_LIMIT: float = 25.0
const COMPILATIONS: Array[Performance.Monitor] = [
	Performance.PIPELINE_COMPILATIONS_MESH,
	Performance.PIPELINE_COMPILATIONS_SURFACE,
	Performance.PIPELINE_COMPILATIONS_DRAW,
]

## Cena pedida por um atalho em jogo (ex.: saltar para a demo do castelo); lida uma vez e limpa.
static var next_world_scene: String = ""

## A cena que abre; dá para trocar antes de entrar na árvore (testes).
var world_scene: String = world_path(OS.get_cmdline_user_args())

var _screen: LoadingScreen = LoadingScreen.new()


func _ready() -> void:
	if not next_world_scene.is_empty():
		world_scene = next_world_scene
		next_world_scene = ""

	add_child(_screen)
	# GameSettings aplica as opções salvas antes de o RenderPrimer ler MSAA/TAA.
	_open.call_deferred(world_scene)


static func world_path(arguments: PackedStringArray) -> String:
	var has_no_town: bool = WILDS_ARGUMENT in arguments or KEEP_ARGUMENT in arguments

	return WILDS if has_no_town else HUB


func _open(path: String) -> void:
	var primer: RenderPrimer = RenderPrimer.new()
	var compiled_before_load: int
	var world: Node

	add_child(primer)
	await _frames(RenderPrimer.FRAMES)
	compiled_before_load = _compiled_so_far()
	world = (await _load_world(path)).instantiate()

	# Sem citar Hub aqui: a classe traria a vila inteira antes da tela de carregamento.
	if &"keeps_progress" in world:
		world.set(&"keeps_progress", true)

	if &"opens_in_steps" in world:
		world.set(&"opens_in_steps", true)

	primer.queue_free()

	# Em cache frio, deixa o pool terminar as pipelines de malha da cena antes de Hub._ready()
	# sincronizar com o RenderingServer (evita travar a thread principal sem responder).
	if _compiled_so_far() > compiled_before_load:
		await _warm_up(MESH_WARMING_LIMIT)

	await _enter(world)

	if world.has_method(&"finish_opening"):
		await world.call(&"finish_opening", _show_opening_progress)

	await _warm_up(WARMING_LIMIT)
	await _screen.leave()
	finished.emit()
	queue_free()


## Uma só thread. Com as dependências divididas (use_sub_threads) as threads do motor
## ficavam todas à espera umas das outras e o jogo nunca abria.
func _load_world(path: String) -> PackedScene:
	var progress: Array = []

	# Mesmo em modo safe, o renderer dummy do Godot 4.7.2 não protege os RIDs de malha
	# entre threads. Sem tela, a própria thread principal carrega o mundo.
	if DisplayServer.get_name() == "headless":
		var world: PackedScene = load(path)

		_screen.show_progress(LOADING_SHARE)
		await _frames(1)
		return world

	ResourceLoader.load_threaded_request(path, "PackedScene")

	while (
		ResourceLoader.load_threaded_get_status(path, progress)
		== ResourceLoader.THREAD_LOAD_IN_PROGRESS
	):
		_screen.show_progress(progress[0] * LOADING_SHARE)
		await get_tree().process_frame

	_screen.show_progress(LOADING_SHARE)
	await _frames(1)

	return ResourceLoader.load_threaded_get(path)


## O mundo passa a ser a cena do jogo e esta fica por cima, solta na raiz.
func _enter(world: Node) -> void:
	get_tree().root.add_child(world)
	get_tree().current_scene = world
	GameSettings.apply_graphics()
	await _frames(1)


func _show_opening_progress(share: float) -> void:
	_screen.show_progress(lerpf(LOADING_SHARE, STAGED_END_SHARE, clampf(share, 0.0, 1.0)))


func _warm_up(limit_seconds: float = WARMING_LIMIT) -> void:
	var began: int = Time.get_ticks_msec()
	var quiet_since: int = began
	var compiled: int = -1

	while _seconds_since(quiet_since) < QUIET_SECONDS and _seconds_since(began) < limit_seconds:
		var count: int = _compiled_so_far()

		if count != compiled:
			compiled = count
			quiet_since = Time.get_ticks_msec()

		_screen.creep(1.0)
		await get_tree().process_frame


static func _compiled_so_far() -> int:
	return COMPILATIONS.reduce(
		func(sum: int, monitor: Performance.Monitor) -> int:
			return sum + int(Performance.get_monitor(monitor)),
		0
	)


static func _seconds_since(began_msec: int) -> float:
	return (Time.get_ticks_msec() - began_msec) / 1000.0


func _frames(count: int) -> void:
	for frame in count:
		await get_tree().process_frame
