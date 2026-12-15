# Passagem de bastão: Bichos e luta

Ramo: `bichos/leitura-e-luta`. Este arquivo é a memória entre rotinas na nuvem (até 3 rodadas). Cada rodada LÊ este arquivo
primeiro, continua do ponto marcado e, ANTES de terminar, reescreve as seções "Estado" e "Próximo passo" e dá push.

## Itens desta frente
- P3 bichos de fazenda; F10 bichos atacam um por vez; F17 trava e rolamento contra dois lobos; A13 goblin; A14 bandido; A15 lobos; mais os achados da revisão: retorno de golpe, câmera de luta, vinheta de dano, morte, marcadores
Texto completo de cada item (evidência, alvo, o que falta): `docs/auditoria/2026-12-09_comparacao.md`.

## Estado (15/12/2026 ~01:10 UTC, fim da rodada 1)
Conferido no código do ramo: já estão FEITOS (commits d327eb20, def272e0, 05b6a635, be4fd646, c60a422a) o retorno de golpe
(HitSparks: estrela, faíscas, poeira; no escudo faíscas sem poeira), o vermelho só nas bordas, a sombra que ficava, as
faíscas redondas no sumiço (eram quadrados), barra e cristal seguindo a cabeça. Rodada 1 fez:
- 1086b118: test_hit_sparks.gd estava meio mesclado (erro de parse) desde o WIP 2b246274; consertado. O teste "faíscas voam"
  lia capture_aabb, que fica vazio headless (nenhum quadro desenhado): trocado por "a explosão sai da árvore depois de
  LIFE_SECONDS". fight_probe voltou a ficar fora do git (.gitignore).
- cdbc890b: lobo some no mato SEM trava: o capim que encolhe na linha câmera→alvo agora usa o caçador mais perto quando
  não há trava (PlayerCamera.sight_target_for). Falta gravar e revisão cega no PC.
- 990125a6: aviso de saque (LootToast) ficava 3,25 s parado; HOLD_SECONDS 2,6 → 1,4 (número do Claude, dono não escolheu).
Não reproduzi/sem conserto aqui: "legenda de depuração" (só há Label nas cenas de tests/shots; provavelmente da gravação);
"queda dura" (precisa de clipe Death novo no Blender com pacotes de tools/vendor: pendência para o PC do dono);
- 045b1152: "anel ao lado do alvo": o LockDot ficava no chão enquanto o lobo saltava no bote (CreatureLeap levanta 1 m o nó
  _lift); agora soma CreatureBody.lift_offset(). Teste novo em test_target_lock (falha sem o conserto). Falta gravar no PC.
  ATENÇÃO: creature_body.gd já passava dos limites do gdlint antes desta rodada (643 linhas > 500, mais de 20 funções
  públicas); a rodada somou 1 função. Separar uma responsabilidade (ex. barra/nome/cristal num CreatureTopMarks) é tarefa
  para quando nenhuma outra frente estiver mexendo no arquivo.
Perguntas ao dono (não mexer sem resposta): câmera de luta mais perto (FIGHT_RISE 0,5, FIGHT_REACH 1,0; boneco 12–30% e
inimigo 5–15% da altura da tela contra ~45% e 35–45% nas referências); cristal verde nos bichos de fazenda (manter, baixar
para a cabeça ou esconder sem mortes?).
Arquivos .uid soltos (gerados pelo import) não foram commitados.

## Próximo passo
1. Conferir A14 "pesado do variado sem pose própria" e "queda dura" (precisam de clipes novos: pendência para o PC, com
   tools/vendor) — se não der na nuvem, só registrar.
2. Ver F18 (bichos entram em perseguição no mesmo quadro em que veem o boneco) no relatório e no código (creature.gd,
   NOTICE_SECONDS): se for só leitura/desenho, consertar; se mexer em tempo de aggro, virar pergunta ao dono.
3. Suíte dos bichos já roda limpa (lista no registro); test_creature_balance não foi rodado (lento).

## Registro das rodadas
(cada rodada acrescenta 1 bloco: data/hora UTC, commits, testes rodados com resultado, o que ficou pela metade)

### Rodada 1 — 15/12/2026 00:18–01:15 UTC (nuvem)
Commits 1086b118, cdbc890b, 990125a6, 045b1152. Testes headless (Godot 4.7.2 linux): test_hit_sparks 3/3, test_fight_camera 10/10,
test_loot_toast 6/6, test_target_lock 12/12; e todos verdes: blow_damage_floor 5, blow_feel 14, blow_mark 8, blow_step 4,
creature 18, creature_body_draws 4, creature_death 6, creature_feel 10, creature_flinch 3, creature_leap 6, creature_models 13,
creature_night 9, creature_pack 1, creature_push 3, creature_tiers 7, creature_vanish 3, creature_voice 5, creature_world 3,
farm_animal 10, karma_crystal 4, player_stagger 14 (o novo falha com HOLD 2,6: conferido). gdformat/gdlint limpos nos arquivos tocados. Nada pela metade.
