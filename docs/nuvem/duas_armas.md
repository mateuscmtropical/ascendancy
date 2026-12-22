# Uma arma em cada mão (P50): bastão da nuvem

Ramo `combate/duas-armas`, com a `origin/main` até `abe68f7a` (#220). Pedido do dono: "usar uma arma em cada mão, tipo o power stance do Elden Ring".
Referência de tudo aqui: **Elden Ring** (power stance). Duas armas do mesmo tipo batem juntas no botão da mão esquerda; de tipos diferentes, esse botão bate só com a esquerda; não há defesa.

## Estado
- **Jogo (etapa 1, aprovada):** equipar arma na esquerda, trocar com as armas na mão, clique direito bate com as duas ou só com a esquerda, segurado vira golpe forte.
- **Clipes (etapa 2):** os 35 de `tools_src/dual_moves.py` estão assados em `art/animations/melee.glb` (165 clipes; o arquivo foi de 25,6 para cerca de 34 MB).
- **O jogo ainda NÃO toca esses 35 clipes.** Os golpes das duas armas e da esquerda usam os clipes e os tempos de uma mão (`Grip.TWIN` em `moveset_blows.gd`, linha `DUAL` em `weapon_poses.gd`). Ligar é a etapa 3, que este bastão deixa para depois do sim do coordenador; a rodada 1 não ligou porque isso muda o ritmo dos golpes, ou seja, a dificuldade.

## O que a rodada 1 mudou
1. **`Slice_Off` (corte da adaga esquerda):** preparava com a mão cruzada na frente do peito e a lâmina sumia atrás das costas. Agora arma por cima do próprio ombro, com o cotovelo aberto, e termina para fora do corpo (`OFF_SLICE_COCK`; número do Claude, dono não escolheu). Lâmina fora da silhueta, visto de costas: 97% ou mais do quadro 0 ao 18 (antes 0% nos quadros 2 e 6). Do 20 em diante ela some porque o corpo já voltou à guarda.
2. **`Stab_Quick_Off`:** a pose que já estava no ramo passou, sem mudança: 84% ou mais do quadro 0 ao 14. As duas sem `FAILED`.
3. **Golpes antigos:** os 130 clipes da `origin/main` comparados com os do bake novo: **0 diferem** (pior giro 0,0000 grau, pior posição 0,00006 cm).
4. **`SCABBARD_WEAPONS` voltou para `WeaponHands`**, onde a main a tem. Sem isso, este ramo e o do inventário se juntavam sem conflito de texto e a mochila não compilava (`hero_stage.gd` usa essa lista).
5. **Testes novos:**
   - `test_dual_clips.gd`: os 35 clipes existem, têm o tamanho certo, mexem um braço e terminam na guarda; a mão da adaga esquerda fica a mais de 20 cm do meio do peito. Falha com a pose antiga (a mão chegava a 12 cm para o outro lado).
   - `test_dual_pairs.gd`: toda arma com toda arma, inclusive as dos chefes (um acerto por golpe, com a força certa); combo de três; trocar a esquerda e a direita com as armas na mão, passando pelo escudo; os seis pares (espadas, adagas, lanças, machado e maça, clavas, machado e adaga) contra todos os chefes do `BossCatalog`; nível 11 fere o dobro do nível 1 com cada par.

## Suíte GUT inteira
Rodando agora em três filas; se esta linha ainda estiver aqui, a rodada acabou antes do resultado.

## Falta
1. **Etapa 3, com o sim do coordenador:** criar os `Move` e ligar `Grip.TWIN`, a mão esquerda sozinha e a guarda `melee/Dual_Idle`. Tempos em `STRIKE_FRAMES`, `THRUST_FRAMES`, `CHAIN_FRAMES` e alcance em `EXTRA_REACH`, todos em `dual_moves.py`. Depois, a luta de 12 sementes contra dois javalis, comparada com a espada de uma mão (34% da vida perdida em média). Os números são do Claude, o dono não escolheu. Terceiro golpe, em quadros desde o começo do combo: espada 54,5 (uma mão 47), lança 46 (39), machado 67,5 (64), adaga 37 (36).
2. **Ver no PC:** vídeo do jogo com duas armas. Aqui só houve folhas do Blender, de costas.
3. **`Twin_Run_Cut`, quadro do impacto (12):** as duas espadas quase somem (0% e 7%), só nesse quadro. Não mexido. Abrir mais a esquerda em `SWEEP_AHEAD` passa do limite da mão (52°, limite 30°).
4. **`Slash_Rising_Off` tem `FAILED` herdado:** a mão desvia 64° no quadro 9, igual ao `Slash_Rising` da direita que já está na main. `Heavy_Slash_Off` e `Run_Slash_Off` põem a lâmina 4 cm na coxa.
5. **Abrir o PR** (não aberto, por ordem da rodada).

## Quando juntar com o inventário (`ui/boneco-na-bolsa`)
Ensaiado numa cópia descartável, com a constante ligada: `test_two_weapons`, `test_dual_wield`, `test_dual_pairs`, `test_inventory_places`, `test_inventory_bag`, `test_hero_stage`, `test_outfit_in_game` e `test_shown_damage` passaram.
- Trocar `LEFT_HAND_TAKES_WEAPONS` para `true` em `features/inventory/worn_gear.gd`. Com `false`, os testes de duas armas deste ramo falham, porque a esquerda recusa a arma.
- O único conflito de texto é em `docs/auditoria/2026-12-09_comparacao.md` (P50 e P51).
- `hero_stage.gd`, `_hold`: chama `WeaponPoses.hold_of` sem dizer que a esquerda é uma arma, então o boneco usa a pegada de escudo. Hoje os clipes são os mesmos e não se vê; com a etapa 3 ligada, passar o quinto argumento (`has_off_blade`). A bainha da arma esquerda também não aparece no boneco.

## Assar e conferir
O site do Blender e o itch.io (KayKit) são bloqueados na nuvem. O Blender 5.2.3 vem do PyPI, com Python 3.13; sem o KayKit, as esquivas e a morte são reaproveitadas do `melee.glb` (`REUSED`).
```
python3 -m venv --system-site-packages bv && bv/bin/pip install bpy==5.2.3
apt-get install -y libegl1 libgl1-mesa-dri libglx-mesa0      # só para desenhar as folhas
# bake inteiro (uns 5 min), grava art/animations/melee.glb
bv/bin/python tools_src/build_melee_animations.py --
# folha de uma vista; com "none" no lugar da vista, só as medidas
bv/bin/python tools_src/build_melee_animations.py -- --review /tmp/f behind Slice_Off
python3 docs/nuvem/duas_armas_folha.py /tmp/f folha.jpg behind Slice_Off     # junta os PNG (Pillow)
git show origin/main:art/animations/melee.glb > /tmp/main.glb
python3 docs/nuvem/duas_armas_compara_glb.py /tmp/main.glb art/animations/melee.glb   # numpy; espera "0 diferem"
```
No PC, com o Blender instalado: `blender -b --factory-startup -P tools_src/build_melee_animations.py [-- ...]`.
Na saída, `ARMS ... FAILED` é o braço fora do limite (punho 90°, mão desviada 30°, antebraço 1 cm no tronco) e `SEEN` é a parte da lâmina fora da silhueta, de costas, por quadro. A amostra do `ARMS` vale meio quadro; a do `SEEN`, um quadro.

## Testar
```
godot --headless --path . --import
godot --headless --audio-driver Dummy --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/unit/test_dual_pairs.gd -gexit
```
Godot 4.7.2. Suíte em partes ao mesmo tempo: dar a cada fila o seu `XDG_DATA_HOME`, senão elas dividem o `user://`.

## Armadilhas
- A importação reescreve uns 35 `.import` (acampamento, `boss_knight.glb`) que estão incompletos na própria main. Não os devolva com `git checkout` antes de testar: o Godot perde a importação e `test_boss_knight` falha. Também não entram no commit.
- A câmera do jogo é de costas: lâmina curta na frente do peito some. Mãos na altura do ombro ou mais, pontas para cima e para fora.
- `P(direita, frente, cima)` guarda a frente como y **negativo**; comparar `.y` com número cru inverte a condição.
- Abrir a lâmina de uma vez logo depois do impacto entorta a mão. Mudar pouco e medir com `none`.
- `both_arms(...)` devolve as chaves das duas mãos: repetir uma delas na mesma chamada de `pose` dá erro; montar o dicionário antes.
- `unarmed_fighter.gd` está com 500 linhas e `weapon_hands.gd` com 497, no limite do gdlint.
- Não mexer em `inventory_screen.gd`, `hero_doll.gd` e `inventory_detail.gd` (outra frente).

## Registro das rodadas
- **Rodada 1, 22/12 00:06 UTC:** commits `b89acf67` (clipes e testes) e o seguinte (`SCABBARD_WEAPONS`). O `b89acf67` saiu com autor "Claude"; os outros, com a identidade do projeto.
