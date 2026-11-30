# Tudo épico: fila e diário

Pedido do dono (2026-11-29): o jogo inteiro tem de ser épico e detalhado (músicas, gestos, sons,
ambientes, partículas, efeitos). Referência de qualidade: Small Magic (sem copiar). Tema e luta
em orquestra heroica épica.

## Fila

- [x] Trilha por clima (`features/audio/soundscape.gd`): vila, mundo aberto (tema épico), noite,
  luta épica depois de magia; ambiente vila/campo/grilos; pólen e vaga-lumes (`air_motes.gd`).
- [x] Ramos locais: `feat/gestos-magia` (#109), `feat/trilha-e-ambiente` (#110),
  `feat/mundo-destrutivel-3` (#112), `feat/flores-detalhe` (#113) mesclados.
- [x] Áudio vivo (`feat/som-vivo`): vento, água 3D (`WaterVoices`), coruja e cantos soltos
  (`AmbientCalls`), acorde orquestral na explosão máxima; tudo sintetizado
  (`compose_nature_sounds.py`, os sites CC0 estavam bloqueados na nuvem). Passos por chão já
  existiam (chão do mundo gerado = grama). Trilha também no `--wilds` (`world_audio.tscn`).
  Falta ouvir no Windows e ajustar volumes.
- [x] Magias (`feat/magias-detalhe`): bola de fogo com brasas no rastro, brasas e fumaça depois
  do estouro e mancha de carvão com brasa em parede/calçada (`ScorchMark`); corte treme a câmera
  em cada coisa que cruza; pedras da explosão puxam rastro de fumaça (sub-emissor); cogumelo menos
  lavado (`sky_light_share`, mais denso, gradiente final mais quente). Clarão, faíscas e tremor
  pela carga já existiam (#109).
- [x] Vida no mundo, parte 1 (`features/life/`, `WorldLife`): borboletas de dia, revoadas em V
  cruzando o céu, folhas e pétalas caindo das copas mais perto (vila e mundo gerado).
- [x] Capim que abre em volta do jogador (`feat/capim-abre`, `GrassPusher` + global
  `grass_pusher` no `grass_blades.gdshader`).
- [x] Vida no mundo, parte 2: fumaça de chaminé (`feat/fumaca-chamine`): `draw_chimney` grava o
  marcador `chimney<n>` no sidecar, mais 7 arquétipos ganharam chaminé (18 na vila),
  `build_hub_scene.py` põe um Marker3D no grupo `chimney` e `ChimneySmoke` solta o fio de fumaça
  (escurece à noite).
- [x] Gestos (`feat/gestos-vivos`): NPCs com ociosos variados por semente e conversa ao parar
  perto de alguém, jogador com trejeitos depois de ~4 s parado, joelho no pouso e cabeça na
  frente da curva (`BodyAccents`, `IdleGestures`).
- [ ] Polimento: fps, orçamento de partículas testado, CLAUDE.md.

## Diário

- 2026-11-29 (sessão local): trilha e ambiente, tema principal e luta épica do Flow Music,
  partículas no ar. 4 rotinas na nuvem agendadas (20:30, 23:30, 02:30, 05:30 UTC).
- 2026-11-29 20:30 UTC (rotina na nuvem 1/4): os quatro ramos locais tinham menos de 2 h (não
  mexi; PR #110 aberto). Itens 1 e 2 dependem do `soundscape.gd` (#110) e do
  `mushroom_cloud.gd` (`feat/mundo-destrutivel-3`), então peguei o item 3: `feat/vida-no-mundo`
  (borboletas, revoadas, folhas caindo; 11 testes). Ficou: capim que abre e fumaça de chaminé.
- 2026-11-29 22:00 UTC (rotina na nuvem 2/4): mesclei #110 (trilha) e terminei e mesclei os ramos
  `feat/mundo-destrutivel-3` (#112) e `feat/flores-detalhe` (#113; conflito no shader do capim
  com o corte). Item 1 em `feat/som-vivo`: vento, riacho e lago 3D, 8 cantos de pássaro, 3 de
  coruja, acorde orquestral na explosão máxima (406 testes). Prints no Linux (llvmpipe) levam
  mais de 10 min no mundo gerado: flores sem conferência visual. Próximo: item 2 (magias).
- 2026-11-29 23:30 UTC (rotina na nuvem 3/4): nenhum ramo solto (todos com PR mesclado). Item 2 em
  `feat/magias-detalhe` (ver fila). Prints no Linux com Xvfb + lavapipe funcionam para palcos
  pequenos (`blast_shots` ~1 min): cogumelo conferido antes/depois aos 16 s. Depois, `feat/capim-abre`:
  o capim deita em volta dos pés (conferido no print do rolo `aim`). Próximo: gestos (item 4) e
  fumaça de chaminé (precisa do Blender no Windows).
- 2026-11-29 (sessão local): item Gestos em `feat/gestos-vivos`. Sem clipes de olhar em volta,
  espreguiçar ou trocar o peso nos pacotes CC0: tudo procedural num modificador só
  (`BodyAccents`), com IK de dois ossos para os pés não saírem do lugar; conversa usa o
  `ual1/Idle_Talking`. Conferido em filas de prints do `fight_shots` (cada trejeito, pouso e
  curva).
- 2026-11-30 (sessão local): rodada 4 cancelada (dono em casa). Fumaça de chaminé; tema principal
  trocado por "Sword of the Sky Empire" (#117); gestos com agente local.
