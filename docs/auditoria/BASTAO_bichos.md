# Passagem de bastão: Bichos e luta

Ramo: `bichos/leitura-e-luta`. Este arquivo é a memória entre rotinas na nuvem (até 3 rodadas). Cada rodada LÊ este arquivo
primeiro, continua do ponto marcado e, ANTES de terminar, reescreve as seções "Estado" e "Próximo passo" e dá push.

## Itens desta frente
- P3 bichos de fazenda; F10 bichos atacam um por vez; F17 trava e rolamento contra dois lobos; A13 goblin; A14 bandido; A15 lobos; mais os achados da revisão: retorno de golpe, câmera de luta, vinheta de dano, morte, marcadores
Texto completo de cada item (evidência, alvo, o que falta): `docs/auditoria/2026-12-09_comparacao.md`.

## Estado (14/12/2026, fim do dia, escrito pelo orquestrador)
Último commit 2b246274 (WIP do fim do dia, sem teste: hit_sparks, grama some perto da lente, câmera de luta, marcador de trava, test_hit_sparks, fight_probe). Revisão cega de 13/12 com referência (6 situações): 5 não passam. Achados: sem retorno de golpe (sem clarão/faíscas/poeira/recuo; bloqueio com escudo = bolha branca); rastro do corte como lençol branco; inimigos pequenos na tela (nosso boneco 12–30% e inimigo 5–15% da altura contra ~45% e 35–45% nas referências: câmera mais perto é PERGUNTA ao dono, com números); lobo some no mato; tela inteira vermelha ao apanhar (deve ser só nas bordas); marcadores confusos (diamantes verdes, anel ao lado do alvo, ponto branco, barras deslocadas); sombra fica depois que o bicho some; quadrados no sumiço; queda dura; legenda de depuração; aviso de saque parado 3+ s.

## Próximo passo
Começar pelo primeiro item da lista acima que não esteja FEITO, conferindo o código atual do ramo.

## Registro das rodadas
(cada rodada acrescenta 1 bloco: data/hora UTC, commits, testes rodados com resultado, o que ficou pela metade)
