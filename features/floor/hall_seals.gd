class_name HallSeals
extends Node
## Os salões da masmorra fechada se trancam com o herói dentro: a grade por onde ele veio cai atrás
## dele e só sobe quando as armaduras do salão caem. Dono (02/01): "ao entrar na sala, deveria
## bloquear eu voltar, pois as armaduras não conseguem me seguir".
##
## Ninguém fica preso: a grade só está fechada enquanto o herói está de pé naquele salão e há
## armadura viva nele. Quem cai acorda no degrau de fora, quem volta a uma partida salva também, e
## nos dois casos ela já está no alto quando ele torna a entrar.

## Quantos metros para dentro da porta ele tem de estar, para ela não cair em cima dele.
const PAST: float = 3.4

var halls: KeepHalls
## Cômodo -> a grade da entrada dele.
var gates: Dictionary[String, HallGate] = {}


func _physics_process(_delta: float) -> void:
	if halls.hero == null:
		return

	for title in gates:
		_mind(title, gates[title])


func _mind(title: String, gate: HallGate) -> void:
	var band: HallGuards = halls.guards[title]

	if halls.here() != title:
		if not gate.is_open:
			gate.lift()

		return

	if not gate.is_open:
		band.settle()

	if band.left() == 0:
		gate.open()
	elif gate.is_open and _is_past(gate) and not PlayerCombat.is_fallen(halls.hero):
		gate.slam()


func _is_past(gate: HallGate) -> bool:
	return absf(gate.to_local(halls.hero.global_position).z) >= PAST
