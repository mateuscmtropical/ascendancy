extends SceneTree
## Compila de verdade os shaders pedidos (o --headless não compila nenhum): desenha um quad com
## cada um na frente da câmera por alguns quadros. Erro sai como "SHADER ERROR" na saída.
## Uso (nuvem sem placa, Vulkan por software):
## SHADERS=res://art/shaders/a.gdshader,res://art/shaders/b.gdshader \
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --rendering-driver vulkan \
##   --audio-driver Dummy --path . -s .claude/skills/godot-run/scripts/compile_shaders.gd

const FRAMES_TO_DRAW: int = 5

var _frames: int = 0


func _initialize() -> void:
	var paths: PackedStringArray = OS.get_environment("SHADERS").split(",", false)
	var stage: Node3D = Node3D.new()
	var camera: Camera3D = Camera3D.new()

	root.add_child(stage)
	stage.add_child(camera)
	camera.position = Vector3(0.0, 0.0, 3.0)

	for path in paths:
		var material: ShaderMaterial = ShaderMaterial.new()
		var quad: QuadMesh = QuadMesh.new()
		var instance: MeshInstance3D = MeshInstance3D.new()

		material.shader = load(path)
		quad.material = material
		instance.mesh = quad
		stage.add_child(instance)
		print(
			(
				"SHADER DRAWN %s (%d parâmetros)"
				% [path, material.shader.get_shader_uniform_list().size()]
			)
		)


func _process(_delta: float) -> bool:
	_frames += 1

	return _frames > FRAMES_TO_DRAW
