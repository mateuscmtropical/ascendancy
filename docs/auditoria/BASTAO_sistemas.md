# Passagem de bastão: Sistemas de combate

Ramo: `combate/roda-aggro-bloqueio`. Este arquivo é a memória entre rotinas na nuvem (até 3 rodadas). Cada rodada LÊ este arquivo
primeiro, continua do ponto marcado e, ANTES de terminar, reescreve as seções "Estado" e "Próximo passo" e dá push.

## Itens desta frente
- F16 roda de itens (desacelerar, animação de curar); F18 aviso de perseguição; A09 bloqueio com escudo recebendo golpe; A10 formas chatas rosa/amarelas na vila; A11 goblin maltrapilho cápsula verde; A12 slime grande em T; A23 lança usada como espada
Texto completo de cada item (evidência, alvo, o que falta): `docs/auditoria/2026-12-09_comparacao.md`.

## Estado (14/12/2026, fim do dia, escrito pelo orquestrador)
Último commit fc9cd41b (partículas redondas e macias; marca de susto ~7% da tela). Agente estava gravando e ia para A12 e A11. Nada revisado ainda.

## Próximo passo
Começar pelo primeiro item da lista acima que não esteja FEITO, conferindo o código atual do ramo.

## Registro das rodadas
(cada rodada acrescenta 1 bloco: data/hora UTC, commits, testes rodados com resultado, o que ficou pela metade)
