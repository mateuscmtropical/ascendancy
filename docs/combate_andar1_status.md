# Estado do combate do andar 1 (`combate/andar1`)

Desenho em `docs/combate_andar1.md`. Esta nota diz o que já está no ramo, o que falta e como conferir.

## Feito
- `Vitals` (vida vermelha, mana azul, estamina verde), barras do HUD e XP fina (`features/ui/vitals_hud.gd`).
- Jogador: escudo de frente, esquiva (Alt), XP e nível, morte e volta na vila (`player_combat.gd`, `player_dodge.gd`).
- Magia tira a mana ao soltar; cancelar não gasta. Magia própria não fere quem lança.
- Bichos protótipo (cápsula colorida) em anéis em volta da vila: javali, slime, lobo, goblin
  (`features/mobs/creature.gd`, `creature_body.gd`, `creature_rings.gd`); apanham, morrem, dão XP e o
  bando morto volta 90 s depois.
- Piloto roteirizado `tests/shots/creature_fight.tscn` (`--creature`, `--tactic=sword|guard|magic`,
  `--pack`) imprime uma linha `LUTA` por luta (abates, tempo, vida perdida, morreu?);
  `tools_src/creature_balance.sh` roda o placar inteiro.
- Metas travadas em `tests/unit/test_creature_balance.gd` (cada uma falha se o número sair da meta):
  javali fácil; slime sozinho quase sem dano; bando de slimes cobra vida; dois lobos derrubam (ou
  quase) só com espada; escudo e esquiva vencem dois lobos; acampamento de goblins vence espada e
  escudo; bola de fogo vence o acampamento; goblin puxado sozinho cai na espada e escudo.

## Falta
- Modelos finais dos bichos (rotina de criaturas, ramos `bichos/*`); hoje são cápsulas.
- Ver o fps com 24 bichos vivos no PC alvo (aqui não há placa de vídeo).
- Jogar de verdade e afinar a sensação (número de dano, tranco, parada no golpe) com o dono.

## Conferir
- `godot --headless --audio-driver Dummy --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/unit/test_creature_balance.gd -gexit`
- `bash tools_src/creature_balance.sh godot`

## Rodadas
- 2026-12-06: placar e metas de dificuldade (8/8); meta do goblin puxado sozinho; nota de estado; PR em
  rascunho. Suíte inteira (Linux headless): 1079 passam, 3 falham, as mesmas de antes no `main`
  (`test_fireball_trail` x2, `test_render_waits` x1), consertadas no PR #164 (`testes/conserto-suite`).
