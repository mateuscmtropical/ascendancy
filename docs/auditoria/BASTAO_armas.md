# Passagem de bastão: Animação de armas

Ramo: `combate/saque-guarda`. Este arquivo é a memória entre rotinas na nuvem (até 3 rodadas). Cada rodada LÊ este arquivo
primeiro, continua do ponto marcado e, ANTES de terminar, reescreve as seções "Estado" e "Próximo passo" e dá push.

## Itens desta frente
- P11 saque e guarda; P1 escudo como no Elden Ring; P2 espada guardada não atravessa a perna; P5 duas mãos; P7–P10 pulso, braço do escudo, segurar ataque, atacar com guarda; A01, A02 combos; A16 duas mãos correndo; rastro do corte fino
Texto completo de cada item (evidência, alvo, o que falta): `docs/auditoria/2026-12-09_comparacao.md`.

## Estado (15/12/2026 ~02:20 UTC, fim da rodada 2 na nuvem)
Item em andamento: P11 (saque e guarda) — a parte medível acabou; o resto pede vídeo/revisão cega ou decisão do dono.
- FEITO na rodada 2 (medido, sem vídeo): (a) sacar freando da corrida rápida. Causa: o `UpperBodyOverlay` entrava
  subindo o peso (influence) por cima do passo que seguia tocando, então o braço esquerdo continuava o balanço da
  corrida para trás por baixo do clipe e passava pela bainha. Conserto: `UpperBodyOverlay.play(..., from_still_body)`
  (`_take_over_body_pose`: parte da pose do corpo daquele instante, peso inteiro já, e mistura dali para o clipe),
  passado por `CharacterModel.play_upper_body` e usado só em `WeaponHands._start_switch` (saque/guarda). Os outros
  usos do tronco (soco, magia, defesa, susto, consumível) seguem como antes.
  Medido: `measure_scabbard.tscn` fase draw 5,1 → 1,4 cm (igual à folga do saque parado, 1,2 cm). Teste
  `test_scabbard_clearance.gd::test_switching_as_the_gait_stops_keeps_the_forearms_outside_the_scabbard`
  (parametrizado: saque e guarda saindo de andar, trote e corrida rápida, no instante em que a mão esquerda está no
  ponto mais à frente do balanço): sem o conserto 2,0 cm na corrida rápida (falha); com ele 1,0 / 0,0 / 0,1 cm e 0,0
  nas guardas. ATENÇÃO: o teste trava `Engine.max_fps = 60`; a 115 quadros/s o varrido não aparecia (não achei
  por quê; a 60 é o ritmo do jogo).
- Ainda ruim/aberto: (b) P2 andando (Ctrl) desarmado o antebraço esquerdo atravessa a bainha 3,9 cm por passada,
  trotando 1,4 cm (medido de novo hoje, igual) — pergunta ao dono (afastar o balanço do braço ou mudar a bainha), NÃO
  decidir sozinho.
- Achados da revisão cega de 13/12 ainda sem prova: pernas/cabeça (knee_dip), escudo e espada sobrepostos no peito,
  "braço contorcido atrás da cabeça", "mão na cintura", legendas trocadas na gravação. Falta gravar e revisão cega no PC
  (incluir agora: sacar e guardar freando de andar/trote/corrida rápida, para ver se o braço parado no começo não
  parece travado — o braço para o balanço no quadro do botão e vai em 0,18 s ao clipe; número antigo, não mudei).
- Perguntas ao dono (não mexer): duração do saque 1,0 s / guarda 0,93 s contra ~0,4–0,5 s no Elden Ring; P2 acima;
  A01/A02 passo por golpe e início de 350–400 ms (mudam alcance e ritmo).
- P5, P7–P10, A16 e rastro fino: o relatório diz FEITO em parte e o que falta é só vídeo/revisão do dono; nada
  medível sem tela que eu tenha achado.

## Próximo passo
1. Rodada 3: se sobrar tempo, medir com o mesmo método (cápsulas por osso, `Engine.max_fps = 60`) a defesa erguida
   correndo (`WeaponHands._show_guard` → `play_upper_body` sem `from_still_body`): o braço do escudo entra por cima do
   balanço da corrida armada; medir broquel contra o tronco/coxa antes de mexer. Só mexer com teste que falhe.
2. Senão, a frente na nuvem acabou: o resto é gravar no PC (cenas prontas: `tests/shots/measure_scabbard.tscn`,
   `fight_reel.tscn --reel=sword`) e as perguntas ao dono acima.
Ferramentas na nuvem: Godot do GitHub (import ~10 min em segundo plano); gdtoolkit do pip é 4.8 (o projeto usa 4.5:
o gdformat reformata linhas longas antigas de weapon_hands.gd; os avisos antigos de gdlint em character_model.gd e
weapon_hands.gd — max-public-methods, max-file-lines, linhas longas na tabela — já existiam). Blender: `pip install
bpy==5.2.3` num venv.

## Registro das rodadas
(cada rodada acrescenta 1 bloco: data/hora UTC, commits, testes rodados com resultado, o que ficou pela metade)

### Rodada 1 — 15/12/2026, 00:12–00:45 UTC (nuvem)
- Commits: 748a8bf6 (reassar melee.glb + test_weapon_hand_over), 0c09c6de (teste do rastro clica), f9bf83b7 (guarda sem
  antebraço na bainha + test_scabbard_clearance + measure_scabbard), 7ff5a822 (medida com andar e punho/cabo), e o deste
  bastão.
- Testes (headless, GUT): test_weapon_hand_over 2/2, test_scabbard_clearance 1/1, test_weapon_poses 15/15,
  test_sword_and_shield 13/13, test_shield_grips 5/5, test_draw_attack 4/4, test_sword_moves 15/15, test_weapon_swap 2/2,
  test_guard_blow 2/2, test_fighter_moves 10/10. Suíte inteira não rodada.
- Pela metade: nada aberto no código; (a) do Estado é o próximo.


### Rodada 2 — 15/12/2026, 02:02–02:25 UTC (nuvem)
- Commits: 2115f647 (saque/guarda partem dos braços parados; UpperBodyOverlay from_still_body; teste novo),
  da14851d (teste parametrizado andar/trote/corrida × saque/guarda), e o deste bastão.
- Testes (headless, GUT): test_scabbard_clearance 2/2 (8 asserts), test_weapon_hand_over 2/2, test_draw_attack 4/4,
  test_weapon_swap 2/2, test_sword_and_shield 13/13, test_shield_grips 5/5, test_shield_holds 5/5,
  test_weapon_poses 15/15, test_guard_blow 2/2, test_spell_caster 4/4, test_quick_use_wheel 16/16,
  test_two_hand_weapons 8/8, test_starter_weapons 3/3, test_weapon_movesets 9/9. Suíte inteira não rodada.
- Pela metade: nada aberto no código.
