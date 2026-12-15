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
"anel ao lado do alvo": o LockDot (features/player/lock_dot.gd, follow) fica no eixo da origem do corpo × 0,55 da altura e
não acompanha o salto do bote (CreatureLeap levanta o nó _lift do CreatureBody) — candidato a conserto.
Perguntas ao dono (não mexer sem resposta): câmera de luta mais perto (FIGHT_RISE 0,5, FIGHT_REACH 1,0; boneco 12–30% e
inimigo 5–15% da altura da tela contra ~45% e 35–45% nas referências); cristal verde nos bichos de fazenda (manter, baixar
para a cabeça ou esconder sem mortes?).
Arquivos .uid soltos (gerados pelo import) não foram commitados.

## Próximo passo
1. LockDot acompanhar o bote: em lock_dot.gd follow, somar a altura do _lift (expor no CreatureBody, ex. lift_height()),
   com teste em tests/unit/test_target_lock.gd (bicho no meio do salto → ponto sobe junto).
2. Conferir A14 "pesado do variado sem pose própria" (precisa de clipe: pendência PC) e F18 (perseguição no mesmo quadro)
   se for desta frente.
3. Rodar a suíte dos bichos inteira (test_creature_*, test_target_lock, test_creature_balance) — nesta rodada só rodei
   test_hit_sparks 3/3, test_fight_camera 10/10, test_loot_toast 6/6.

## Registro das rodadas
(cada rodada acrescenta 1 bloco: data/hora UTC, commits, testes rodados com resultado, o que ficou pela metade)

### Rodada 1 — 15/12/2026 00:18–01:15 UTC (nuvem)
Commits 1086b118, cdbc890b, 990125a6. Testes headless (Godot 4.7.2 linux): test_hit_sparks 3/3, test_fight_camera 10/10,
test_loot_toast 6/6 (o novo falha com HOLD 2,6: conferido). gdformat/gdlint limpos nos arquivos tocados. Nada pela metade.
