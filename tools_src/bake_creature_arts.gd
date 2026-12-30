extends SceneTree
## Assa os golpes em poses dos bichos comuns (PoseClips) numa biblioteca de clipes por esqueleto,
## art/creatures/arts/<nome>_arts.res: montar na hora custaria um engasgo quando o primeiro bando
## aparece. São as poses do chefe da mesma família e as curtas (SmallClips); só entram as que algum
## repertório usa (ArtBook). Rodar de novo depois de mexer em qualquer pose dessas.
## As contas ficam em creature_art_bakery.gd.
## Uso: godot --headless --path . -s tools_src/bake_creature_arts.gd

const FOLDER: String = "res://art/creatures/arts/%s_arts.res"
const BAKERY: GDScript = preload("res://tools_src/creature_art_bakery.gd")


func _initialize() -> void:
	for kind: String in BAKERY.SOURCES:
		var error: Error = ResourceSaver.save(
			BAKERY.bake(kind), FOLDER % kind, ResourceSaver.FLAG_COMPRESS
		)

		print("%s: %s" % [kind, error_string(error)])

	quit()
