# Uma arma em cada mão (P50): passagem para a nuvem, 21/12

Ramo `combate/duas-armas`, já com a `origin/main` até `e993d2d4` (#218 e #219). Pedido do dono: "usar uma arma em cada mão, tipo o power stance do Elden Ring".

## Pronto
- **Jogo (etapa 1, aprovada):** equipar arma na esquerda, clique direito bate com as duas, 12 testes em `test_dual_wield.gd`. Os golpes das duas juntas ainda tocam os clipes de uma mão (`Grip.TWIN` em `features/combat/moveset_blows.gd`).
- **Poses (etapa 2), em `tools_src/dual_moves.py`, 35 clipes:** guarda; 18 golpes das duas armas (espadas, adagas, lanças, par pesado, segurado, correndo, rolagem); 16 só da esquerda (`*_Off`).
- **Aprovado pelo coordenador nas folhas de costas:** espadas, lanças, corrida, rolagem; espada, machado e lança só da esquerda.
- **Medido no fim (código deste ramo):** as 18 duplas, a guarda, `Stab_Quick_Off` e `Slice_Off` sem nenhum `FAILED`.
- **Visto de costas, parte da lâmina sem o corpo na frente nem atrás (`SEEN`):** tesoura, abertura e estocada das adagas têm ao menos uma lâmina com 67% ou mais em todo quadro medido. `Stab_Quick_Off` 84% ou mais do quadro 0 ao 14. `Slice_Off` 97% ou mais do 8 ao 18; some no 2 e no 6, quando a lâmina cruza na frente do corpo. No par pesado, o machado direito tem 89% ou mais do impacto em diante em `Twin_Smash` e `Twin_Heavy_Smash`.
- **Terceiro golpe, em quadros a 30 fps desde o começo do combo, nunca antes do de uma mão:** espada 54,5 (47), lança 46 (39), machado 67,5 (64), adaga 37 (36).
- **Testes depois de juntar o #218:** 11 arquivos passaram (`roll_cut`, `roll_commitment`, `weapon_movesets`, `dual_wield`, `two_weapons`, `sword_moves`, `wrist_snap`, `creature_balance`, `thrust_level`, `boss_fight`, `heavy_in_game`).

## Falta
1. **Olhar e aprovar** as folhas finais de costas de `Stab_Quick_Off`, `Slice_Off`, `Twin_Smash` e `Twin_Heavy_Smash`. As poses mudaram pouco depois das últimas imagens; a versão final só foi medida, não desenhada.
2. **Quadro do impacto de `Twin_Run_Cut` (12):** as duas espadas quase somem (0% e 7%); nos quadros vizinhos aparecem. Abrir mais a esquerda em `SWEEP_AHEAD` passa do limite da mão (com `face` em -0,55 deu 52°, limite 30°); tentar a mão mais alta, ou deixar o rastro mostrar.
3. **`Slash_Rising_Off` tem FAILED:** mão desviada 64° no quadro 9. Conferir se o `Slash_Rising` da direita tem o mesmo; se tiver, é herdado. `Heavy_Slash_Off` e `Run_Slash_Off` põem a lâmina 4 cm na coxa.
4. **Assar o `melee.glb`:** o do ramo é igual ao da main e **não tem** os 35 clipes. O bake completo foi parado no meio.
5. **Clipes antigos idênticos:** com o `sword_rig.py` deste ramo e as poses de `b83d980b`, os 130 clipes saíram com zero diferença. Falta repetir com o `melee.glb` da main de agora, que mudou depois (`GREAT_SMASH_SIDE`).
6. **Testes depois de juntar o #219:** não rodaram.
7. **Etapa 3, só com o sim do coordenador:** criar os `Move` e ligar as tabelas `Grip.TWIN` e a mão esquerda. Tempos em `STRIKE_FRAMES`, `THRUST_FRAMES`, `CHAIN_FRAMES` e alcance em `EXTRA_REACH`, todos em `dual_moves.py`. Depois, a luta de 12 sementes contra dois javalis, comparada com a espada de uma mão (34% da vida perdida em média). Os números são do Claude, o dono não escolheu.

## Assar e conferir
```
# Blender 5.2.3 Linux: https://download.blender.org/release/Blender5.2/blender-5.2.3-linux-x64.tar.xz
python3 tools_src/fetch_assets.py kaykit
# bake inteiro, grava art/animations/melee.glb
blender -b --factory-startup -P tools_src/build_melee_animations.py
# folha de uma vista; com "none" no lugar da vista, só as medidas
blender -b --factory-startup -P tools_src/build_melee_animations.py -- --review /tmp/f behind Slice_Off
python3 docs/nuvem/duas_armas_folha.py /tmp/f folha.jpg behind Slice_Off     # junta os PNG (Pillow)
git show origin/main:art/animations/melee.glb > /tmp/main.glb
python3 docs/nuvem/duas_armas_compara_glb.py /tmp/main.glb art/animations/melee.glb   # numpy; espera "0 diferem"
```
Na saída, `ARMS ... FAILED` é o braço fora do limite (punho 90°, mão desviada 30°, antebraço 1 cm no tronco) e `SEEN` é a parte da lâmina fora da silhueta, de costas, por quadro. A amostra do `ARMS` vale meio quadro; a do `SEEN`, um quadro.

## Testar
```
godot --headless --path . --import
godot --headless --audio-driver Dummy --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/unit/test_dual_wield.gd -gexit
```
Godot 4.7.2. Rodar também tudo que cita `UnarmedFighter`, `WeaponHands`, `PlayerOutfit` ou `MovesetBlows`, mais `test_sword_moves.gd` e `test_wrist_snap.gd`.

## Armadilhas
- A câmera do jogo é de costas: lâmina curta na frente do peito some. Mãos na altura do ombro ou mais, pontas para cima e para fora.
- `P(direita, frente, cima)` guarda a frente como y **negativo**; comparar `.y` com número cru inverte a condição.
- Abrir a lâmina de uma vez logo depois do impacto entorta a mão. Mudar pouco e medir com `none`.
- `both_arms(...)` devolve as chaves das duas mãos: repetir uma delas na mesma chamada de `pose` dá erro; montar o dicionário antes.
- `unarmed_fighter.gd` está com 500 linhas, no limite do gdlint.
- Não mexer em `inventory_screen.gd`, `hero_doll.gd` e `inventory_detail.gd` (outra frente).
