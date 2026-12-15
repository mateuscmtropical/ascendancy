# Passagem de bastão: Sistemas de combate

Ramo: `combate/roda-aggro-bloqueio`. Este arquivo é a memória entre rotinas na nuvem (até 3 rodadas). Cada rodada LÊ este arquivo
primeiro, continua do ponto marcado e, ANTES de terminar, reescreve as seções "Estado" e "Próximo passo" e dá push.

## Itens desta frente
- F16 roda de itens (desacelerar, animação de curar); F18 aviso de perseguição; A09 bloqueio com escudo recebendo golpe; A10 formas chatas rosa/amarelas na vila; A11 goblin maltrapilho cápsula verde; A12 slime grande em T; A23 lança usada como espada
Texto completo de cada item (evidência, alvo, o que falta): `docs/auditoria/2026-12-09_comparacao.md`.

## RESUMO PARA O DONO (fim das 3 rodadas da nuvem, 15/12/2026 ~04:50 UTC)
FEITO no código (todos com teste GUT; nenhum tem prova visual ainda):
- F16 roda de itens desacelera e cura com animação (f49a43b8, fc9cd41b).
- F18 "!" e 0,6 s de alerta antes da perseguição (56bbd818, fc9cd41b).
- A09 bloqueio com escudo recebendo golpe (b26ba826, 99d8111c).
- A11 goblin maltrapilho não desliza mais em pé: passo pela velocidade real (8f4c7f9f).
- A12 slime grande: postura quebra no 4º golpe seguido (388666c3).
- Ferramenta nova: `tools_src/creature_goals_by_seed.gd` (as 16 metas de test_creature_balance em várias
  sementes; tabela abaixo) e `SEEDS=` em `tools_src/creature_balance.sh` (79512940).
FALTA no PC (não dá na nuvem: sem tela, sem Blender com os pacotes do Tripo):
- Gravar e revisão cega: F16 (roda + comer), F18 (bicho a 20 m), A09 (escudo levando golpe), A11
  (`creature_fight.tscn -- --creature=goblin_ragged`), A23 (lança de lado em câmera lenta).
- A10 formas chatas rosa/amarelas: só gravando uma volta na praça para achar o que é.
- A12 segundo ataque do slime grande e A23 pose da haste da lança: Blender + pacotes do Tripo.
PERGUNTAS AO DONO:
- P5 (abaixo, em Decisões): recuo do escudo que congela o controle 0,15 s e metas de uma semente só.
  A tabela desta rodada reforça: 9 das 16 metas passam em 5/5 sementes, 7 não (ver "Rodada 3").
- P6: dividir `features/mobs/creature_body.gd` (577 linhas, o lint pede 500)? Arquivo dividido com
  outras frentes; sugestão: barra de vida, cores e "!" para `creature_bar.gd`.

## Estado (15/12/2026 ~04:50 UTC, fim da rodada 3 da nuvem — última)
Código do jogo sem mudança nesta rodada. Commits: 9959f17b e 1d246a04 (ferramenta de relatório) + este bastão.
Itens F16, F18, A09, A10, A11, A12, A23 como no resumo acima.

### Rodada 3: as 16 metas em 5 sementes (1100 = a do teste, 1137, 1174, 1211, 1248)
Comando: `godot --headless --audio-driver Dummy --path . -s tools_src/creature_goals_by_seed.gd`
(~25 min na nuvem; `-- --seeds=a,b,c --only=nome` para recortar). Código = 1d246a04 (= ac7fe196 no jogo).
| meta | passa | o que falha |
|---|---|---|
| boar_sword_1 (vence, <40%) | 5/5 | — |
| boar_sword_2 (vence, >27%) | 4/5 | 1248: vence sem perder vida (0%) |
| slime_sword_1 (vence, <15%) | 5/5 | — |
| slime_sword_5 (vence, <15%) | 2/5 | 1174 16%, 1211 32%, 1248 95% |
| slime_guard_5 (vence, >15%) | 2/5 | 1100 cai 4/5 (42,8 s), 1174 cai 1/5, 1248 cai 1/5; vence 19% e 79% |
| slime_guard_5x2 (cai) | 5/5 | — |
| wolf_guard_2 (vence, <50%) | 5/5 | — |
| wolf_guard_4 (vence, >30%) | 4/5 | 1211 cai 2/4 (21,3 s) |
| wolf_guard_4x2 (cai) | 5/5 | — |
| goblin_guard_4 (não vence) | 5/5 | — |
| goblin_guard_1 (vence) | 5/5 | — |
| goblin_magic_4 (vence) | 5/5 | vence perdendo 107% (o nível ganho no meio enche a barra) |
| goblin_magic_4x2 (cai) | 5/5 | — |
| bandit_sword_3 (vence, >60%) | 4/5 | 1137: vence com 27% |
| bandit_guard_3 (vence, 15–60%) | 5/5 | — |
| bandit_guard_3x2 (cai) | 4/5 | 1248: vence os 6 perdendo 108% |
Achados: (1) as lutas de goblin dão o MESMO placar em toda semente (a semente não chega ao goblin:
a luta não varia); (2) a falha atual do teste (slime_guard_5 na 1100) é das piores sementes dessa
meta, não um caso isolado; (3) slime_sword_5 "fácil" falha em 3/5 — a meta mais frágil depois do escudo.
Nenhum número de jogo mudou (regra: dificuldade é do dono).

### Achado da rodada 2: a meta do escudo contra 5 slimes é cara ou coroa
- Causa medida: a luta é caótica e o teste usa UMA semente (CreatureFight.FIGHT_SEED 1100). Nova opção `--seed=N` em
  `tests/shots/creature_fight.tscn` e `SEEDS="..."` em `tools_src/creature_balance.sh`. Com o código do ramo, 10
  sementes (1100, 1137, ..., 1433, passo 37): escudo x 5 slimes vence 5/10 (perdas de 10% a 79% quando vence; quando
  perde, mata 0 a 4); a própria espada sozinha x 5 slimes perde 1/10 e passa de 15% de perda em 7/10 (a meta
  "fácil, <15%" só passa na semente 1100). Lobo com escudo x 4: vence 9/10.
- O que mudou desde cb66c1af (07/12, quando passava): o recuo de 0,15 s do escudo (be4fd646, "A blow held on the
  shield is felt") desliga a física do jogador (`PlayerStagger.hold` chama `player.set_physics_process(false)`): nesse
  tempo o corpo não anda, não vira e o `UnarmedFighter.advance` para. Sem esse recuo a semente 1100 vence (5/5 em
  11,0 s, 19%, passa a meta). Testei manter o controle vivo e só empurrar os pés (`move_and_collide`, 5f60f442):
  escudo x slimes 7/10, MAS escudo x 4 lobos caiu de 9/10 para 6/10 e a meta do lobo (semente 1100) quebrou
  (2/4, caiu em 20,0 s). Mexe em dificuldade → revertido (ac7fe196) e virou a pergunta 5.
- Prints temporários usados na medição foram removidos; nada do jogo mudou nesta rodada.

## Decisões (o dono, 15/12: "pode assumir as respostas e depois só me diga")
1. F16, golpe logo depois de usar item: FICA ASSIM, estilo Elden Ring (o jogador escolhe a hora de comer; sem janela protegida). Sem código.
2. A12, slime grande: FEITO o tranco — commit "The big slime's poise breaks on the fourth blow in a row" (CreatureBlows.forced_stun / HITS_TO_BREAK): 4 golpes que passam, cada um a até 2,5 s do anterior, quebram a postura por 0,4 s (4 e 0,4 da proposta da auditoria; 2,5 s número do Claude). Os trechos de um corte contam como um golpe só. Testes novos em test_creature_feel (12/12; sem o conserto o do quarto golpe falha). Segundo ataque do slime grande: NÃO feito, precisa de clipe novo no Blender (build_slime*.py com os pacotes do Tripo, fora do git) → pendente para o PC.
3. A23, alcance da lança: JÁ É ~3,0 m, sem mudança. Conta no código: centro do golpe 1,0 m (STRIKE_REACH_BY_ATTACK.SLASH) + alcance da lança 0,6 (ItemCatalog) + linha da estocada longa 0,6 (EXTRA_REACH_BY_MOVE) + raio 0,85 = 3,05 m. Os 2,4 m da auditoria eram de antes das estocadas.
4. test_creature_balance, escudo contra 5 slimes: A META FICA (escudo vence o bando com esforço). Com o slime a 32 de energia o teste passava em 07/12 (cb66c1af); a quebra veio depois, de algo que ainda não achei. Medido nesta rodada (registro com prints temporários, já removidos): o piloto segura no escudo TODO golpe de slime (cada um custa 6,4 de vida, os 20% que passam de 32, e ~12 de estamina), fica abaixo da reserva de 40 de estamina e só corta na abertura do bicho: mata 4 em 40 s e morre aos 42,8 s com ~30 golpes segurados. Não é a mudança do braço do escudo deste ramo: com o player_combat.gd do main a luta é idêntica.

5. (PERGUNTA AO DONO, rodada 2) Recuo do escudo e metas de balanceamento. Números acima ("Achado da rodada 2").
   Opções: (a) deixar o recuo como está (congela o controle 0,15 s) e trocar as metas de uma semente por várias (ex.:
   5 sementes, a meta vale na maioria) — hoje escudo x 5 slimes falha; (b) recuo sem congelar (5f60f442, pronto para
   reaplicar com `git revert ac7fe196`) e aceitar que escudo x 4 lobos fica mais difícil; (c) só deixar o teste de
   várias sementes e reavaliar todas as 17 metas com ele. Recomendação do Claude: (c) e depois (b), porque com uma
   semente só nenhuma meta mede dificuldade de verdade (a espada sozinha contra 5 slimes passa de 15% em 7 de 10).

## Próximo passo
As 3 rodadas da nuvem acabaram. Próxima sessão (no PC do dono ou nova rotina):
1. Respostas do dono às perguntas P5 e P6. Para a P5 a recomendação do Claude segue: trocar as metas de
   uma semente por "maioria de 5 sementes" (a ferramenta já faz a conta) e depois decidir o recuo do
   escudo (5f60f442 pronto para voltar com `git revert ac7fe196`).
2. Gravações e revisões cegas da lista "FALTA no PC" do resumo.
3. Ver por que a semente não muda a luta de goblin (`tests/shots/creature_fight.gd`, onde a semente é
   passada aos bichos) — só vale mexer se as metas forem para várias sementes.
Estado dos testes no fim da rodada 3 (código 1d246a04): test_creature_feel 12/12 em 6 corridas seguidas (a
falha intermitente da rodada 2 não voltou, nem com a CPU ocupada pelo relatório); test_creature_balance
como na rodada 2 (16/17, só slime_guard_5, confirmado pela linha da semente 1100 da tabela).
Ferramentas na nuvem: Godot 4.7.2 Linux em /home/user/tools_godot (some com o contêiner); import ~20 min. Um
script `-s` que usa classes que dependem de autoload (GameSettings) não compila: ler o placar por texto.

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

### Rodada 2 — 15/12/2026 02:10–03:45 UTC (nuvem)
- Item 1 (meta do escudo x slimes): causa achada (luta caótica + recuo do escudo que congela o controle, be4fd646);
  conserto 5f60f442 quebrou a meta do lobo e foi revertido (ac7fe196); pergunta 5 ao dono com números de 10 sementes.
- 79512940: `--seed=N` em creature_fight.tscn (no commit 5f60f442, mantido) e `SEEDS=`/`TACTICS=` em creature_balance.sh.
- Testes: test_creature_balance com o conserto 15/17 (slime guard 3/5 caiu 21,6 s; wolf guard 2/4 caiu 20,0 s); sem
  ele 16/17 como antes. test_player_stagger 16/16 com o conserto (o teste novo falhava sem ele) e 15/15 depois de
  reverter. test_blow_feel 14/14, test_player_combat 18/18, test_creature_feel 12/12 (uma corrida com 11/12, intermitente).
- gdformat/gdlint zerados nos arquivos tocados. Nada pela metade.

### Rodada 3 — 15/12/2026 04:00–04:50 UTC (nuvem, última)
- Dono não respondeu a P5: nada de dificuldade mudou.
- 9959f17b, 1d246a04: `tools_src/creature_goals_by_seed.gd`, relatório das 16 metas x 5 sementes (tabela acima).
- Testes: test_creature_feel 12/12 em 6 de 6 corridas. Relatório: 80 lutas, todas com placar, nenhum erro.
- gdformat/gdlint zerados no arquivo novo. Nada pela metade. Resumo para o dono no topo.
