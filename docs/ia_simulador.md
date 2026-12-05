# Simulador de IA (sem janela)

Carrega o mundo de verdade (`hub` ou `wilds`), anda com um jogador-robô para o mundo carregar em volta e os bichos entrarem no alcance, lê moradores, bichos, carroças e o Boitatá a cada 0,25 s de jogo e escreve um relatório JSON. Nada do jogo depende dele (`tests/sim`).

```
godot --headless --audio-driver Dummy --fixed-fps 60 --path . -s res://tests/sim/sim_main.gd \
  -- --seed=N --minutes=M --scene=hub|wilds [--speed=K] [--out=relatorio.json] \
     [--stuck-seconds=8] [--settle-seconds=240] [--cost-probe=false]
```

- `--fixed-fps 60`: cada quadro vale 1/60 s de jogo e roda o mais rápido que a CPU deixa (determinístico). `--speed=K` multiplica `Engine.time_scale` (mais passos de física por quadro; acima de ~4 as partes que rodam em `_process`, como o Boitatá, pensam com passos grandes).
- Mesma semente, mesmo mundo e mesmo caminho do robô; o carregamento dos pedaços usa threads, então o instante exato dos achados pode variar um pouco.
- Em lote: `bash tools_src/sim_ai.sh <cena> <minutos> <semente_inicial> <quantas> [pasta] [godot]` roda as sementes em paralelo e junta tudo em `pasta/resumo.json` e `resumo.txt` (`tools_src/sim_ai_merge.py`).
- Andar novo: uma entrada em `SimScenes.profile` (cena, nós do jogador, mundo e bichos fixos).

## O que o relatório traz
`findings` (tipo, ator, segundo, posição, detalhe): `stuck` (quer andar e não sai do lugar), `inside_obstacle`, `outside_pen`, `below_ground`, `no_floor`, `embedded_in_solid`, `trip_overdue`, `arrived_short`, `unreachable_target`, `herd_scattered`, `long_fight`, `fight_flapping`, `short_fight`. `perf`: custo do quadro de física (relógio de parede e monitor do motor, média, p95, p99, máximo, piores quadros). `extra.cost_probe`: custo em ms por tipo de ator (janelas com o tipo desligado). `errors`: erros e avisos do motor agrupados.

## Limites conhecidos
- `cost_probe` desliga um tipo por janela de 240 quadros e subtrai da média: serve para ordem de grandeza (ruído de ±0,5 ms); medir custo de verdade é com o perfilador.
- O robô move o jogador por posição (sem física de jogador) e bate no Boitatá com `brain.take_hit`; bater nele em descanso o leva direto a STAGGER (episódios "curtos").
- Achados `embedded_in_solid` usam uma esfera contra corpos estáticos de camada 1: tronco e pedra do pedaço aparecem como `.../Content/Obstacles`.
- Em máquina com poucos núcleos, rodar mais sims que núcleos só alonga o tempo real; o relógio de jogo não muda.
- Morador de ronda com `pause_seconds = 0` (fonte, praça) passa pela parada em um quadro, que a leitura a cada 0,25 s não vê: por isso o estado do morador é `walking:<índice do ponto>` e cada ponto da rota fecha uma viagem e abre a seguinte. Antes disso, uma viagem ficava aberta por vários pontos e gerava `trip_overdue` e `arrived_short` falsos ("impasse" na fonte, "desvio" na praça).
