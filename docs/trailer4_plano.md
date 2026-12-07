# Trailer "Ascend" (trailer 4): plano

Branch `promo/trailer4` (sobre `promo/contrato`). Tudo aqui está **preparado, nada foi gravado**: a nuvem
não tem placa de vídeo nem Godot. Gravação e corte são na máquina com GPU, com os comandos do fim.

## Por que um trailer novo, e a régua

"The Contract" (12 planos de ~7 s, interface na tela, 93 s) foi reprovado ("horrível") sem nunca ter sido
comparado com nada. Este é medido contra as duas referências do dono (`docs/trailer_referencias.md`):

| | Planos | Mediana | Abertura | Clímax |
|---|---|---|---|---|
| Elden Ring (gameplay reveal) | 112 | 1,20 s | 2,2 s | 1,0 s |
| Zelda TotK #3 | 84 | 1,73 s | 1,7 s | 1,8 s |
| The Contract (reprovado) | 12 | ~7 s | 7 s | 7 s |
| **Ascend (plano)** | **63** | **1,18 s** | **2,76 s** | **~0,9 s** |

`python tools_src/trailer4_plan.py` imprime essa conta (e acusa tomada que falta, plano que passa do fim da
tomada, mediana fora de 1,15-1,8 s, abertura fora de 2-3 s, clímax lento). `cut_trailer4.py` repete a conta
com as batidas reais da trilha antes de renderizar (`--check` só mede).

## Conceito: "um dia, uma caçadora"

Um dia inteiro corre **uma vez só** em ~95 s: o relógio do jogo (`set_time_of_day`) só avança, do nascer (0,03)
ao meio-dia, pôr do sol, noite e volta ao nascer (0,95). Cada ato é um turno do dia e cada plano mostra uma
coisa nova, sem repetir lugar ou bicho em planos vizinhos:

1. **Alvorada** (0-16 s, planos de 2,8 s a 1,6 s): vila, praça, catedral, fazenda, campo, rio, serra. Ela já corre.
2. **Bestiário** (16-37 s, ~1,5 s): javali, lodo, lodo-bruto, lobo, goblin esfarrapado, goblin, bandido, cada um
   num plano de ação (golpe, esquiva, bola de fogo).
3. **Ruínas** (37-49 s, 1,2 s): bola de fogo no templo, corte no muro, no morro e no chalé, chute na porta, cerca,
   explosão pequena.
4. **Noite** (49-77 s, 1,2 s caindo para 0,8): serra ao entardecer, lobos, bandidos, goblins, lodo-bruto, pinheiros
   em chamas, taverna, e uma rajada de segundos cortes das tomadas anteriores (chamada de volta, 1,0-0,8 s).
5. **Clímax** (77-89 s): a carga de 22 s da explosão em cortes de 1,2 s a 0,8 s, o raio, o cogumelo inteiro
   (3,2 s em câmera lenta 0,5x e 4 s em velocidade normal).
6. **Calma** (~3 s): a heroína na crista ao nascer do dia, depois o título preto **ASCENDANCY** (IM FELL
   English, só o nome, sem frase).

### O que os vídeos anteriores fizeram (e por que este é outro)

| Vídeo | Fez |
|---|---|
| promo/tour, drone | passeio de câmera pela cidade, sobrevoo, pad de sinos |
| épico | orquestral (o dono não gostou) |
| marketing | lenda da Mula, cartelas Cinzel, letterbox, grão, câmera lenta |
| Uma noite em Ascendancy | plano-sequência sem corte, praça à cripta |
| Every door opens somewhere | entrar em cada loja, mosaico 4x2, música Flow 75 BPM |
| Hearth and Steel | 54 tomadas em 5 atos, ópera com explosão, ~4 s por plano |
| The Contract | missão e interface, 12 planos de ~7 s |

Este: **estrutura de relógio** (um dia correndo em vez de uma lenda, missão ou passeio), **ritmo de
referência** (63 planos, mediana 1,2 s, aceleração medida contra Elden Ring/Zelda; os anteriores tinham 12 a
54 planos de 4-7 s), **bestiário por espécie** (nenhum trailer anterior mostrou lobo, goblin e bandido),
**sem interface**, música frenética (nenhuma anterior foi) e **plano de cortes gerado em segundos e
amarrado às batidas reais** (`trailer4_plan.py`), não escrito à mão em batidas.

## Tomadas (32; cada uma é gravada sozinha)

Todas com a heroína jogada pelas entradas do jogo (`HeroPilot`, navmesh na vila), câmera atrás dela
(`over_shoulder`, `chase` ou grua por trás; as de luta sem `rig` usam a câmera do próprio jogo com a trava),
interface escondida, gráficos no máximo. Lugares e receitas de magia reaproveitados das tomadas já
aprovadas em `world_action_shots_*` e `contract_shots`.

| Tomada | Segundos de ação |
|---|---|
| `dawn_road` | 5.0 |
| `square_dash` | 3.5 |
| `cathedral_stride` | 3.5 |
| `farm_sprint` | 3.5 |
| `meadow_run` | 4.0 |
| `river_bank` | 4.0 |
| `ridge_climb` | 4.0 |
| `boar_charge` | 5.0 |
| `boar_dodge` | 5.0 |
| `slime_swarm` | 5.0 |
| `brute_slam` | 5.0 |
| `wolf_pack` | 5.0 |
| `wolf_fireball` | 4.0 |
| `goblin_rabble` | 5.0 |
| `goblin_war` | 5.0 |
| `bandit_ambush` | 5.0 |
| `fireball_temple` | 4.0 |
| `cleave_wall` | 4.0 |
| `cleave_hill` | 4.5 |
| `cleave_cottage` | 4.5 |
| `kick_the_door` | 3.5 |
| `fence_shatter` | 3.5 |
| `blast_small` | 8.0 |
| `dusk_ridge` | 4.0 |
| `wolves_dusk` | 5.0 |
| `bandits_night` | 5.0 |
| `goblins_night` | 5.0 |
| `brute_night` | 5.0 |
| `pines_fire` | 4.0 |
| `tavern_night` | 3.5 |
| `charge_rises` | 36.0 |
| `crest_dawn` | 5.0 |

## Linha do tempo (63 planos, a 152 BPM)

Início e duração já presos às batidas; "dentro" é onde o plano começa dentro da tomada (s depois do
assentamento). A duração real sai das batidas da trilha final (`beats = round(dur / período)`).

| # | Início (s) | Dura (s) | Tomada | Dentro (s) | Efeito |
|---|---|---|---|---|---|
| 1 |   0.0 | 2.76 | `dawn_road` | 2.0 |  |
| 2 |   2.8 | 1.97 | `square_dash` | 1.0 |  |
| 3 |   4.7 | 1.97 | `cathedral_stride` | 1.0 |  |
| 4 |   6.7 | 1.97 | `farm_sprint` | 1.0 |  |
| 5 |   8.7 | 1.58 | `meadow_run` | 1.0 |  |
| 6 |  10.3 | 1.58 | `farm_sprint` | 1.9 |  |
| 7 |  11.8 | 1.58 | `river_bank` | 1.5 |  |
| 8 |  13.4 | 1.18 | `river_bank` | 2.8 |  |
| 9 |  14.6 | 1.58 | `ridge_climb` | 1.0 |  |
| 10 |  16.2 | 1.58 | `boar_charge` | 1.0 |  |
| 11 |  17.8 | 1.58 | `boar_dodge` | 1.0 |  |
| 12 |  19.3 | 1.58 | `slime_swarm` | 0.6 |  |
| 13 |  20.9 | 1.58 | `brute_slam` | 1.2 |  |
| 14 |  22.5 | 1.58 | `wolf_pack` | 1.0 |  |
| 15 |  24.1 | 1.18 | `wolf_fireball` | 0.3 |  |
| 16 |  25.3 | 1.58 | `goblin_rabble` | 1.0 |  |
| 17 |  26.8 | 1.58 | `goblin_war` | 1.0 |  |
| 18 |  28.4 | 1.58 | `bandit_ambush` | 1.0 |  |
| 19 |  30.0 | 1.58 | `boar_dodge` | 3.2 |  |
| 20 |  31.6 | 1.58 | `brute_slam` | 3.0 |  |
| 21 |  33.2 | 1.58 | `goblin_war` | 3.0 |  |
| 22 |  34.7 | 1.58 | `wolf_fireball` | 2.0 |  |
| 23 |  36.3 | 1.18 | `boar_charge` | 2.8 | punch |
| 24 |  37.5 | 1.58 | `fireball_temple` | 0.5 |  |
| 25 |  39.1 | 1.18 | `cleave_wall` | 0.6 | punch |
| 26 |  40.3 | 1.58 | `cleave_hill` | 0.9 |  |
| 27 |  41.8 | 1.18 | `cleave_cottage` | 0.8 |  |
| 28 |  43.0 | 1.18 | `kick_the_door` | 0.9 | punch |
| 29 |  44.2 | 1.58 | `fence_shatter` | 0.5 |  |
| 30 |  45.8 | 1.18 | `blast_small` | 3.6 | punch |
| 31 |  47.0 | 1.58 | `cleave_cottage` | 2.6 |  |
| 32 |  48.6 | 1.18 | `dusk_ridge` | 1.0 |  |
| 33 |  49.7 | 1.58 | `wolves_dusk` | 1.0 |  |
| 34 |  51.3 | 1.18 | `bandits_night` | 1.0 |  |
| 35 |  52.5 | 1.18 | `goblins_night` | 1.0 |  |
| 36 |  53.7 | 1.58 | `brute_night` | 1.2 |  |
| 37 |  55.3 | 1.18 | `pines_fire` | 0.7 |  |
| 38 |  56.4 | 1.58 | `tavern_night` | 0.8 |  |
| 39 |  58.0 | 1.18 | `goblins_night` | 3.6 |  |
| 40 |  59.2 | 1.18 | `wolves_dusk` | 3.6 |  |
| 41 |  60.4 | 1.18 | `slime_swarm` | 2.4 | punch |
| 42 |  61.6 | 1.18 | `wolf_pack` | 2.8 | punch |
| 43 |  62.8 | 1.18 | `goblin_rabble` | 2.4 |  |
| 44 |  63.9 | 1.18 | `bandit_ambush` | 2.8 | punch |
| 45 |  65.1 | 1.18 | `fireball_temple` | 1.4 |  |
| 46 |  66.3 | 1.18 | `cleave_wall` | 1.4 | punch |
| 47 |  67.5 | 1.18 | `cleave_cottage` | 1.8 |  |
| 48 |  68.7 | 1.18 | `cleave_hill` | 2.0 | punch |
| 49 |  69.9 | 1.18 | `brute_night` | 2.8 |  |
| 50 |  71.1 | 1.18 | `goblins_night` | 2.8 | punch |
| 51 |  72.2 | 1.18 | `wolves_dusk` | 2.4 |  |
| 52 |  73.4 | 1.18 | `pines_fire` | 1.7 | punch |
| 53 |  74.6 | 0.79 | `bandits_night` | 3.0 | punch |
| 54 |  75.4 | 0.79 | `fence_shatter` | 1.5 |  |
| 55 |  76.2 | 0.79 | `kick_the_door` | 1.6 | punch |
| 56 |  77.0 | 0.79 | `dusk_ridge` | 2.4 |  |
| 57 |  77.8 | 1.18 | `charge_rises` | 12.0 |  |
| 58 |  78.9 | 1.18 | `charge_rises` | 17.0 |  |
| 59 |  80.1 | 0.79 | `charge_rises` | 20.0 |  |
| 60 |  80.9 | 0.79 | `charge_rises` | 21.6 | punch |
| 61 |  81.7 | 3.16 | `charge_rises` | 22.2 | speed=0.5, punch |
| 62 |  84.9 | 3.95 | `charge_rises` | 25.5 |  |
| 63 |  88.8 | 3.16 | `crest_dawn` | 1.0 |  |

## Narração (para o dono aprovar; a voz é gerada depois)

Voz Fish Audio "Movie Trailer Voice", sem chave aqui. Uma frase curta por bloco, como o Elden Ring, em inglês,
nunca em cima do clímax. Tempos na linha do tempo a 152 BPM.

| s | Fala | Tradução |
|---|---|---|
| 0,3 | "Before the first light..." | Antes da primeira luz... |
| 3,0 | "...a road was waiting." | ...uma estrada esperava. |
| 8,5 | "Every step, a new horizon." | Cada passo, um novo horizonte. |
| 14,8 | "And the world bites back." | E o mundo morde de volta. |
| 20,0 | "Tusk. Slime. Fang." | Presa. Lodo. Garra. |
| 26,0 | "Steel. Hunger. Greed." | Aço. Fome. Ganância. |
| 37,5 | "She came with more than steel." | Ela veio com mais que aço. |
| 41,0 | "Fire. Edge. Ruin." | Fogo. Gume. Ruína. |
| 49,0 | "When the sun fell, the hunt began." | Quando o sol caiu, a caçada começou. |
| 67,0 | "Everything, against one." | Tudo, contra uma só. |
| 77,5 | "So she gathered the sky..." | Então ela reuniu o céu... |
| 84,9 | (silêncio no raio e no cogumelo) | |
| 89,5 | "Rise." | Ergue-te. |

## Música (brief para a trilha, a gerar)

- **Frenética e de alta energia**, 150-156 BPM (a conta usa 152, o corte se adapta a qualquer tempo), ~100 s,
  cortes duros no tempo forte. Não é o orquestral "épico" de `compose_epic_music.py` (o dono não gostou).
- Híbrido: taikos e caixa em semicolcheias, baixo sintético pulsante, cordas em ostinato curto, metais só nos
  impactos; sem balada, sem passagem calma antes de ~88 s.
- Arco: 0-16 s ostinato crescendo sobre pulso de baixo (abertura mais lenta, 2,8 s por plano); 16-49 s groove
  cheio; 49-77 s mais escuro e rápido, hats a 16avos; 77-85 s riser contínuo com o coro entrando, 0,5 s de
  vácuo logo antes do raio (~84,9 s), impacto e queda com o cogumelo; 89-97 s só harpa/pad (calma) e o golpe
  final no título.
- Fonte: Google Flow Music (ver skill `creative-tools`), prompt em inglês com os pontos acima; `--analyze-only` do
  `cut_trailer4.py` confere tempo, impactos e o buraco antes do raio (usa o mesmo detector do `cut_contract_trailer.py`).

## Perguntas para o dono

1. **Rostos de perto e ângulos de cinema** (Elden Ring e Zelda usam): não pus nenhum, pela sua regra (atrás
   dela, vendo o que ela vê). Quer liberar alguns planos de rosto (85 mm) e ângulos baixos/laterais só nos
   golpes? Hoje a diferença para as referências é essa.
2. **Planos antigos no clímax** (cortes 40-55 repetem tomadas do dia dentro da noite). Prefere tomadas novas de
   noite para tudo, ou a "chamada de volta" fica?
3. Mula, missões e NPCs ficaram de fora (bichos e magias primeiro). Quer um plano curto de cada?
4. Narração em inglês (como as referências) ou em português?
5. A fala final "Rise." fica (é voz, não letreiro); o título na tela continua só o nome.
6. A heroína é a única personagem; aceita a bandida/goblin como único rosto inimigo?

## Verificações feitas (sem Godot nem GPU)

- `gdtoolkit` 4.5: `gdformat --check` e `gdlint` sem aviso em todos os `tests/promo/trailer4*.gd` e em
  `tests/unit/test_trailer4_shots.gd`; arquivos <= 500 linhas, linhas <= 100, sem laço dentro de laço, eventos por
  dicionário.
- `python tools_src/trailer4_plan.py` sem problemas (63 planos, mediana 1,18 s, todas as 32 tomadas usadas).
- `cut_trailer4.py` resolvido sobre uma grade de batidas de 152 BPM falsa: 63 planos, sem aviso (menos o
  aviso de tomada curta da calma final, corrigido na tabela).
- **Não rodei**: o Godot (o teste `test_trailer4_shots.gd`, a cena, nenhuma tomada), os encodes. As coordenadas
  vêm de tomadas já aprovadas, mas **toda tomada precisa de QA em folha de quadros** antes de entrar no corte.

## Comandos (na máquina com GPU)

```bash
mkdir -p takes
# 1) todas as tomadas, uma por arquivo (a cena grava os tempos em user://trailer4_cues.json, acumulando)
for n in dawn_road square_dash cathedral_stride farm_sprint meadow_run river_bank ridge_climb \
  boar_charge boar_dodge slime_swarm brute_slam wolf_pack wolf_fireball goblin_rabble goblin_war \
  bandit_ambush fireball_temple cleave_wall cleave_hill cleave_cottage kick_the_door fence_shatter \
  blast_small dusk_ridge wolves_dusk bandits_night goblins_night brute_night pines_fire tavern_night \
  charge_rises crest_dawn; do
  RECORD_FPS=60 bash tools_src/record.sh res://tests/promo/trailer4.tscn takes/$n.avi --shots=$n
done
# regravar uma só: o mesmo comando com o nome dela (o tempo dela no cues.json é trocado)

# 2) conferência: folha de 4 quadros por segundo de cada tomada, olhar tudo
for f in takes/*.avi; do ffmpeg -v error -y -i "$f" -vf "fps=4,scale=320:-1,tile=8x6" -frames:v 1 "${f%.avi}_folha.png"; done

# 3) plano e trilha
python tools_src/trailer4_plan.py --bpm 152
python tools_src/cut_trailer4.py --music trilha.m4a --takes takes --cues <user dir>/trailer4_cues.json \
  --fonts <pasta das fontes> --work trabalho --out saida/ascend --check

# 4) corte e entrega (ascend_full CRF 12, _leve < 98 MB 2 passes, _whatsapp <= 180 MB 2 passes aq-mode=3)
python tools_src/cut_trailer4.py --music trilha.m4a --takes takes --cues <user dir>/trailer4_cues.json \
  --fonts <pasta das fontes> --work trabalho --out saida/ascend
```

`<user dir>` é a pasta de dados do projeto do Godot (`%APPDATA%\Godot\app_userdata\Ascendancy`). Cada tomada
espera o mundo carregar (`hub.is_settled`, no máximo 25 s) antes de contar; a cue só começa ali.
