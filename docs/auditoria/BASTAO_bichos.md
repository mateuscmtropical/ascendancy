# Passagem de bastão: Bichos e luta

Ramo: `bichos/leitura-e-luta`. Este arquivo é a memória entre rotinas na nuvem (até 3 rodadas). Cada rodada LÊ este arquivo
primeiro, continua do ponto marcado e, ANTES de terminar, reescreve as seções "Estado" e "Próximo passo" e dá push.

## Itens desta frente
- P3 bichos de fazenda; F10 bichos atacam um por vez; F17 trava e rolamento contra dois lobos; A13 goblin; A14 bandido; A15 lobos; mais os achados da revisão: retorno de golpe, câmera de luta, vinheta de dano, morte, marcadores
Texto completo de cada item (evidência, alvo, o que falta): `docs/auditoria/2026-12-09_comparacao.md`.

## Estado (15/12/2026 ~04:30 UTC, fim da rodada 3 — ÚLTIMA rodada na nuvem)
### Resumo para o dono
FEITO no ramo (tudo com teste GUT headless verde; nada gravado em vídeo, a nuvem não tem tela):
- Rodada 1: faíscas no golpe (HitSparks), vermelho de dano só nas bordas, barra/cristal sobre a cabeça, capim abrindo
  para o caçador mais perto (cdbc890b), aviso de saque 1,4 s (990125a6), ponto da trava subindo com o lobo no bote
  (045b1152).
- Rodada 2: passada dos bichos segue a velocidade real (c430f7b1, `CreatureStride`): goblin parou de "deslizar em pé"
  (clipe a 0,77x), bandido 1,26x/0,89x, fuga ferida 0,60x. Faixa 0,5..1,6 = número do Claude.
- Rodada 3: poeira na queda (3376b82c, 0fa681fa; P3 "queda da vaca sem poeira"). `features/mobs/fall_dust.gd`
  (`FallDust`): o instante em que o corpo bate é lido do próprio clipe de morte (`thud_seconds`: a trilha de posição que
  mais anda, senão o giro que mais gira, no primeiro quadro a partir do qual fica a 15% do fim; sem nada legível, 60% do
  clipe), e nesse instante sai no chão embaixo do corpo um anel baixo de poeira que rola para fora e some, mais umas
  pedrinhas pulando, tudo do tamanho da altura do bicho. Ligado em `CreatureBody.die` (`_raise_dust_at`), então vale
  para bichos de luta e de fazenda. Medido headless (bate / dura): vaca 0,67/1,29 s, porco 0,67/1,29, cavalo
  0,60/1,12, javali 0,73–0,87/1,6–1,73, lobo 0,80–1,20/1,5–1,73, goblin 0,97–1,20/1,4–1,9. Tamanho, cor, quantidade e
  tempo da poeira (anel 0,55×altura, 14 nuvens de 0,9 s, 10 pedrinhas) = número do Claude, dono não escolheu. O
  "quique" do corpo não foi feito (pede clipe novo no Blender).
FALTA GRAVAR E REVISÃO CEGA NO PC (por ordem de valor):
1. Poeira da queda: `tests/shots/creature_fight.tscn -- --creature=boar --tactic=sword` (ver o bicho morrer) e um
   porco/vaca da fazenda morrendo; conferir se a poeira sai no instante do baque (não antes, não no fim) e se aparece
   na distância da câmera de luta; à noite ela é sem sombra/sem luz (unshaded, igual às faíscas): ver se não brilha.
2. Pés dos bichos com as riscas de 1 m (`fight_reel --reel=move` ou `creature_fight --creature=goblin`).
3. Os itens da rodada 1 (faíscas, bordas vermelhas, barra, LootToast, LockDot) ainda sem vídeo de conferência.
PENDENTE NO PC (precisa de Blender + tools/vendor): A14 pose própria do pesado e queda dura; quique na queda dos bichos.
DÍVIDA: creature_body.gd passa dos limites do gdlint (agora ~690 linhas, >20 funções públicas; a rodada 3 somou só
funções privadas). Separar barra/nome/cristal num `CreatureTopMarks` quando nenhuma outra frente mexer no arquivo.
### Perguntas ao dono (não mexer sem resposta)
1. Câmera de luta mais perto? (FIGHT_RISE 0,5, FIGHT_REACH 1,0; boneco 12–30% e inimigo 5–15% da altura da tela contra
   ~45% e 35–45% nas referências.)
2. Cristal verde nos bichos de fazenda: manter, baixar para a cabeça ou esconder sem mortes?
3. F18: ligar os 0,6 s de alerta (NOTICE_SECONDS) também fora do modo variado? Hoje o bicho mostra o "!" e já corre.
4. Poeira da queda: gostou do tamanho/quantidade depois de ver gravado? Quer também um quique curto (clipe novo)?

## Próximo passo
A frente acabou nas rotinas da nuvem. Falta só: gravar e revisar no PC (lista acima), responder as 4 perguntas e decidir o
merge do ramo `bichos/leitura-e-luta`. test_creature_balance não foi rodado (lento; as mudanças são só visuais).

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

### Rodada 3 — 15/12/2026 03:58–04:40 UTC (nuvem, última)
Commits 3376b82c (FallDust), uid, 0fa681fa (raiz da árvore sem cena atual), notas. Teste novo test_fall_dust 6/6 (o de
integração falha sem o gancho: "[0] expected to equal [1]: dust when the body lands"). Suíte headless dos bichos e da luta
(28 arquivos: blow_*, creature* menos balance, farm_animal, karma_crystal, player_stagger, target_lock, fight_camera,
hit_sparks, loot_toast, fall_dust): 190/190 testes, 1035 asserts. gdformat limpo; gdlint só os 2 avisos antigos de
creature_body.gd. Nada pela metade.
