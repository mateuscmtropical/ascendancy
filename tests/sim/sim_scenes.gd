class_name SimScenes
extends RefCounted
## Mundos que o simulador sabe carregar. Cada um só configura: cena, onde ficam o jogador, os
## bichos do mundo gerado e os bichos fixos da cena, e como o jogo começa. Andar novo = entrada nova
## em `profile`.

const HUB_BOITATA_YARD: Vector3 = Vector3(2.0, 0.0, 3.0)


## Perfil do mundo: path, player, streamer, fauna (caminhos de nó), static_roots (pais dos bichos
## fixos da cena), boot (Callable que começa o jogo), roam_radius (m do passeio do robô).
static func profile(scene_name: String) -> Dictionary:
	var profiles: Dictionary[String, Dictionary] = {
		"hub":
		{
			"path": "res://features/hub/hub.tscn",
			"player": "Player",
			"streamer": "WildsStreamer",
			"fauna": "OpenWorld/Creatures",
			"static_roots": ["Carriages"],
			"boot": _boot_hub,
			"roam_radius": 260.0,
		},
		"wilds":
		{
			"path": "res://features/wilds/wilds.tscn",
			"player": "Player",
			"streamer": "Streamer",
			"fauna": "OpenWorld/Creatures",
			"static_roots": [],
			"boot": _boot_nothing,
			"roam_radius": 320.0,
		},
	}

	return profiles.get(scene_name, {})


static func names() -> PackedStringArray:
	return PackedStringArray(["hub", "wilds"])


static func _boot_hub(world: Node) -> void:
	(world as Hub).start_playing(CharacterSelect.Choice.MALE)


static func _boot_nothing(_world: Node) -> void:
	pass
