extends Node
## Sonda óptica antes do import; esta entrada usa as rotas reais APÓS passar o preflight.
## Adicionar o MESMO arquivo aos lados A e B, sem alterar o jogo nem scripts dos roteiros.
## godot --path JOGO --resolution 1920x1080 --disable-vsync --audio-driver Dummy \
##   res://tools_src/gpu_profile/route_profile.tscn -- --family=world --only=cidade,campo,chuva
## --family=places --routes=praca_das_armas,sala_do_trono,luta_do_trono; --family=magic
## ASC_STAGE contém dados de cada quadro, fora do intervalo medido. Sem --fixed-fps ou --write-movie.

func _ready() -> void:
	call_deferred(&"_begin")


func _begin() -> void:
	var root := get_tree().root
	var args := OS.get_cmdline_user_args()
	var family := ""
	var visual := false
	var declared_capture_step := false
	for index in args:
		if index.begins_with("--family="):
			family = index.trim_prefix("--family=")
		elif index.begins_with("--visual-dir="):
			visual = true
		elif index == "--capture-fixed=60":
			declared_capture_step = true
		elif not index.begins_with("--only=") and not index.begins_with("--routes="):
			push_error("Parâmetro não permitido no ensaio pareado: " + index)
			get_tree().quit(2)
			return
	# OS.get_cmdline_args() omite flags internas do motor, incluindo --fixed-fps.
	# O coletor Python invoca o modo correto; a captura verifica o delta REAL por quadro.
	if visual != declared_capture_step:
		push_error("Captura exige --capture-fixed=60 e passo fixo real, só fora do benchmark.")
		get_tree().quit(2)
		return
	var adapter := RenderingServer.get_video_adapter_name()
	var vendor := RenderingServer.get_video_adapter_vendor()
	if (
		RenderingServer.get_current_rendering_method() != "forward_plus"
		or RenderingServer.get_current_rendering_driver_name() != "vulkan"
		or not (adapter + vendor).to_upper().contains("NVIDIA")
		or not adapter.contains("T4") or root.size != Vector2i(1920, 1080)
	):
		push_error("Dispositivo, Forward+, Vulkan e resolução precisam coincidir com a prova.")
		get_tree().quit(2)
		return
	var script_path: String
	match family:
		"world":
			script_path = "res://tools_src/gpu_profile/route_world.gd"
		"places":
			script_path = "res://tools_src/gpu_profile/route_places.gd"
		"magic":
			script_path = "res://tools_src/gpu_profile/route_magic.gd"
		_:
			push_error("Escolha --family=world, places ou magic.")
			get_tree().quit(2)
			return
	var route_script := load(script_path) as GDScript
	if not route_script or not route_script.can_instantiate():
		push_error("Roteiro não carregou: " + script_path)
		get_tree().quit(2)
		return
	seed(7)
	var route := route_script.new() as Node
	root.add_child(route)
	# A aplicação já inicializou suas opções ao entrar na árvore; só destampar a medição.
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
