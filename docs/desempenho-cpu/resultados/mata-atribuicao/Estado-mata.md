# Estado inicial e relógio da IA na mata

Em Creature, o inicializador do membro _feud constrói CreatureFeud durante Creature.new(). CreatureFeud._init sorteia _look_left. Isso ocorre **antes** de o chamador aplicar seed_random, até quando essa chamada acontece antes de _ready. Assim, mesmos atores, posição, seed e contagem inicial não garantiam a mesma fase de busca por presa. Não é defeito de gameplay: só compromete o experimento.

Três protocolos independentes: formação inicial fixa; mesma idade do mundo e IDs estáveis nos 45 atores para fase/tiebreak; idade+IDs e também o temporizador de primeira busca ressorteado exclusivamente na fixture a partir da seed prescrita (o estado posterior do RNG é restaurado). O segundo e terceiro são sondas do engine, não condições de produção. População, colisão, animação e IA continuam ativas.

| Protocolo | Par | Quadro (ms) | p99 (ms) | CPU processo (ms/quadro) | CPU thread principal (ms/quadro) | Atores finais idênticos (de 45; passagens 1/2) | Decisões da IA (base→candidato, por passagem) |
|---|---|---:|---:|---:|---:|---|---|
| Formação | 1 | 4.700 → 5.732 (+22.0%) | 7.855 → 13.160 (+67.5%) | 5.521 → 6.469 (+17.2%) | 4.502 → 5.562 (+23.5%) | 26/8 | n/d |
| Formação | 2 | 4.834 → 4.998 (+3.4%) | 7.523 → 10.753 (+42.9%) | 5.531 → 6.031 (+9.0%) | 4.672 → 4.728 (+1.2%) | 6/11 | n/d |
| Tick/IDs | 1 | 5.180 → 4.886 (-5.7%) | 10.678 → 9.534 (-10.7%) | 6.073 → 5.823 (-4.1%) | 4.929 → 4.641 (-5.8%) | 23/24 | 15559→15127; 15105→14843 |
| Tick/IDs | 2 | 5.221 → 4.828 (-7.5%) | 12.082 → 8.333 (-31.0%) | 6.406 → 5.583 (-12.8%) | 4.916 → 4.659 (-5.2%) | 24/23 | 14974→15215; 14777→15105 |
| Tick/IDs/feud | 1 | 4.729 → 4.829 (+2.1%) | 8.908 → 10.829 (+21.6%) | 5.375 → 5.688 (+5.8%) | 4.571 → 4.610 (+0.9%) | 45/45 | 15345→15345; 15345→15345 |
| Tick/IDs/feud | 2 | 4.885 → 4.851 (-0.7%) | 8.997 → 8.969 (-0.3%) | 5.708 → 5.698 (-0.2%) | 4.669 → 4.643 (-0.5%) | 45/45 | 15345→15345; 15345→15345 |

No último controle, igualdade de ator compara espécie/escala/papel, XYZ, rotação, estado de IA, HP, nº de vizinhos, temporizador de busca e estado RNG, não apenas a contagem. Os processos são sequenciais sob o mesmo lock, CPU 0–3; não há uso de GPU. O tempo de CPU do processo soma todas as threads. Resultados não provam desempenho de hardware gráfico nem todos os estados do jogo.
