# Passagem de bastão: Magia

Ramo: `magia/bola-de-fogo-esfera`. Este arquivo é a memória entre rotinas na nuvem (até 3 rodadas). Cada rodada LÊ este arquivo
primeiro, continua do ponto marcado e, ANTES de terminar, reescreve as seções "Estado" e "Próximo passo" e dá push.

## Itens desta frente
- P16 bola de fogo esfera de 9 m; F15 toque rápido; A24 leitura das magias (explosão e cortes)
Texto completo de cada item (evidência, alvo, o que falta): `docs/auditoria/2026-12-09_comparacao.md`.

## Estado (14/12/2026, fim do dia, escrito pelo orquestrador)
Último commit d338a8ab (esfera 64x32). Revisão cega anterior: fogo cobre 60–80% da tela, recortes laranja chapados, queimado no chão parece adesivo e dura 5+ s. v13 (núcleo quente, clarão curto, faíscas, detritos, fumaça) ainda sem revisão cega. Perguntas abertas do dono: raio de dano 8,0 m contra 9 m visual; dano do toque 117,6 contra javali de 120 de vida (não mudar, é balanceamento).

## Próximo passo
Começar pelo primeiro item da lista acima que não esteja FEITO, conferindo o código atual do ramo.

## Registro das rodadas
(cada rodada acrescenta 1 bloco: data/hora UTC, commits, testes rodados com resultado, o que ficou pela metade)
