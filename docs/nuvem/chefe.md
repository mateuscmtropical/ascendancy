# Cavaleiro (boss_2): continuação na nuvem

Ramo `chefe/cavaleiro-fases`. Itens P44, P48 e P49 de `docs/auditoria/2026-12-09_comparacao.md`. Desenho da luta: `docs/review/chefes_e_masmorras.md`.

## Pronto

- Três fases, 17 golpes, clipes da espada refeitos, ligações de pose exata, berserk, barra de três linhas (sobe com ele no salto).
- Prints no jogo vistos (barra, armas guardadas, um golpe por fase, as trocas).
- origin/main até o PR #219 já está no ramo, com o teste por fase do nível do chefe.
- Suíte inteira de 21/12, no commit `a744c50e` (antes dos sons novos): 2154 testes passaram e 2 falharam, `test_wilds_big_scar.gd` linha 38 (tempo: 34601 contra teto de 25000, máquina dividida) e `test_blast_ground.gd` linha 100 (textura nula no motor). Nenhum dos dois usa código do cavaleiro. Não conferi se caem também na main.

## Falta, em ordem

1. **Sons.** O dono ouviu a primeira versão e disse: "AS variações de cada som parecem o mesmo som, sem variação nenhuma. Outra coisa, os sons do personagem mesmo parece mais um ork, ogro, monstro do que um ser humano. Eu sei que é uma armadura, mas seria mais nessa pegada."
   - A segunda versão já está no ramo (43 wavs, `tools_src/compose_knight_sounds.py`), **não ouvida por ninguém**. Só medida e olhada no espectrograma.
   - Semelhança média entre variações do mesmo conjunto (1 = igual; `likeness()` no script), antes e depois: passo 0,96 e 0,70; esforço 0,91 e 0,75; corte de adaga 0,98 e 0,77; corte da espada 0,97 e 0,65; saque das adagas 0,99 e 0,86; saque da espada 0,94 e 0,33; bloqueio 0,94 e 0,65; pancada 0,92 e 0,63; sem fôlego 0,94 e 0,45. Brado (0,33) e queda (0,46) tinham uma variação só.
   - Ainda parecidos demais: saque das adagas, corte de adaga e esforço.
   - Gravações CC0 do repo que servem (`art/audio/src`). Voz de homem: `bandit_yell_haeldb_1` (0,05 a 0,65 s), `bandit_yell_haeldb_2` (0,27 a 0,8 s, cortada no fim), `bandit_grunt_haeldb_2` (0,35 a 0,6 s). A `bandit_grunt_haeldb_1` só tem som nos últimos 0,07 s: não serve. Metal: `rpg_metal_02` e `03`, `rpg_chain_01` a `03`, `rpg_item_misc_03`, `rpg_item_coins_01` a `04`. Peso: `rpg_item_stone_02`, `rock_falling`, `rock_breaking`, `cannon_blast`, `distant_explosion`. Ar: `swish_1`, `swish_5`, `fireball_whoosh`, `bow_release_saturdaysoundguy`.
   - Regra: voz entre 0,92 e 1,05 da velocidade e nenhuma gravação de criatura (o script recusa).
   - **Falta gravação humana** de respiração ofegante, brado longo e último suspiro. A respiração de hoje é ruído moldado pela vogal do grito, provisória. Candidatas que a busca deu como CC0 (conferir a licença na página; **baixar só com o sim do dono**):
     - respiração: https://freesound.org/people/scarbelly25/sounds/33939/ e https://freesound.org/people/darranambler/sounds/321669/
     - brado: https://freesound.org/people/spookymodem/sounds/249807/ , https://freesound.org/people/WelvynZPorterSamples/sounds/621338/ e https://freesound.org/people/WelvynZPorterSamples/sounds/621343/
     - esforço e morte: o pacote inteiro do HaelDB, de onde vieram as quatro do repo, https://opengameart.org/content/male-gruntyelling-sounds
   - Os 16 wavs novos ainda não têm `.import`: importar no Godot e dar commit nos `.import` gerados.
2. Rodar os testes do chefe depois dos sons (`test_no_sound_of_his_is_always_the_same_one` nunca rodou) e a suíte inteira.
3. Conferir se as duas falhas da suíte caem também na main.
4. Revisão cega do ramo, PR e merge.
5. Vídeo da luta com placa de vídeo: espera o sim do dono.
6. Modelo final das armas (frente de arte): troca em `const SWORD` e `const DAGGER` e nos pontos de guardar de `features/floor/knight_arms.gd`.

## O que está feio

- Na estocada longa, o antebraço esquerdo entra até 19 cm na barriga; no corte cruzado e no que sobe, 9 cm.
- Punho esquerdo dobrado além do natural por cerca de 0,1 s em cinco golpes de espada (até 154°) e em algumas ligações (até 169°).
- Armas provisórias. Movimento julgado só por folhas de quadros e números, não por vídeo. Dificuldade não medida.

## Comandos

```
godot --headless --path . --import
godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/unit/test_boss_rage.gd -gexit
python tools_src/compose_knight_sounds.py          # refaz os sons e imprime LIKENESS (só numpy)
gdformat --check features/floor tests/unit && gdlint features/floor tests/unit
xvfb-run godot --path . res://tests/shots/knight_shots.tscn -- --only=6_grito --shot-out=saida
```

Testes do chefe: `tests/unit/test_boss.gd`, `tests/unit/test_boss_catalog.gd`, `tests/unit/test_boss_fight.gd`, `tests/unit/test_boss_knight.gd`, `tests/unit/test_boss_phases.gd`, `tests/unit/test_boss_prize.gd`, `tests/unit/test_boss_rage.gd`, `tests/unit/test_boss_trappings.gd`, `tests/unit/test_dungeon.gd`, `tests/unit/test_hero_level.gd`. Os prints pedem Vulkan de processador (lavapipe).

## Armadilhas

- `art/animations` do cavaleiro sai do Blender 5.2.3 (`tools_src/boss_knight_moves.py`, `knight_sword_moves.py`, `knight_dagger_moves.py`, `knight_chains.py`). Mudou a pose final de um golpe, refaça as ligações.
- No relatório do Blender, 78 linhas `ARMS ... FAILED` sobraram e são as de "O que está feio" mais o punho parado no limite de 80°. `GRIP`, `SNAP` e `SEAM` têm de dar 0.
- `boss.gd` está com 497 linhas (teto 500) e no máximo 20 métodos públicos por arquivo.
- Testes com dano fixo usam `HeroLevel.blow_scale`.
- A postura de 25% e os números do berserk são do Claude, não do dono.
