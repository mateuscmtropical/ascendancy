# Passagem de bastão: Movimento e mãos livres

Ramo: `anim/movimento-e-maos`. Este arquivo é a memória entre rotinas na nuvem (até 3 rodadas). Cada rodada LÊ este arquivo
primeiro, continua do ponto marcado e, ANTES de terminar, reescreve as seções "Estado" e "Próximo passo" e dá push.

## Itens desta frente
- A17 rolamento; A18 ataque do pulo; A19 mão livre; A20 socos (pés parados, sem gravação de lado); A21 pulo parado e bloqueio andando; A05 correr armado (clipe escolhido pelo dono: propor, não trocar sem perguntar); P4 capa; P6 passo por golpe 0,3 m
Texto completo de cada item (evidência, alvo, o que falta): `docs/auditoria/2026-12-09_comparacao.md`.

## Estado (14/12/2026, fim do dia, escrito pelo orquestrador)
Último commit dae6e459 (rolamento armado encolhido, calcanhar na corrida, golpe do pulo recolhido). Agente parou esperando gravação 'depois'. Nada revisado ainda.

## Próximo passo
Começar pelo primeiro item da lista acima que não esteja FEITO, conferindo o código atual do ramo.

## Registro das rodadas
(cada rodada acrescenta 1 bloco: data/hora UTC, commits, testes rodados com resultado, o que ficou pela metade)
