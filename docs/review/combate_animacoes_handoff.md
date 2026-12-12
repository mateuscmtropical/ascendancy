# Animações de combate (espada e broquel) — passagem de bastão

Branch `combate/animacoes` (saiu de `previa/andar1`). Trabalho em andamento: parou no meio da quarta
rodada de comparação com as referências. Escopo: jogador e bandidos. O lobo cinzento saiu deste
trabalho (outra frente cuida dele).

## O que mudou

Todos os clipes de espada reprovados (KayKit, UAL2, captura de vídeo) saíram. O conjunto novo é
escrito por poses-chave em código e resolvido no Blender:

- `tools_src/sword_rig.py` — resolve uma pose (quadril, giros de quadril/peito/cabeça, punho da
  espada e do broquel e mira da lâmina e da face do broquel no espaço do peito, cotovelos, pés com IK
  e calcanhar) e grava um quadro por frame a 30 fps, com interpolação cúbica monótona.
- `tools_src/sword_moves.py` — as poses e os clipes (`CLIPS`, `CARRIED_CLIPS`).
- `tools_src/sword_review.py` — folhas de conferência no Blender (de trás e de lado).
- `tools_src/build_melee_animations.py` — monta `art/animations/melee.glb`.

| Clipe (`melee/…`) | Uso | Estado |
|---|---|---|
| `Sword_Idle` | guarda de combate | feito (rodada 4: menos agachada, pés mais juntos); falta conferir no vídeo |
| `Slash_Diagonal` → `Slash_Horizontal` → `Chop` | combo de 3 cortes; cada um começa na pose em que o anterior parou | feito, comparado 3 vezes; rodada 4 sem conferir |
| `Jump_Chop` | mergulho | escrito na rodada 4 (pose no ar + pouso do corte 3); nunca visto em vídeo |
| `Slash_Windup` | corte do bandido (acerta em 0,45 s, fim do aviso) | feito, visto na luta |
| `Blocking` | escudo erguido (laço) | feito, comparado |
| `Hit`, `Shield_Hit` | susto do golpe levado / aparado no broquel | feitos; sem folha de comparação |
| `Idle_Armed`, `Walk_Armed`, `Run_Armed`, `Sprint_Armed` | pernas e tronco do clipe sem armas, braços por cima | feitos; só a postura foi comparada |
| `Block_Walk`, `Block_Run` | passo agachado da biblioteca (`Crouch_Fwd`) com o escudo erguido, no ritmo do andar e do trote | feitos; `Block_Run` tem só 11 quadros (pode parecer arrastado) |
| `Dodge_*`, `Death` | ainda KayKit | não refeitos |

Código do jogo tocado (só gancho de animação):

- `features/combat/unarmed_fighter.gd` — tempos de acerto/encadeio/duração dos três cortes (ciclo
  do combo mantido em 2,07 s para não mudar o dano por segundo).
- `features/mobs/bandit_model.gd` — `Walk`/`Run` armados, `Attack` → `Slash_Windup`, `Block` →
  `Shield_Hit` (de uma vez só; o laço `Blocking` deixava o `CreatureBody` preso em `_is_busy`).
- `features/player/weapon_hands.gd` — troca os passos pelos armados e, de escudo erguido, pelo passo
  de escudo; `rest_on()`.
- `features/player/player_controller.gd` — uma linha (chama `rest_on`). Está em exatamente 500 linhas.

## Como montar os clipes

```
blender -b --factory-startup -P tools_src/build_melee_animations.py
godot --headless --import
```

Folhas rápidas das poses, sem exportar: `… -P tools_src/build_melee_animations.py -- --review <pasta> [clipe…]`.
Sem o pacote KayKit em `tools/vendor/kaykit`, as esquivas e a morte são reaproveitadas do `melee.glb`
anterior.

## Como gravar o vídeo no mundo

`tests/shots/world_reel.tscn` abre a vila de verdade e roda um roteiro:

```
tools_src/record.sh res://tests/shots/world_reel.tscn <saida.avi> --character=male --reel=moves --view=back
tools_src/record.sh res://tests/shots/world_reel.tscn <saida.avi> --character=male --reel=bandit --view=high --seconds=24
```

- `--reel=moves` (27 s, na praça): 1,5–4 s anda, 4–6,5 s trota, 8–9,7 s combo, 12–14 s escudo
  parado, 14–16,5 s trota de escudo, 16,5–18,5 s anda de escudo, 20–21,7 s combo, 22,6 s pulo e
  22,9 s corte no ar (mergulho), 24,4 s e 25,4 s esquivas. O tempo do vídeo é o do roteiro depois de
  cortar os 2 primeiros segundos.
- `--reel=bandit` leva o jogador a 16 m do primeiro acampamento e luta sozinho; imprime
  `QA windup <s>` a cada golpe armado por um bandido (acha o momento no vídeo).
- `--view=back|side|front|high`: câmera parada em relação ao jogador. `back` (atrás e no alto) é a
  mais parecida com a das referências; `high` é a única que enxerga por cima dos cupinzeiros do
  acampamento.

Folha lado a lado (referência | nosso): tirar um quadro de cada vídeo no instante-chave com
`ffmpeg -ss <t> -i <vídeo> -frames:v 1 -vf crop=…,scale=300:300`, juntar o par com `hstack` e os
pares com `tile`. Recorte usado no nosso vídeo 1080p: `760:760:580:160` (vistas `back`/`front`).

## Referências usadas, por movimento

Só para estudo: nenhum quadro ou arquivo delas entra no repositório.

| Movimento | Referência | Instantes (s) | Nosso (roteiro `moves`, s) |
|---|---|---|---|
| Parado armado | Elden Ring, mostra de golpes de espada reta (espada curta, 1 mão) | 12,6 | 7,2 |
| Guarda | idem 14,75–14,80; pacote "Sword and Shield" (mostra de animações UE, https://www.youtube.com/watch?v=UFFB8xD4j8I) 6–8 | | 11,0–11,6 |
| Corte 1 | Elden Ring, ataque leve 1: guarda 14,80, armar 15,00, alto 15,10, acerto 15,20, continuação 15,25, segurada até 15,60 | | 7,90 / 8,14 / 8,22 / 8,30 / 8,36 / 8,50–8,62 |
| Corte 2 | ataque leve 2: 15,65 / 15,80 / 15,90 / 16,00 / 16,05 / 16,25–16,40 | | 8,66 / 8,74 / 8,80 / 8,88 / 8,94 / 9,06–9,18 |
| Corte 3 | ataque leve 3: 16,50 / 16,65 / 16,85 / 16,95 / 17,05 / 17,25–17,50 | | 9,24 / 9,36 / 9,48 / 9,56 / 9,66 / 9,90–10,20 |
| Defesa | Monster Hunter, espada e escudo (https://www.youtube.com/watch?v=Py_Fi6xQoC8) 23,5 (em pé) e 26–27,5 (ajoelhado) | | 12,4–13,6 |
| Andar de escudo | pacote UE acima, 46–47,5 (de frente) | | 16,8–17,7 (vista `back`) |
| Cortes leves (conferência) | Dark Souls 3, espada longa (https://www.youtube.com/watch?v=EPZ1O4erecU) 4,4–6,5 | | — |
| Regra das 4 fases | Masahiro Sakurai, animações de ataque (https://www.youtube.com/watch?v=LewXWM7HDd8) | | — |
| Postura de broquel (real) | esgrima histórica, CC BY: https://www.youtube.com/watch?v=0CH2ljviq38 , https://www.youtube.com/watch?v=2d73PlEwbyA , https://www.youtube.com/watch?v=qHQCWcjeo54 , https://www.youtube.com/watch?v=07XqmnM9i3o , https://www.youtube.com/watch?v=ZPlvzEsHys8 | | pouco úteis para o estilo do jogo |

O vídeo do Elden Ring é a mostra "Full Straight Sword Moveset Showcase" (trecho "1H Light Attack"
da espada curta); o endereço não ficou anotado.

## O que cada comparação mudou

1. **Rodada 1** (cortes × Elden Ring): o nosso ficava em pé e duro, pés juntos, só o braço cortava; a
   referência afunda o corpo quase à metade da altura na continuação. Também: a praça tinha poste e
   banco na frente da câmera.
2. **Rodada 2**: base mais larga, quadril desce 0,37–0,45 m na continuação, tronco dobra 50–58°,
   passo do pé da frente de 0,28 para 0,66–0,70 m, corte 3 ganhou agachada de armar antes de subir;
   lâmina aponta para o alvo no acerto do corte 1; câmera `back` mais alta.
3. **Rodada 3**: os joelhos abriam para os lados (cara de agachamento de sumô): pés menos virados
   para fora e mais juntos de lado, pé de trás quase reto nas estocadas.
4. **Rodada 4** (não conferida em vídeo): guarda e defesa menos agachadas (a guarda parada parecia
   sentada); fim do corte 3 virou estocada (quadril mais à frente, tronco 64–66°) e a lâmina não entra
   mais no chão; mergulho escrito; roteiro ganhou mergulho e esquivas.

## Rodada 5 (2026-12-07, nuvem, SEM referência)

A rede deste ambiente bloqueia YouTube, Wikimedia e `download.blender.org`: nenhum quadro de referência
pôde ser tirado, então **nenhuma folha referência | nosso foi feita nesta rodada e nenhum golpe está dado
como pronto**. O que foi feito, só olhando as nossas folhas (`--review`, de lado e de trás):

- Merge de `origin/previa/andar1` (trava de alvo, HUD); `player_controller.gd` segue em 500 linhas;
  `test_sword_moves.gd` passou a ler `CreatureStats.WINDUP_BY_SPECIES`.
- Os três cortes estavam dobrados demais na continuação (tronco a 54–66°, quadril 0,40 m abaixo, espada
  escondida atrás do corpo: lia como largada de corrida, não como corte). Agora: tronco 32–45°, quadril
  0,25–0,31 m abaixo, passo de 0,52/0,66 m, braço estendido no acerto e a espada termina à vista (baixa e
  aberta à esquerda no corte 1, aberta à direita no corte 2, à frente sem tocar o chão no corte 3).
- O quadril gira um quadro antes do peito e do braço (`CUT1_LEAD`, `CUT2_LEAD`): o corte nasce do chão.
- Corte 2: o pé da frente pousa antes de o de trás sair (havia um quadro com os dois no ar).
- `build_melee_animations.py`: sem o pacote KayKit o reaproveitamento apagava os clipes das bibliotecas e a
  montagem quebrava no `Idle_Loop`; agora só mexe nos clipes que vieram do `melee.glb`.
- Blender neste ambiente: pacote `bpy==5.2.3` do PyPI (o tar oficial está bloqueado) + `libegl1` para o
  Workbench; um script `blender` de fachada repassa `-P script -- args`.

As nossas folhas desta rodada (de lado em cima, de trás embaixo; só quadros nossos) estão em
`docs/review/combate_animacoes/rodada5_<clipe>.jpg`: três cortes, mergulho, corte do bandido, susto, golpe no
broquel, defesa e corrida armada. Olhando só elas: o susto (`Hit`) mexe pouco o corpo (a espada sobe atravessada
no peito e o tronco quase não vai para trás) e a defesa parada quase não respira; esquivas e morte seguem KayKit.
**Próxima rodada, com rede liberada**: refazer cada folha lado a lado com a referência (tabela acima) antes de
mexer de novo; o vídeo no mundo (`world_reel`) também não foi gravado aqui.

Testes desta rodada: `test_sword_moves` 14/14, `test_sword_and_shield` 12/12, `test_melee_clips` 1/1,
`test_bandit` 5/5, `test_target_lock` 3/3; `test_creature_balance` 16/17 (falha `wolf guard`, já falhava
antes dos clipes novos).

## Rodadas 6–9 (2026-12-07, local, COM referência)

Gravado no mundo (`--reel=moves --view=back`) e posto lado a lado com os quadros do Elden Ring das folhas antigas
(`v2_corte*.jpg`, pasta de entrega): **a rodada 5 da nuvem se afastou da referência** (tronco reto, quadril alto
na continuação: o ER afunda quase à metade da altura). A rodada 4 estava mais perto. O que ficou:

- Poses dos cortes de volta às da rodada 4; da rodada 5 ficaram só a estrutura (quadril puxa um quadro antes —
  `CUT1_LEAD`/`CUT2_LEAD`; no corte 2 o pé da frente pousa antes de o de trás sair — `FRONT_FOOT_HOME`), o merge,
  o conserto do `build_melee_animations.py` e o teste lendo `CreatureStats`.
- **Continuação como estocada do ER**: passo da frente mais longo (0,72–0,86 m), quadril mais baixo (0,43–0,46 m)
  e dobrado à frente (26–32°), tronco 60–72°, cabeça acompanhando; perna de trás quase reta com o pé plantado.
- **Corte 3**: a lâmina terminava escondida à frente do corpo; agora termina baixa ao lado da perna direita,
  apontando para trás (ER 17,05–17,50).
- **Corte 1**: a lâmina abre para a esquerda e para trás em vez de passar entre as pernas.
- **Susto (`Hit`)**: tronco jogado 23° para trás da guarda (o antigo ia 15,6°) e girado, cabeça vai junto, braços abrem, pé de trás segura o
  peso, broquel ainda junto do peito; teste novo `test_a_blow_taken_throws_the_trunk_back` (limite 20°: falha no clipe antigo). **Sem referência**: feito por
  princípio de animação, falta comparar.
- `tests/shots/world_reel.gd` lia `Creature.REACH_BY_SPECIES` (foi para `CreatureStats` no merge): o roteiro nem
  abria.
- Tempo do vídeo: o combo agora começa em 10,0 s (antes 7,9 s; somar 2,1 s à tabela de instantes acima).

Referência nova para movimento (não só quadros): "Elden Ring Attack Animations [Straight Sword Attacks]"
(https://www.youtube.com/watch?v=1WO0ynl4EpI), fundo limpo; 24–58 s de lado, 63–99 s de trás. Mostra o que nenhum
quadro parado mostrava: **cada golpe do ER anda ~1 m para a frente** (movimento de raiz). O nosso golpe é parado
(`UnarmedFighter.holds_feet()` zera o passo); a estocada no lugar e a volta para a guarda leem como "puxar de
volta". Dar um passo no golpe muda alcance e balanço e mexe no `player_controller.gd` (500 linhas): **decisão do
dono**, não feita.

Testes da rodada 9: `test_sword_moves` 15/15, `test_sword_and_shield` 12/12, `test_melee_clips` 1/1,
`test_bandit` 5/5, `test_creature` 17/17, `test_target_lock` 3/3, `test_player_controller` 16/16.
`test_creature_balance` 16/17 (`wolf guard`); no `previa/andar1` puro ele falha 3 (dois `wolf guard` e
`slime guard`): não é destes clipes. Vídeos no mundo de trás, de lado, de frente e do bando (alto) entregues no
Drive do dono; no do bando, depois de o jogador cair a câmera alta renasce dentro do telhado do coreto (do
`world_reel`, não do jogo).

## Pedidos do dono jogando (2026-12-07, tarde)

- **Espada guardada sumia** ("Equipado: Herói" e nada no corpo): agora fica na cintura (esquerda) e o broquel nas
  costas; tecla 1 saca e guarda (`WeaponHands._place_weapons`).
- **Braço da espada caído** no descanso e no andar armados ("parece que não consegue mexer o braço"): mão na
  barriga, cotovelo dobrado, lâmina para cima e para a frente (`CARRY`, `REST`).
- **Escudo erguido andando agachado** ("por que não ficar normal?"): pernas do andar e da corrida de sempre.
- **Bater andando**: o corte começado andando vai no tronco por cima das pernas do passo e o corpo segue a 55% da
  velocidade; começado parado continua tomando o corpo todo e prendendo os pés (`UnarmedFighter._is_whole_body`).
- **Alcance**: a esfera do corte fica mais baixa e maior (centro a 1,0 m à frente na altura de 1,0 m, raio 0,85):
  pega javali no chão; a borda de trás fica 15 cm à frente do corpo (nada atrás é atingido). Com a mira travada
  o golpe vai na direção do alvo, para baixo ou para cima, e avança até 0,5 m a mais (`aim_point`, da trava).
- **Cristal do carma** em cima de todo mundo (verde → vermelho com 5 mortes de jogador/morador → preto com 20;
  bandidos nascem com 6); o alvo travado tem o cristal maior e girando rápido (substitui o triângulo da barra).
- **Javalis**: 20 lugares de 2–3 em volta da vila (eram 8 de 1–2: só 2 vivos ao chegar).
- Inventário com equipar/desequipar: branch `combate/inventario-equipar` (ajudante), a juntar aqui.

## Falta fazer

- Gravar a rodada 4 (`moves` nas vistas `back`, `side`, `front`; `bandit` em `high`) e refazer as
  folhas dos três cortes, guarda, defesa e andar de escudo.
- Folhas que ainda não existem: susto (`Hit`/`Shield_Hit`), corte do bandido, andar/correr armado,
  mergulho, esquiva.
- Olhar no vídeo: mergulho (o pouso tem de casar com o acerto em 0,73 s), `Block_Run`, fim do corte 3
  de trás (ainda pode parecer agachamento de joelhos abertos).
- Esquivas (KayKit) e morte não foram refeitas.
- Rodar `test_creature*` e `test_creature_balance.gd` com os tempos novos. No branch intacto o
  balanço já dava 15/17 (falhavam os dois testes de escudo e esquiva contra lobos).
- `tests/unit/test_sword_and_shield.gd` e `test_melee_clips.gd` passam, mas vale reler os casos
  antigos de guarda à luz dos clipes novos.
- Vídeos finais (mp4 h264, menos de 10 MB cada), push e PR rascunho para `previa/andar1`.

## Testes

`tests/unit/test_sword_moves.gd` (14 casos, falham com os clipes antigos): tempos do lutador iguais
aos clipes; broquel a menos de 0,45 m do peito em todo clipe; guarda de joelhos dobrados; quadril
desce e ombros giram mais de 70° em cada corte; lâmina à frente no acerto e nunca abaixo do chão;
continuação segurada longe da guarda; cada corte começa onde o anterior parou e termina na guarda;
corte 1 dá o passo com o pé de trás plantado; corte do bandido acerta no fim do aviso; clipes de uma
vez do bandido não ficam em laço; pernas da corrida armada iguais às da sem armas; passo de escudo
na velocidade em que o jogo o toca.

Última rodada (poses da rodada 4): `test_sword_moves.gd` 14/14, `test_sword_and_shield.gd` 12/12,
`test_melee_clips.gd` 1/1, `test_bandit.gd` 5/5.

## Problemas conhecidos

- O `--import` às vezes toca arquivos de `art/audio/music`: desfazer com `git checkout -- art/audio/music`.
- No acampamento dos bandidos os cupinzeiros tampam qualquer câmera baixa; o mato alto esconde os pés.
- O piloto da luta morre perto dos 25 s contra três bandidos (por isso `--seconds=24`).
- `Block_Run` é o passo agachado comprimido 4×: no jogo roda a 0,5× e vira um passo curto e rápido.
- Com o jogador fora de combate o corte sai do `Idle_Armed` (em pé) por mistura, não da guarda.
