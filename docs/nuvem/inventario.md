# Inventário (P51): passagem para a nuvem, 21/12, 20:40

Ramo `ui/boneco-na-bolsa`, para virar PR à `main` (ainda não aberto). Já contém os níveis (PR #219, na `main`).
Pedido e plano: item P51 de `docs/auditoria/2026-12-09_comparacao.md`. Regra: textos do jogo em inglês, conversa em português, commits em inglês. Não juntar o PR sem o coordenador mandar.

## Pronto e testado

- Boneco próprio na mochila (`hero_stage.gd`), que se veste na hora, com o jogo pausado; arrastar gira.
- Clicar num lugar do corpo filtra a grade; etiqueta "Head ×" desfaz. Abas com nome; a aba Equipment saiu; totais sob o boneco (`hero_totals.gd`); carga acima do limite em laranja.
- Grade e trilho em arquivos próprios (`bag_grid.gd`, `bag_rail.gd`).
- Dano mostrado conta nível e força (`item_stats.gd`), igual ao que o bicho leva; testado nos níveis 1 e 100.
- Arma na mão esquerda desligada por UMA constante: `WornGear.LEFT_HAND_TAKES_WEAPONS = false`. O ramo `combate/duas-armas` a liga; os testes cobrem os dois estados trocando `WornGear.left_hand_takes_weapons`.

## Acertos da revisão cega: os 5 escritos, NENHUM testado

Estão no commit `94d2aa9e` (WIP). Nele só rodaram gdformat e gdlint.

1. X recusa a peça equipada e avisa "Unequip it first" (`InventoryScreen.drop_chosen`). Teste em `test_inventory_bag.gd`.
2. Enter e duplo clique usam a comida (`_equip_here`). Teste em `test_inventory_bag.gd`.
3. Setas chegam aos lugares do corpo (`hero_doll.gd`, foco nos botões, `focus_place`). Teste em `test_inventory_places.gd`. É o mais incerto: depende de o Godot achar o vizinho a partir da grade, que está num ScrollContainer.
4. Dano da pegada atual (`ItemStats.FirstBlow`): com duas mãos, muda o primeiro golpe (`GREAT_CHAIN_BY_MOVESET`) e entra o `grip_power`. A adaga fica com uma mão. Teste em `test_shown_damage.gd`.
5. O quadro do boneco acompanha o tamanho da janela (`HeroStage._fit_world`). Sem teste.

## O que os testes já mostraram

- Antes dos acertos (`8bc6d78e` e o commit anterior): os arquivos da mochila passaram, e também `test_creature_balance`, `test_wrist_snap`, `test_sword_moves` e `test_hero_level`.
- Suíte inteira: a última completa foi em `8b45c96b`, antes de juntar os níveis: 2138 passaram, 3 falharam (javali, pulso, tronco; as três passaram depois da junção). Depois da junção a suíte NÃO foi concluída.
- A última rodada, já com os acertos, deu "Parse Error" em `inventory_screen.gd:484`. Não vale: a cópia enviada estava cortada, tirada enquanto o arquivo era gravado. O arquivo do commit está inteiro.

## Queda no OpenGL (aberta)

Só com `--rendering-method gl_compatibility`; no Vulkan (llvmpipe) o ferro com duas armas passou 5 de 5. Vestir ou tirar algo com a mochila aberta às vezes derruba o Godot:

    ERROR: FATAL: Index p_index = 0 is out of bounds (size() = 0).
       at: get (./core/templates/cowdata.h:197)
    handle_crash: Program crashed with signal 4

O rastro é só de C++, na thread de desenho. Rodadas (quedas/total):

| Caso | Quedas |
|---|---|
| este ramo, ferro com duas armas | 3/3 |
| este ramo, vestir e tirar 60 vezes | 1/2 |
| o mesmo, sem desenhar o boneco | 2/3 |
| o mesmo, com `HeroStage.mirror` desligado | 1/5 |
| o mesmo, com `--render-thread safe` | 0/5 |
| este ramo, só redesenhar a mochila, sem vestir | 0/3 |
| este ramo, vestir com a mochila fechada (1 vez) | 0/3 |
| `main` antes dos níveis, vestir e tirar 60 vezes | 0/4 |

Leitura: parece corrida da thread de desenho separada (`driver/threads/thread_model=2` em `project.godot`, que o Godot marca como experimental), e não o boneco, pois cai com ele desligado. Não está provado. A `main` não caiu em 4, então algo deste ramo a torna mais provável. Próximo passo: repetir na `main` com mais rodadas e, no ramo, trocar a tela por partes (grade, lugares, totais).

O erro `Condition "p_image.is_null() || p_image->is_empty()" is true` (`texture_storage.cpp:1617`) já existe na `main`: apareceu em 4 de 9 rodadas lá. Não derruba nada.

## Falta, em ordem

1. Rodar os testes da mochila no commit atual e consertar o que falhar.
2. Suíte inteira uma vez.
3. Olhar um print 1080p da mochila com o foco do teclado num lugar do corpo.
4. Tirar o WIP e abrir o PR para a `main`, texto em inglês, curto, sem juntar.
5. Depois que `combate/duas-armas` entrar: ligar a constante, passar `has_off_blade` a `WeaponPoses.hold_of` em `HeroStage._hold` e mostrar o dano da mão esquerda.

## Comandos

Godot 4.7.2, na raiz do projeto. A primeira vez pede importação:

    godot --headless --audio-driver Dummy --path . --import
    godot --headless --audio-driver Dummy --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/unit/test_inventory_places.gd -gexit

Arquivos da mochila: `test_shown_damage`, `test_two_weapons`, `test_inventory_places`, `test_hero_stage`, `test_inventory`, `test_inventory_bag`, `test_inventory_sounds`, `test_inventory_in_game`, `test_outfit_in_game`, `test_equipment`, `test_shop_screen`.

Print (sem GPU: `mesa-vulkan-drivers` e `VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.json`; 1 a 2 min cada):

    xvfb-run -a -s '-screen 0 1920x1080x24' godot --path . --audio-driver Dummy --rendering-driver vulkan --resolution 1920x1080 tests/shots/inventory_shots.tscn -- --shot-out=/tmp/a.png --view=bag --wear=elmo_ferro,peitoral_ferro --off=adaga --place=OFF_HAND --choose=machado --shot-delay=4

`--off` liga sozinho a arma na esquerda. Outros argumentos no topo de `tests/shots/inventory_shots.gd`.

## Armadilhas

- gdformat embaralha comentários quando um dicionário tem lambda de várias linhas: olhar o diff depois de formatar.
- Limites: 100 colunas, 500 linhas por arquivo (`item_catalog.gd` tem 497, `inventory_screen.gd` 486), 20 funções públicas (`inventory.gd` está no limite).
- `WeaponMounts.mount_both` some em `combate/duas-armas`; o boneco já usa `WeaponMounts.mount`.
- Não commitar `.import` alterado por efeito colateral.
- Não mexer em `weapon_hands.gd`, `weapon_poses.gd` nem em `features/combat`: são do ramo das duas armas.
