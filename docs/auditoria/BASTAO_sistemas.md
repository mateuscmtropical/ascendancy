# Passagem de bastão: Sistemas de combate

Ramo: `combate/roda-aggro-bloqueio`. Este arquivo é a memória entre rotinas na nuvem (até 3 rodadas). Cada rodada LÊ este arquivo
primeiro, continua do ponto marcado e, ANTES de terminar, reescreve as seções "Estado" e "Próximo passo" e dá push.

## Itens desta frente
- F16 roda de itens (desacelerar, animação de curar); F18 aviso de perseguição; A09 bloqueio com escudo recebendo golpe; A10 formas chatas rosa/amarelas na vila; A11 goblin maltrapilho cápsula verde; A12 slime grande em T; A23 lança usada como espada
Texto completo de cada item (evidência, alvo, o que falta): `docs/auditoria/2026-12-09_comparacao.md`.

## Estado (15/12/2026 ~01:00 UTC, fim da rodada 1 da nuvem)
Último commit da rodada: 8f4c7f9f (passo dos bichos pela velocidade real) + este bastão.
Situação de cada item, conferida no código do ramo:
- F16 roda de itens: tempo a 20% com a roda aberta, cura espalhada em ~0,7 s, mão à boca com o item e partículas (f49a43b8, fc9cd41b). Falta gravar e revisão cega no PC. A mordida logo depois de usar fica assim (Decisões 1).
- F18 aviso de perseguição: 0,6 s de alerta, "!" com tamanho fixo na tela (~7% da altura) e por cima do capim (56bbd818, fc9cd41b). Falta gravar a 20 m no PC.
- A09 bloqueio: braço do escudo cede com o clipe Shield_Hit no tranco do bloqueio (b26ba826, 99d8111c); recuo, faísca e parada já existiam. Falta gravar e revisão cega no PC.
- A10 formas chatas na vila: sem mudança; só se resolve vendo a vila gravada (não dá na nuvem). Falta gravar uma volta na praça e procurar as formas.
- A11 goblin maltrapilho: FEITO o "desliza em pé" (8f4c7f9f): causa = modelo do goblin escalado a 71% com o clipe no ritmo do goblin inteiro (pé 0,92 m/s contra corpo 1,4 m/s andando; 3,53 contra 5,2 correndo). Novo `features/mobs/creature_stride.gd` (CreatureStride: tabela da velocidade do pé de apoio por modelo e clipe, medida por `tools_src/creature_stride.gd`) e `CreatureBody._pace` põe `speed_scale` = velocidade do chão / velocidade do pé na escala (limites 0,5..2,0, número do Claude, dono não escolheu); golpe e morte voltam a 1,0. Vale para todo bicho (tamanho sorteado 70–130%). Gosma pequena e corrida do slime grande ficam sem ritmo (pulam, sem pé plantado). Falta gravar no PC: `tests/shots/creature_fight.tscn -- --creature=goblin_ragged` e conferir os pés. O resto do A11 (pequeno, some atrás do boneco) é câmera/tamanho = outra frente ou dono.
- A12 slime grande: preparo com um braço erguido e balanço de gelatina já existiam; agora também quebra de postura no 4º golpe seguido (ver Decisões 2). Falta gravar no PC (`creature_fight.tscn -- --creature=slime_brute --tactic=sword`) e o segundo ataque (Blender).
- A23 lança: estocadas já existem (sword_moves.py THRUST_*) e o alcance já é ~3,0 m (Decisões 3). "Haste colada à barriga no recuo" só se vê em vídeo; mudar a pose exige Blender + refazer melee.glb no PC. Falta gravar de lado em câmera lenta.
Observação: `features/mobs/creature_body.gd` já passava do limite de 500 linhas do gdlint antes desta rodada (568, agora 577); dividir o arquivo é trabalho à parte.

## Decisões (o dono, 15/12: "pode assumir as respostas e depois só me diga")
1. F16, golpe logo depois de usar item: FICA ASSIM, estilo Elden Ring (o jogador escolhe a hora de comer; sem janela protegida). Sem código.
2. A12, slime grande: FEITO o tranco — commit "The big slime's poise breaks on the fourth blow in a row" (CreatureBlows.forced_stun / HITS_TO_BREAK): 4 golpes que passam, cada um a até 2,5 s do anterior, quebram a postura por 0,4 s (4 e 0,4 da proposta da auditoria; 2,5 s número do Claude). Os trechos de um corte contam como um golpe só. Testes novos em test_creature_feel (12/12; sem o conserto o do quarto golpe falha). Segundo ataque do slime grande: NÃO feito, precisa de clipe novo no Blender (build_slime*.py com os pacotes do Tripo, fora do git) → pendente para o PC.
3. A23, alcance da lança: JÁ É ~3,0 m, sem mudança. Conta no código: centro do golpe 1,0 m (STRIKE_REACH_BY_ATTACK.SLASH) + alcance da lança 0,6 (ItemCatalog) + linha da estocada longa 0,6 (EXTRA_REACH_BY_MOVE) + raio 0,85 = 3,05 m. Os 2,4 m da auditoria eram de antes das estocadas.
4. test_creature_balance, escudo contra 5 slimes: A META FICA (escudo vence o bando com esforço). Com o slime a 32 de energia o teste passava em 07/12 (cb66c1af); a quebra veio depois, de algo que ainda não achei. Medido nesta rodada (registro com prints temporários, já removidos): o piloto segura no escudo TODO golpe de slime (cada um custa 6,4 de vida, os 20% que passam de 32, e ~12 de estamina), fica abaixo da reserva de 40 de estamina e só corta na abertura do bicho: mata 4 em 40 s e morre aos 42,8 s com ~30 golpes segurados. Não é a mudança do braço do escudo deste ramo: com o player_combat.gd do main a luta é idêntica.

## Próximo passo
Rodada 2:
1. Achar o commit que quebrou `test_shield_and_dodge_cut_through_a_slime_group_with_real_effort` (passava em cb66c1af, 07/12). Em vez de bisect com import (20 min cada), comparar os números entre cb66c1af e HEAD: `git diff cb66c1af HEAD -- features/mobs/creature_stats.gd features/player/player_combat.gd features/combat/vitals.gd features/combat/fighter_moves.gd features/combat/unarmed_fighter.gd tests/shots/creature_fight.gd` (custo de estamina do escudo, regeneração, parte que passa do escudo, golpe pesado dos bichos de 1cc71f1b, susto antes da caça). Luta avulsa em ~1 min: `godot --headless --audio-driver Dummy --fixed-fps 60 --path . res://tests/shots/creature_fight.tscn -- --creature=slime --tactic=guard --pack=5 --groups=1` (linha LUTA). Se a causa for um número de jogador/bicho, devolver o número antigo só se não quebrar as outras 16 metas; se for o piloto, consertar o piloto.
2. Se sobrar tempo: dividir `creature_body.gd` abaixo de 500 linhas (já passava antes), rodando os testes de bicho.
Ferramentas na nuvem: Godot 4.7.2 Linux baixado em /home/user/tools_godot (some com o contêiner); import leva ~20 min; depois de criar class_name novo, rodar `--import` de novo para o cache de classes. Apague os .uid/.import que o import cria para arquivos de outras frentes antes de terminar (o gancho de saída reclama de arquivo fora do git).

## Registro das rodadas
(cada rodada acrescenta 1 bloco: data/hora UTC, commits, testes rodados com resultado, o que ficou pela metade)

### Rodada 1 — 15/12/2026 00:20–01:00 UTC (nuvem)
- Commit 8f4c7f9f: passo dos bichos pela velocidade real (A11 "desliza em pé"), CreatureStride + teste + ferramenta de medida.
- Testes (Godot 4.7.2 headless): test_creature_stride 3/3 (sem o conserto: 2/3, falha o do goblin pequeno), test_creature_feel 10/10, test_creature_flinch 3/3, test_creature_leap 6/6, test_creature_models 13/13, test_blow_mark 8/8, test_creature_balance 16/17: falha `test_shield_and_dodge_cut_through_a_slime_group_with_real_effort` ("slime guard 4/5 caiu em 42.8 s vida perdida 200 (100%)", linha 63) — falha IGUAL sem o conserto (creature_body.gd de e3a46b14), então já vinha de antes; é meta de dificuldade, não mexi (pergunta 4 ao dono).
- gdformat/gdlint zerados nos arquivos novos; creature_body.gd segue com o aviso antigo de tamanho (já existia).
- Nada pela metade.

### Rodada 1, continuação — 15/12/2026 ~00:35–00:50 UTC (o dono liberou as decisões)
- Commit do tranco do slime grande (A12) em CreatureBlows; test_creature_feel 12/12.
- Item 4 investigado (registro acima); test_creature_balance com o tranco: 16/17, só a falha antiga do escudo contra slimes (idêntica: 4/5, caiu em 42,8 s); o tranco não mudou nenhuma meta.
