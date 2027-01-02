# Mata com 45 atores: decisão sobre o runtime de CPU

**Decisão: conservar o runtime medido.** Não se confirmou uma regressão causal repetível no ensaio de mata parada. Tampouco há suporte para prometer ganho nessa formação ou redução dos picos de quadro. O desvio foi investigado porque comparar apenas a quantidade de criaturas, sem a mesma trajetória, inicialmente indicou **+12,5%** no tempo médio de quadro (+13,1% de CPU total).

| Experimento | Resultado | Interpretação |
|---|---|---|
| Formação inicial igual, sem idade e iniciativa travadas | 4,767 → 5,365 ms (+12,5%); mesmo censo, estados finais diferentes | Sinal de investigação; não compara carga de IA igual. |
| Mesmo tick e IDs para fase da IA | −5,7% e −7,5% nos dois pares | Inverteu o sinal, mas só 23–24/45 atores acabaram iguais. |
| Mesmo tick/IDs **e** iniciativa da primeira caça | Par 1: 4,729 → 4,829 ms (+2,1%); par 2: 4,885 → 4,851 ms (−0,7%). Médias 4,807 → 4,840 ms (+0,7%) | Nas oito exposições, mesmos 45 estados finais, 15.345 decisões cada. Nem ganho nem piora persistente do tempo de quadro; o ensaio não prova equivalência perfeita. |
| Alternância das quatro rotinas B ativas dentro da mesma execução | 512 blocos aleatórios, 32 épocas, 12.288 ticks; +0,10% de parede (intervalo por época −3,42…+3,74%); CPU principal −0,08% | O sinal anterior não reapareceu ao ligar/desligar essas rotinas. O bit placebo com implementação idêntica variou −1,15%. |

A fonte comprovada de não determinismo nas trajetórias foi `CreatureFeud._init`: em `Creature.new()` o membro `_feud` sorteia o temporizador da primeira busca por presa **antes** de o chamador poder usar `seed_random`. A sonda recompõe somente esse temporizador a partir da seed prescrita e restaura o estado RNG que o jogo usaria em seguida. Não é uma correção no jogo. As cópias diagnósticas têm também uma chave de fase/tiebreak específica dos 45 atores. Resultados não autorizam afirmar qual fração da diferença inicial se devia ao timer, à idade, à composição inicial ou ao ambiente.

**Cauda e custo de processo:** no controle inteiramente pareado, p99 8,908→10,829 ms (+21,6%) no primeiro par, 8,997→8,969 ms (−0,3%) no segundo. CPU de todas as threads +5,8%/−0,2%; da principal +0,9%/−0,5%. Não descartar os picos nem tratá-los como regressão resolvida/ganho. Ver os TSV para cada exposição, e as tabelas de áreas do mundo/cidades/masmorras para as outras cargas.

Godot 4.7.2 headless, CPU interna numa afinidade de quatro núcleos, processos de cena sequenciais. Não são FPS de renderização nem medidas de VRAM da RTX 3060. Os A/B controlados acima comparam a base incremental `a9a1d088` e o runtime acumulado do PR. O A/B cumulativo a partir da main `88ebe2fe` usa as rotas originais do jogo e está identificado em separado.
