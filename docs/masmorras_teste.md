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
- `--foes` deixa os bichos (o herói não morre); `--no-chests` pula os baús.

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
