class_name InventorySounds
extends Node
## Os sons do inventário: abrir e fechar a bolsa, passar o mouse e escolher um cartão, equipar,
## desequipar e trocar de aba. Cada tipo tem o próprio tocador, no barramento de efeitos, para um
## som não cortar o outro (o tique do mouse não corta o "equipado"). Tudo vem de
## tools_src/compose_interface_sounds.py.

signal played(kind: Kind)

enum Kind { OPEN, CLOSE, HOVER, SELECT, EQUIP, UNEQUIP, TAB }

const BUS: StringName = &"Effects"
const STREAM_BY_KIND: Dictionary[Kind, AudioStream] = {
	Kind.OPEN: preload("res://art/audio/ui_inventory_open.wav"),
	Kind.CLOSE: preload("res://art/audio/ui_inventory_close.wav"),
	Kind.HOVER: preload("res://art/audio/ui_card_hover.wav"),
	Kind.SELECT: preload("res://art/audio/ui_card_select.wav"),
	Kind.EQUIP: preload("res://art/audio/ui_equip.wav"),
	Kind.UNEQUIP: preload("res://art/audio/ui_unequip.wav"),
	Kind.TAB: preload("res://art/audio/ui_tab.wav"),
}
const VOLUME_DB_BY_KIND: Dictionary[Kind, float] = {
	Kind.OPEN: -4.0,
	Kind.CLOSE: -4.0,
	Kind.HOVER: -10.0,
	Kind.SELECT: -6.0,
	Kind.EQUIP: -3.0,
	Kind.UNEQUIP: -3.0,
	Kind.TAB: -6.0,
}

var _players: Dictionary[Kind, AudioStreamPlayer] = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	for kind in STREAM_BY_KIND:
		var player: AudioStreamPlayer = AudioStreamPlayer.new()

		player.stream = STREAM_BY_KIND[kind]
		player.volume_db = VOLUME_DB_BY_KIND[kind]
		player.bus = BUS
		add_child(player)
		_players[kind] = player


## Toca o som do tipo (e avisa quem escuta, para os testes).
func play(kind: Kind) -> void:
	_players[kind].play()
	played.emit(kind)
