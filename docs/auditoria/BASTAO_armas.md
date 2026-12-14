# Passagem de bastão: Animação de armas

Ramo: `combate/saque-guarda`. Este arquivo é a memória entre rotinas na nuvem (até 3 rodadas). Cada rodada LÊ este arquivo
primeiro, continua do ponto marcado e, ANTES de terminar, reescreve as seções "Estado" e "Próximo passo" e dá push.

## Itens desta frente
- P11 saque e guarda; P1 escudo como no Elden Ring; P2 espada guardada não atravessa a perna; P5 duas mãos; P7–P10 pulso, braço do escudo, segurar ataque, atacar com guarda; A01, A02 combos; A16 duas mãos correndo; rastro do corte fino
Texto completo de cada item (evidência, alvo, o que falta): `docs/auditoria/2026-12-09_comparacao.md`.

## Estado (14/12/2026, fim do dia, escrito pelo orquestrador)
Último commit 3dedde15 (couro da bainha mais claro). Revisão cega de 13/12 do saque/guarda: NÃO PASSA. Achados: pernas paradas, só braços trabalham, cabeça fixa; sem antecipação nem assentamento (escudo ~0,25 s, espada ~0,15 s, simultâneos); escudo flutua nas costas acima do ombro; espada guardada vista de trás parece lâmina solta sem bainha; pegadas de duas mãos e socos ilegíveis pela câmera traseira; braço contorcido atrás da cabeça; espada e escudo se sobrepõem no peito; bainha atravessa antebraço/coxa e balança como pêndulo; pose de mão na cintura; legendas 'por trás/de frente' trocadas na gravação. Commits de 14/12 depois disso (5624e435 bainha no cinto, joelhos dobram, preparo e assentamento; 3dedde15) ainda sem revisão. A22 saiu desta frente (ramo anim/armas-duas-maos); A05/A17–A21/P4/P6 saíram (anim/movimento-e-maos); A23 saiu (combate/roda-aggro-bloqueio).

## Próximo passo
Começar pelo primeiro item da lista acima que não esteja FEITO, conferindo o código atual do ramo.

## Registro das rodadas
(cada rodada acrescenta 1 bloco: data/hora UTC, commits, testes rodados com resultado, o que ficou pela metade)
