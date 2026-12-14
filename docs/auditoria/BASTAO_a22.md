# Passagem de bastão: Armas pesadas em duas mãos

Ramo: `anim/armas-duas-maos`. Este arquivo é a memória entre rotinas na nuvem (até 3 rodadas). Cada rodada LÊ este arquivo
primeiro, continua do ponto marcado e, ANTES de terminar, reescreve as seções "Estado" e "Próximo passo" e dá push.

## Itens desta frente
- A22 clava, machado, maça e adaga em duas mãos (corpo igual ao da espada, cabo curto, segunda mão)
Texto completo de cada item (evidência, alvo, o que falta): `docs/auditoria/2026-12-09_comparacao.md`.

## Estado (14/12/2026, fim do dia, escrito pelo orquestrador)
Último commit afea73ff (WIP: left_arm_grip.gd novo SkeletonModifier3D sem atraso de quadro; weapon_styles.gd estilo HEAVY para clava/machado/maça; ligação mínima em weapon_poses/weapon_hands; testes). Testes rodados: test_two_hand_grip 4 ok, test_weapon_poses 15 ok, test_heavy_two_hand 7 ok, test_two_hand_weapons 10 ok e 1 falha (palma esquerda longe do grip_off, limite 0,03 m: machado Great_Horizontal 0,038, Great_Chop 0,048, Great_Heavy 0,037; adaga Great_Thrust_Long 0,037). Próximo: alongar cabos de clava/machado/maça com grip_off ABAIXO de grip_main (tools_src/build_starter_weapons.py, build_more_weapons.py; centímetros = 'número do Claude, dono não escolheu'); adaga não muda comportamento (pergunta ao dono); clava mantém tempos do Moveset.CUT; depois tools_src/heavy_holds.py com posturas no ombro e golpes pesados com os MESMOS quadros de FighterMoves.

## Próximo passo
Começar pelo primeiro item da lista acima que não esteja FEITO, conferindo o código atual do ramo.

## Registro das rodadas
(cada rodada acrescenta 1 bloco: data/hora UTC, commits, testes rodados com resultado, o que ficou pela metade)
