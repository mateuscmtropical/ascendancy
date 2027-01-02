# R1: tempo de processamento, domínio por domínio

Base `6ca11d9d`; candidato de execução `91d8a35e`. Tempo **menor é melhor**. Nas tabelas abaixo, a coluna Δ tempo usa 100 × (depois/antes − 1): negativo é redução; positivo é aumento. “Sem cronometragem” não significa zero. As unidades do lote, dos quadros e da CPU acumulada são diferentes: não somar percentuais ou tratá-los como FPS.

## Frentes de mundo (15 domínios)

|Domínio e caminho|Rotina/decisão|Antes (ms)|Depois (ms)|Δ tempo|
|---|---|---:|---:|---:|
|A03 · `features/barrow`|barrow_halts.gd::_process/text_of e OldBarrow: revisado; mantido sem alteração de produção|Sem cronometragem|—|—|
|A06 · `features/destruction`|fire_front_plan.gd::_list/cell_at: 60 frentes, 18.370 ordens|58,315|23,451|-59,79%|
|A07 · `features/floor`|hanging_ice.gd::_physics_process/_is_under e boss_fight.gd: revisado; mantido sem alteração de produção|Sem cronometragem|—|—|
|A08 · `features/hub`|tavern_crowd.gd::_process, carriage.gd::_pace: revisado; mantido sem alteração de produção|Sem cronometragem|—|—|
|A10 · `features/life`|leaf_fall.gd::_hang_emitter; tree_crowns.gd::nearest: revisado; mantido sem alteração de produção|Sem cronometragem|—|—|
|A17 · `features/road`|waysides.gd::look_around/is_settled: revisado; mantido sem alteração de produção|Sem cronometragem|—|—|
|A18 · `features/roc`|tower_roc.gd::_physics_process e roc_country.gd::_physics_process: revisado; mantido sem alteração de produção|Sem cronometragem|—|—|
|A19 · `features/sky`|day_night_cycle.gd::lamp_amount/apply_sky e sun_through_glass.gd::_process: revisado; mantido sem alteração de produção|Sem cronometragem|—|—|
|A20 · `features/town`|lamp_row.gd::_process/light_up e lantern_heron.gd: revisado; mantido sem alteração de produção|Sem cronometragem|—|—|
|A22 · `features/water`|far_lake.gd::_process; water_world.gd: revisado; mantido sem alteração de produção|Sem cronometragem|—|—|
|A23 · `features/westfold`|mill_sails.gd::turn_to/pin_at e thresher_model.gd::_process: revisado; mantido sem alteração de produção|Sem cronometragem|—|—|
|A24 · `features/wilds`|wilds_breakables.gd::_process e wilds_streamer.gd::complete_rings: revisado; mantido sem alteração de produção|Sem cronometragem|—|—|
|A25 · `world`|wilds_rivers.gd::_lock_segments_near/_ensure_rivers_around: 18 × 512 pontos, quatro consultas/ponto|55,303|47,048|-14,93%|
|A26 · `world/dungeons`|world/dungeons/dungeon_catalog.gd, dungeon_rooms.gd::_is_drawn_elsewhere: revisado; mantido sem alteração de produção|Sem cronometragem|—|—|
|A27 · `world/floors`|world/floors/*.json e world/floor_layout.gd::is_settled_at/is_in_camp: revisado; mantido sem alteração de produção|Sem cronometragem|—|—|

[Motivo concreto de cada item mantido](../estado/R1-A.tsv) · [amostras de fogo e rios](A/amostras.tsv).

## Sistemas de jogo (12 domínios)

Os valores marcados **rejeitado** são do protótipo, não entram nos ganhos entregues. Tamanhos de lote, assinaturas e motivos do descarte [na nota B](B/R1-B.md), com [todas as amostras](B/R1-B.tsv).

|Domínio · caminho|Carga do lote|No PR?|Antes (ms)|Depois (ms)|Δ tempo|
|---|---|---|---:|---:|---:|
|B01 · `core/game_settings.gd`|20 mil consultas às três seções|rejeitado|26,140|5,040|-80,72%|
|B02 · `features/audio/water_voices.gd`|em silêncio|rejeitado|7,638|7,979|+4,46%|
|B02 · `features/audio/water_voices.gd`|volume alto|rejeitado|7,981|7,083|-11,24%|
|B02 · `features/audio/water_voices.gd`|misto|rejeitado|10,173|10,742|+5,60%|
|B04 · `features/boot/loading_screen.gd`|30 mil atualizações da tela de carregamento|rejeitado|12,550|8,576|-31,66%|
|B05 · `features/combat/vitals.gd`|sem dreno|aceito|115,642|107,142|-7,35%|
|B05 · `features/combat/vitals.gd`|com dreno|aceito|103,674|84,674|-18,33%|
|B05 · `features/combat/vitals.gd`|gasto/reposição|aceito|121,960|89,794|-26,37%|
|B09 · `features/inventory/inventory.gd`|50 ciclos de ordenação das abas|aceito|190,434|116,894|-38,62%|
|B11 · `features/magic/ (partículas da carga)`|3.500 updates com 0 partículas|rejeitado|0,952|0,917|-3,63%|
|B11 · `features/magic/ (partículas da carga)`|3.500 updates com 1 partículas|rejeitado|2,706|2,469|-8,78%|
|B11 · `features/magic/ (partículas da carga)`|3.500 updates com 12 partículas|rejeitado|20,642|18,981|-8,04%|
|B11 · `features/magic/ (partículas da carga)`|3.500 updates com 24 partículas|rejeitado|38,965|36,310|-6,81%|
|B11 · `features/magic/ (partículas da carga)`|3.500 updates com 4 partículas|rejeitado|7,260|7,016|-3,36%|
|B12 · `features/map/explored_map.gd`|mapa quase vazio|aceito|5,654|1,442|-74,49%|
|B12 · `features/map/explored_map.gd`|rotas sobrepostas|aceito|6,692|1,409|-78,94%|
|B12 · `features/map/explored_map.gd`|denso aleatório|aceito|5,553|4,363|-21,42%|
|B12 · `features/map/explored_map.gd`|saturado|aceito|5,548|1,569|-71,71%|
|B12 · `features/map/explored_map.gd`|contraste sistemático|aceito|7,310|4,472|-38,82%|
|B12 · `features/map/explored_map.gd`|mapa quase vazio (primeiro protótipo)|rejeitado|5,440|1,339|-75,40%|
|B12 · `features/map/explored_map.gd`|rotas sobrepostas (primeiro protótipo)|rejeitado|5,386|1,244|-76,89%|
|B12 · `features/map/explored_map.gd`|denso aleatório (primeiro protótipo)|rejeitado|5,497|8,810|+60,25%|
|B12 · `features/map/explored_map.gd`|saturado (primeiro protótipo)|rejeitado|7,438|2,245|-69,82%|
|B12 · `features/map/explored_map.gd`|contraste sistemático (primeiro protótipo)|rejeitado|5,397|8,927|+65,41%|
|B13 · `features/mobs/creature_rings.gd`|16 mil pedidos com vaga no bando|aceito|742,554|3,876|-99,48%|
|B13 · `features/mobs/creature_rings.gd`|40 mil consultas sem nascimento|aceito|50,487|25,024|-50,44%|
|B13 · `features/mobs/creature_rings.gd`|ordenação de locais de nascimento|rejeitado|636,043|635,996|-0,01%|
|B14 · `features/player/ground_gait.gd`|parado|rejeitado|27,312|16,569|-39,34%|
|B14 · `features/player/ground_gait.gd`|marcha mista|rejeitado|28,849|29,934|+3,76%|
|B14 · `features/player/ground_gait.gd`|giro contínuo|rejeitado|33,370|34,571|+3,60%|
|B15 · `features/progress/kept_bag.gd`|inventário vazio|aceito|6,808|6,120|-10,10%|
|B15 · `features/progress/kept_bag.gd`|inventário comum|aceito|27,648|26,516|-4,09%|
|B15 · `features/progress/kept_bag.gd`|itens sorteados|aceito|56,995|54,582|-4,23%|
|B16 · `features/quests/quest_giver.gd`|NPC longe|aceito|31,698|24,169|-23,75%|
|B16 · `features/quests/quest_giver.gd`|duas áreas|aceito|32,755|26,235|-19,91%|
|B16 · `features/quests/quest_giver.gd`|após sair|aceito|32,462|25,416|-21,71%|
|B16 · `features/quests/quest_giver.gd`|reentrada invertida|aceito|33,096|26,167|-20,93%|
|B21 · `features/ui/vitals_hud.gd`|estável|rejeitado|44,015|38,608|-12,29%|
|B21 · `features/ui/vitals_hud.gd`|com gasto|rejeitado|53,872|40,121|-25,52%|
|B21 · `features/ui/vitals_hud.gd`|XP variando|rejeitado|61,358|45,059|-26,56%|

**Correção funcional adicional:** no cache `features/inventory/item_icons.gd` foi corrigido o encerramento assíncrono. [Reprodução e testes](diagnostico-icones.md); sem cronometragem de ganho para essa correção.

## Magias e transformação do chão

Cinco casos em 49 chunks com terreno e colisão byte a byte iguais. Cada linha traz tempo de parede necessário para concluir a fila e CPU de todas as threads; ambos em ms. Foram usados dois processos por versão. Para lotes curtos de CPU, a resolução de 10 ms por processo limita a leitura.

|Operação|Parede antes → depois|Δ parede|CPU antes → depois|Δ CPU|
|---|---:|---:|---:|---:|
|primeiro_impacto_borda|82,311 → 67,645|-17,82%|90,000 → 70,000|-22,22%|
|bola_de_fogo_sobre_dano|4,356 → 4,156|-4,59%|5,000 → 5,000|+0,00%|
|explosao_sobreposta|85,260 → 69,775|-18,16%|105,000 → 75,000|-28,57%|
|fronteira_dois_eixos|6,899 → 5,801|-15,92%|15,000 → 10,000|-33,33%|
|explosao_larga_frente|419,143 → 375,233|-10,48%|705,000 → 595,000|-15,60%|

[Replays, dados brutos e limites](magias/README.md).

## Painel natural do jogo (23 etapas; descritivo)

Os números abaixo são médias de dois processos por revisão, **CPU de todas as threads por quadro medido**, em ms. “Estados casam” só indica que os campos previstos coincidiram nos dois pares daquela etapa, não determinismo total. Há timeout e divergências de estado nas execuções; nenhuma média parcial ou recalibrada substitui o resultado global. [Dados e condições por execução](painel/retomada-resumo.json).

|Etapa|R0 ms/quadro|R1 ms/quadro|Δ tempo bruto|Estados casam nos dois pares?|
|---|---:|---:|---:|:---:|
|vila|5,500|4,764|-13,38%|não|
|mata|14,111|15,653|+10,93%|não|
|acampamento|10,069|9,361|-7,03%|não|
|forte|12,750|9,847|-22,77%|não|
|rua_andando|8,306|8,449|+1,72%|não|
|rua_parado|5,750|5,028|-12,56%|não|
|avenida_andando|13,685|12,200|-10,85%|não|
|avenida_parado|7,458|6,236|-16,39%|não|
|largo_andando|6,875|7,734|+12,50%|sim|
|largo_parado|4,819|5,458|+13,26%|sim|
|canal_andando|9,062|9,021|-0,46%|sim|
|canal_parado|5,847|5,458|-6,65%|sim|
|entrada_andando|10,269|10,984|+6,96%|não|
|entrada_parado|5,264|6,722|+27,70%|não|
|praca_das_armas_andando|14,412|16,341|+13,39%|não|
|praca_das_armas_parado|12,819|13,083|+2,06%|não|
|estrada_andando|13,267|18,167|+36,93%|não|
|estrada_parado|13,125|16,333|+24,44%|não|
|viaduto_andando|9,197|12,763|+38,77%|sim|
|viaduto_parado|6,583|11,236|+70,68%|sim|
|sala_do_trono_andando|11,886|21,023|+76,86%|não|
|sala_do_trono_parado|13,778|20,097|+45,87%|não|
|luta_do_trono|6,494|9,639|+48,42%|não|

**Global bruto:** 10,069 → 10,668 ms de CPU/quadro (+5,94%). **Ganho global atribuível: inconclusivo.** Não é FPS, tempo na GPU nem VRAM. [Suíte R1 3.492/3.492](integral-120-por-arquivo.tsv).
