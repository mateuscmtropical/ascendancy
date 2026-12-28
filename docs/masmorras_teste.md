# Como testar as masmorras dos chefes

As cenas rodam o jogo de verdade, com o corpo e as teclas do herói. Chefes (`--bosses=`, separados por vírgula, sem nada são todos): `floor_boss`, `boss_2`, `boss_3`, `mini_north`, `mini_south`, `mini_southwest`, `mini_east`, `mini_island`.

## 1. O robô que anda sozinho

Da porta à sala do chefe e depois a cada baú. Não precisa de placa de vídeo.

```
godot --headless --render-thread safe --audio-driver Dummy --path . --fixed-fps 60 res://tests/walk/dungeon_walk.tscn -- --bosses=boss_2
```

- `PRESO <chefe> <lugar> <em quê> <como saiu>`: parou 3 s sem avançar. Se saiu pulando ou desviando, diz como.
- `CAIU <chefe> <lugar>`: ficou 4,5 m ou mais abaixo do caminho.
- `BAU <chefe> <lugar>`: chegou ao baú ou não.
- `MASMORRA_DATA {...}`: o resumo de cada uma. `skipped` conta os pontos a que ele só chegou transportado.
- Sem placa de vídeo o mundo de longe nunca assenta: ele espera só os pedaços em volta.
- `--foes` deixa os bichos (o herói não morre); `--no-chests` pula os baús.

Resultado de 28/12/2026, com o mundo em volta e sem bichos: ele chega à sala do chefe nas 8, sem cair do caminho e sem ficar preso em nenhum ponto dentro delas.

| Lugar | Caminho | Baús |
|---|---|---|
| `floor_boss` | 282 m | 1 de 1 |
| `boss_2` | 742 m | 15 de 21: 4 ficam atrás do elevador ou de uma alavanca, 1 no túmulo dos três fogos, e o do beco oeste o robô não soube alcançar (a busca foi corrigida, mas não rodou de novo; `test_armor_keep` anda até a sala dele) |
| `boss_3` | 218 m | 1 de 1 |
| `mini_north` | 216 m | 1 de 1 |
| `mini_south` | 250 m | 1 de 2: o outro pede o salto sobre os tocos, de propósito |
| `mini_southwest` | 178 m | 1 de 1 (do lado de fora ele desvia do aqueduto caído) |
| `mini_east` | 218 m | 1 de 1 |
| `mini_island` | 198 m | 1 de 1 |

Ele achou um defeito de verdade: os muros do cofre de minério furavam o piso do viaduto do castelo em 30 cm e prendiam o herói. Consertado em `keep_rooms.gd`, com teste em `test_armor_keep.gd`.

O robô prova que dá para passar. Não prova que uma pessoa acha o caminho.

## 2. Passo a passo, para um modelo de linguagem

`tests/walk/dungeon_step.tscn` deixa o jogo parado. A cada pedido o herói faz a ação, para, e o jogo grava a foto e um texto curto do que ele percebe. Fala por arquivos na pasta de `--room=`: lê `acao.txt`, grava `tela.jpg` e, por último, `estado.txt`. O `diario.jsonl` é só para quem confere: diz quanto do caminho foi feito.

```
godot --path . --fixed-fps 30 res://tests/walk/dungeon_step.tscn -- --bosses=boss_2 --room=/tmp/sala
echo "correr 3; virar 90; usar" > /tmp/sala/acao.txt
```

Ações, uma por linha ou separadas por `;`: `andar|correr|tras|esquerda|direita <segundos>`, `virar <graus>`, `olhar <graus>`, `pular`, `pular_correndo`, `golpe [vezes]`, `defender <segundos>`, `esquiva`, `usar`, `pocao`, `esperar <segundos>`, `fim`.

Quem joga recebe só a foto e o texto. Não dê a ele a planta nem o diário.

## 3. Fotos

- `tests/shots/dungeon_tour.tscn -- --out=<pasta>`: entrada, caminho, sala do chefe e vista de cima de cada uma, no mundo.
- `tests/shots/keep_shots.tscn -- --shot-out=<png> --regions=ABCDEFGH --views=...`: só o castelo de Aldric, montado sozinho.

## 4. As armadilhas do castelo

`tests/unit/test_keep_works.gd`: cada uma pega quem fica parado nela e deixa passar quem espera a vez, e o túmulo só abre com os três fogos.
