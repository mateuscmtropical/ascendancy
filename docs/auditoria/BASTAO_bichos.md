# Passagem de bastão: Bichos e luta

Ramo: `bichos/leitura-e-luta`. Este arquivo é a memória entre rotinas na nuvem (até 3 rodadas). Cada rodada LÊ este arquivo
primeiro, continua do ponto marcado e, ANTES de terminar, reescreve as seções "Estado" e "Próximo passo" e dá push.

## Itens desta frente
- P3 bichos de fazenda; F10 bichos atacam um por vez; F17 trava e rolamento contra dois lobos; A13 goblin; A14 bandido; A15 lobos; mais os achados da revisão: retorno de golpe, câmera de luta, vinheta de dano, morte, marcadores
Texto completo de cada item (evidência, alvo, o que falta): `docs/auditoria/2026-12-09_comparacao.md`.

## Estado (15/12/2026 ~03:00 UTC, fim da rodada 2)
Da rodada 1 seguem valendo (já no ramo): HitSparks, vermelho só nas bordas, barra/cristal na cabeça, capim abrindo para o
caçador mais perto (cdbc890b), LootToast 1,4 s (990125a6), LockDot subindo no bote (045b1152). Falta gravar no PC.
Rodada 2 fez:
- c430f7b1: passada dos bichos segue a velocidade real (`features/mobs/creature_stride.gd`, `CreatureStride`; chamado em
  `CreatureBody._pace`). Antes Walk/Run tocavam sempre a 1x e o pé patinava ("goblin desliza em pé", A11/A13). Tabela
  pelo modelo vestido (boar, wolf, goblin, goblin_ragged, bandit_model) e escala do modelo × Creature.size; slimes fora
  (pulo no relógio do jogo); Attack/Hit/Death voltam a 1x. Medido headless, ritmo do clipe na velocidade do jogo:
  javali e lobo 1,00 (passeio e caça), fuga ferida 0,60; goblin (modelo de 1,2 m esticado a 1,55 m) 0,77 no passeio e
  na caça (antes 1,00 = pé indo 30% rápido demais); goblin de tanguinha (veste o goblin, 1,1 m) 1,17/1,13; bandido
  1,26 no passeio e 0,89 na corrida. Faixa 0,5..1,6: número do Claude, dono não escolheu. Falta gravar no PC
  (`tests/shots/creature_fight.tscn -- --creature=goblin --tactic=sword` ou `fight_reel --reel=move`) e revisão cega
  dos pés (riscas de 1 m).
- F18 conferido: o "!" e o empinar já saem; mas a espera de 0,6 s só vale com `is_varied` (desligado por decisão do
  dono): `CreatureRoam.notice` põe `_notice_seconds = 0` fora do variado, então o bicho corre no mesmo quadro com o "!"
  em cima. É tempo de aggro: virou pergunta ao dono (abaixo), não mexi.
- A14 "pesado sem pose própria" e "queda dura": precisam de clipe novo no Blender com tools/vendor; não dá na nuvem.
ATENÇÃO (de antes): creature_body.gd passa dos limites do gdlint (662 linhas, >20 funções públicas); a rodada 2 somou
~13 linhas e nenhuma função pública (a conta nova foi para creature_stride.gd). Separar barra/nome/cristal num
CreatureTopMarks quando nenhuma outra frente mexer no arquivo.
Perguntas ao dono (não mexer sem resposta):
1. Câmera de luta mais perto (FIGHT_RISE 0,5, FIGHT_REACH 1,0; boneco 12–30% e inimigo 5–15% da altura da tela contra
   ~45% e 35–45% nas referências).
2. Cristal verde nos bichos de fazenda: manter, baixar para a cabeça ou esconder sem mortes?
3. F18: ligar os 0,6 s de alerta (NOTICE_SECONDS) também fora do modo variado? Hoje o bicho mostra o "!" e já corre.
Arquivos .uid soltos de outros arquivos (gerados pelo import) não foram commitados.

## Próximo passo
1. Rodada 3: se não houver resposta do dono, procurar no relatório (`2026-12-09_comparacao.md`, A11, A13, A15, P3) outro
   defeito só de leitura/desenho; candidato: P3 "queda da vaca sem poeira" (poeira no instante em que o corpo bate no
   chão; achar esse instante no clipe Death, `CreatureBody.die`/`_lie_then_vanish`, e `FarmAnimal.fall`).
2. Senão, só registrar e dar push. test_creature_balance não foi rodado (lento; a mudança é só visual).

## Registro das rodadas
(cada rodada acrescenta 1 bloco: data/hora UTC, commits, testes rodados com resultado, o que ficou pela metade)

### Rodada 1 — 15/12/2026 00:18–01:15 UTC (nuvem)
Commits 1086b118, cdbc890b, 990125a6, 045b1152. Testes headless (Godot 4.7.2 linux): test_hit_sparks 3/3, test_fight_camera 10/10,
test_loot_toast 6/6, test_target_lock 12/12; e todos verdes: blow_damage_floor 5, blow_feel 14, blow_mark 8, blow_step 4,
creature 18, creature_body_draws 4, creature_death 6, creature_feel 10, creature_flinch 3, creature_leap 6, creature_models 13,
creature_night 9, creature_pack 1, creature_push 3, creature_tiers 7, creature_vanish 3, creature_voice 5, creature_world 3,
farm_animal 10, karma_crystal 4, player_stagger 14 (o novo falha com HOLD 2,6: conferido). gdformat/gdlint limpos nos arquivos tocados. Nada pela metade.

### Rodada 2 — 15/12/2026 02:08–03:05 UTC (nuvem)
Commit c430f7b1 (passada dos bichos). Teste novo test_creature_stride 3/3 (falha sem o conserto: speed_scale 1,0 em vez
de 0,6). Todos verdes headless: blow_damage_floor 5, blow_feel 14, blow_mark 8, blow_step 4, creature 18,
creature_body_draws 4, creature_death 6, creature_feel 10, creature_flinch 3, creature_leap 6, creature_models 13,
creature_night 9, creature_pack 1, creature_push 3, creature_tiers 7, creature_vanish 3, creature_voice 5,
creature_world 3, farm_animal 10, karma_crystal 4, player_stagger 14, target_lock 12, fight_camera 10, hit_sparks 3,
loot_toast 6. gdformat limpo; gdlint só os 2 avisos antigos de creature_body.gd. Nada pela metade.
