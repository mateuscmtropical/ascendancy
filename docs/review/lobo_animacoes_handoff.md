# Lobo cinza: passagem de bastão (animações e traseira)

Branch `bichos/lobo-anim` (sai de `bichos/lobo`, proposta do lobo cinza em `e35c2f9`). Estado: **WIP, nada aprovado**.
Pedido do dono: "O lobo cinza as animações dele não ficaram muito legais, apesar do design ser legal, e não parece
que ele tenha a parte traseira boa". Manter o desenho (cabeça, pelagem, cor); refazer animações e traseira.

## Feito

- **Diagnóstico da traseira**: a malha bruta do Tripo é um bicho curvado no meio do passo, com patas traseiras
  plantígradas e curtas, garupa em bolha, rabo de pá, sobras embaixo da barriga e patas encostadas; no rig antigo a
  pata traseira esquerda era contada como dianteira (pernas esquerdas embaralhadas).
- **Malha nova** (`tools_src/build_wolf_grey.py`): as quatro patas brutas são dobradas para dentro do tronco
  (`reshape` novo `tuck`), um tronco por baixo da pelagem fecha a barriga (peito fundo e estreito, lombo recolhido)
  e as patas novas saem por `lathe`, paradas em quadrado: traseira digitígrada (coxa cheia, joelho à frente,
  jarrete alto e para trás, apoio nos dedos), dianteira reta, rabo de escova caído. 7800 triângulos.
- **Rig**: pernas de 4 ossos (`shoulder/forearm/pastern/forefoot`, `thigh/shin/hock/hindfoot`) com os ossos de
  controle `ik.<perna>`, `ik.flex.<perna>` (dobra do metacarpo/jarrete em volta do apoio) e `ik.heel.<perna>`.
- **Clipes novos, todos no arquivo do lobo cinza** (nomes que o jogo espera): `Idle` 3 s, `Walk` 20 quadros
  (sequência lateral TE→DE→TD→DD, apoio 0,62, 1,4 m/s), `Run` 11 quadros (galope rotatório, apoio 0,25, 7,5 m/s,
  coluna abre e fecha), `Attack` 1,1 s (agacha 0–0,3 s, salta, mordida fecha em 0,40 s = `WINDUP`, sacode, recua),
  `Hit` 0,45 s, `Death` 1,5 s. Sem `Howl`: o jogo não toca.
- Última build: `CLIP` ok nos seis, `GAIT` Walk 1,40 m/s nas quatro patas, Run 6,89–7,5 m/s, `MESHQA`/`RIG` passam.
- `tools_src/reference_sheet.py`: monta a folha referência | nosso (ffmpeg corta e junta, PIL põe os rótulos).

## Arquivo compartilhado entre os quatro branches de bicho (tudo opcional por chave)

`tools_src/creature_pipeline.py`: `reshape` `tuck`; `lathe` com `segments`; perna com `joints` (5 pontos: topo,
cotovelo/joelho, punho/jarrete, dobra da pata, ponta) e cadeia de 4 ossos; `limbs_touch: False` pula
`part_legs`/`absorb_scraps`/`cut_bridges`; `check_gaits` mede o último osso da perna. `build_wolf.py` (lobo de
juba) não foi tocado.

## Rodada de 2026-12-07 (nuvem): bloqueada para malha, clipes e comparação

- **Bloqueios**: neste ambiente não há `tools/vendor/creatures_tripo/` (nem o GLB bruto nem o cache da malha, os
  dois fora do git), então `build_wolf_grey.py` não roda: nem malha nem clipes puderam ser refeitos. A rede também
  bloqueia Wikimedia (as referências acima) e YouTube: **nenhuma folha referência | nosso foi feita**. Para a
  próxima rodada na nuvem: liberar `upload.wikimedia.org`/`commons.wikimedia.org` e pôr o GLB bruto (ou o cache)
  num lugar que a sessão alcance.
- **Feito**: os testes do item 2, rodados contra o `wolf_grey.glb` deste branch (Godot 4.7.2 Linux, headless).
  `tests/unit/test_wolf_grey.gd` (novo, 4 casos): ordem lateral das pisadas no `Walk` **passa**; mordida aberta no
  aviso e fechada em 0,40 s **passa**; jarrete atrás da linha joelho–pata **falha**: no pior quadro ele passa
  1,7 mm para a frente no `Walk` e **35 mm no `Run`** (a perna traseira dobra ao contrário no galope: é a
  "traseira ruim" medida). `test_creature_models.gd` ganhou `hock`/`pastern` na tabela das pernas: 10/11, falha
  `wolf_grey vertices held by two legs` com **554 vértices** presos a duas pernas (já falhava sem a mudança da
  tabela: é da malha nova, pele entre as pernas).
- **Próximo passo concreto**: no `Run`, limitar a dobra do jarrete (o alvo de `ik.flex`/`ik.heel` na fase
  recolhida) até `_least_hock_setback` passar de 1 cm; repartir os pesos da virilha e do peito para zerar os
  vértices de duas pernas; depois as folhas de comparação.

## Rodada de 2026-12-07 (local, com o GLB bruto e as referências)

- **Jarrete**: medido quadro a quadro, ele não invertia no apoio e sim no **balanço** (pata no ar): os dedos
  pendurados (`hang`) giram `ik.<perna>`, pai do `ik.flex`, e o jarrete girava junto, passando à frente da linha
  joelho–pata. Agora o jarrete traseiro guarda a atitude e só os dedos pendem (`HANG_TAKEN`); no pouso com a pata à
  frente o jarrete alinha um pouco mais (`LEAN` traseiro 0,5 à frente). Pior quadro: Walk 29 mm e Run 29 mm atrás
  da linha (antes −2 e −35 mm).
- **Pele de duas pernas**: pernas paradas em quadrado só dividem a barriga; a parte da perna mais fraca vai para o
  osso de onde ela pende (`part_legs(..., to_body=True)` em `creature_pipeline.py`, só quando `limbs_touch` é
  falso). 554 → 0 vértices. Cuidado no código: somar um grupo ao vértice enquanto se percorre os grupos dele quebra
  o laço (sobravam 42); os acréscimos ficam para depois do laço.
- Testes: `test_wolf_grey` 3/3, `test_creature_models` 11/11.

## Rodada de 2026-12-07 (local, 2ª parte: comparação com a referência)

Folhas referência | nosso feitas (`tools_src/reference_sheet.py`, ficam fora do repo, na pasta de entrega do dono):
andar contra `2018-06-05-loup.webm` 3,3–4,2 s, galope contra o Muybridge (`Dog_Dread_galloping`).

- **Pernas grossas como clavas**: canela até 8 cm de raio e pata de 12 cm de largura (com `SIZE` 1,2), o lobo
  real tem canela fina. Raios das partes de baixo das pernas ~30% menores, pata ~25% menor.
- **Andar**: ciclo de 20 para 16 quadros (passo mais curto e mais rápido na mesma velocidade de 1,4 m/s: o de 20
  abria as pernas longe do corpo), pata da frente pousa sob o ombro (antes 4 cm à frente), cabeça 6° mais baixa
  (o lobo real anda com a cabeça abaixo da linha das costas).
- **Galope**: no voo estendido o Muybridge tem as patas da frente já esticadas à frente; as nossas iam dobradas
  sob o peito até quase pousar. `stride(..., reach)`: a pata da frente avança cedo e fica esticada; dobra menos
  (60° em vez de 75°) e sobe menos.
- Com `reach` as patas da frente andam a 6,8 m/s no chão contra 7,5 pedidos (passa na tolerância do `GAIT`,
  mas patinam um pouco). No galope com fases alinhadas ao Muybridge, voo estendido e voo recolhido batem; quando
  as dianteiras pousam, as traseiras já vêm para baixo do corpo cedo demais.
- O vídeo no mundo é de câmera alta no capim alto: pernas e traseira não aparecem; para julgá-las, o rolo de
  clipes (`creature_reel`).
- Ainda longe da referência: o corpo é comprido e as pernas curtas perto do lobo real (o desenho do modelo, que
  o dono aprovou: não mexido).

## Falta

1. **Comparar cada clipe com a referência e iterar** (nenhuma folha foi feita ainda; o pedido proíbe entregar clipe
   sem comparar). Folhas em `bichos/lobo/comparacao/` da pasta de entrega; só as nossas folhas e texto vão para o
   repo, nunca o vídeo ou quadros da referência.
2. `tests/unit/test_creature_models.gd`: pôr `"hock": "hind"` e `"pastern": "front"` em `LEG_BY_BONE_STEM` e
   criar os testes de regressão que falham em `e35c2f9` (ordem lateral das pisadas no `Walk`; jarrete atrás da
   linha joelho–pata no `Walk`/`Run`; mordida fechada no instante 0,40 s). **Os testes ainda não rodaram** com a
   malha nova (`test_creature_models.gd` aqui; `test_creature.gd`, `test_creature_pack.gd` e
   `test_creature_balance.gd` só existem em `combate/hud-trava`).
3. Vídeo de conferência no mundo do jogo (abaixo), mp4 + prints + folhas na pasta de entrega.
4. Atualizar `docs/review/creatures/wolf_grey/REFERENCE.md` e a nota em `tools_src/creature_sources/README.md`.
5. `gdformat`/`gdlint` no que mudar em GDScript.

## Referências escolhidas (Wikimedia Commons)

- **Idle e andar** — https://commons.wikimedia.org/wiki/File:2018-06-05-loup.webm (FAL 1.3, Peupleloup; 25 fps).
  0–2,6 s parado olhando em volta (cabeça gira e segura, orelhas, peso); 3,3–4,9 s andar de perfil para a esquerda.
  Medido: ciclo ≈ 30 quadros (1,2 s, passeio lento), cada pata no ar ≈ 6–7 quadros (apoio ≈ 0,75–0,78), dianteira
  no ar com o punho bem dobrado, traseira raspando baixo, cabeça na linha do dorso ou abaixo, dorso reto, rabo
  caído seguindo os jarretes. O nosso anda mais rápido (1,4 m/s, Froude 0,36): por semelhança dinâmica o ciclo cai
  para ≈ 0,67 s e o apoio para ≈ 0,62; a ordem das pisadas e as poses é que têm de bater.
- **Andar visto de trás e de frente** — https://commons.wikimedia.org/wiki/File:Animal_locomotion._Plate_704_(Boston_Public_Library).jpg
  (Muybridge, domínio público): filas 2 e 4, jarretes e balanço do quadril.
- **Galope** — https://commons.wikimedia.org/wiki/File:Dog_Dread_galloping_(rbm-QP301M8-1887-707a~animation_2to8).gif
  (Muybridge, domínio público; 7 quadros, cão para a direita). Pelo ciclo contado do pouso das traseiras:
  q3 ≈ 0,0 traseiras pousam à frente sob a barriga, dianteiras recolhidas; q4 ≈ 0,18 traseiras empurram; q5 ≈ 0,33
  voo estendido; q6 ≈ 0,5 dianteiras pousam; q7 ≈ 0,65 dianteiras na vertical, traseiras vindo; q8 ≈ 0,85 voo
  recolhido, as quatro cruzadas, dorso arqueado; q2 ≈ 0,95. Cabeça firme e nivelada, rabo solto atrás.
- **Galope de perfil e bote com mordida** — https://commons.wikimedia.org/wiki/File:Military_Working_Dog_Training_(1018153).webm
  (domínio público, U.S. Army; 30 fps). 48,6–49,8 s galope de perfil para a direita (ciclo ≈ 8–9 quadros ≈ 0,28 s;
  na fase recolhida as traseiras passam das dianteiras); 49,8–50,0 s recolhe, sobe com as traseiras estendidas,
  dianteiras encolhidas, boca aberta e pega; 50,0–51,4 s segura, sacode a cabeça e puxa para trás com as traseiras
  travadas e o dorso curvado.
- Baixadas e fracas (lobo deitado, longe ou escondido): `16-05-2018-loup.webm`, `Loup à Juraparc 720p.ogv`,
  `Wolf on Trail Camera.webm`, `Italian wolves (Canis lupus italicus).webm`,
  `Dog takes the high ground and fends off 6 wolves attacking it..webm`, `Elk faces off against a wolf.webm`.
  A API do Commons devolve 429 fácil: uma consulta por vez, com pausa e User-Agent genérico.

## Comandos

- Build (Blender 5.2, ~45 s com bake novo, ~10 s só clipes):
  `blender -b --factory-startup --python-exit-code 1 -P tools_src/build_wolf_grey.py`
  (ler as linhas `CLIP`, `GAIT`, `MESHQA`, `RIG`, `GLB`; folhas em `docs/review/creatures/wolf_grey/` e
  `tools_src/_out/`). A malha assada fica em cache em `tools/vendor/creatures_tripo/cache/` (fora do git); o GLB
  bruto do Tripo também fica fora do git, em `tools/vendor/creatures_tripo/`: sem ele só dá para mexer nos clipes
  se o cache existir.
- Print no motor: `bash tools_src/shot.sh res://tests/shots/creature_reel.tscn <saida.png> "" --species=wolf_grey --view=Side|Back|Quarter --distance=2.4 [--clip=Walk --seconds=0.2]`
- Rolo de todos os clipes (lado e três quartos, nome e tempo na tela):
  `RECORD_FPS=60 bash tools_src/record.sh res://tests/shots/creature_reel.tscn <saida.avi> --species=wolf_grey --record --distance=2.6`
  Ordem e duração das tomadas (cada uma duas vezes, lado e depois três quartos): Idle 3,0 s; Walk 2,667; Run 2,567;
  Attack 1,8; Hit 1,167; Death 2,2. A vista de lado olha o lado esquerdo, bicho para a esquerda (espelhar a
  referência que vai para a direita).
- Folha de comparação:
  `python tools_src/reference_sheet.py <saida.jpg> "Walk" <referência> <espelhar 0|1> <rolo.avi> <recorte l:a:x:y> "rótulo;segundo da ref;recorte da ref;segundo do nosso" ...`
- Testes: `tools/Godot_v4.7.2-stable_win64_console.exe --headless --audio-driver Dummy --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gselect=test_creature_models.gd -gexit`

## Vídeo no mundo do jogo

Gravado em 2026-12-07: worktree solto em `combate/animacoes` (que já tem o código dos bichos e o `world_reel.gd`),
com `art/creatures/wolf_grey/` copiado e `NAME_BY_SPECIES[WOLF]` trocado sem commitar;
`tools_src/record.sh res://tests/shots/world_reel.tscn <saída> --character=male --reel=wolf --view=high`. Os lobos
cinzas rodeiam, mordem e derrubam o jogador em ~28 s; depois do renascimento a câmera alta fica dentro de um
telhado (corte o vídeo antes). Entregue no Drive do dono. O worktree solto precisa de `tools/` com os dois
executáveis do Godot (o `_console` chama o outro).

Plano antigo, para referência:

O código dos bichos (`features/mobs/creature.gd`, `creature_body.gd`, `creature_rings.gd`, `creature_stats.gd`) e
`tests/shots/play_bench.gd` só existem em `combate/hud-trava`. Plano: worktree solto nesse branch, copiar
`art/creatures/wolf_grey/` para lá e trocar sem commitar `CreatureBody.NAME_BY_SPECIES[WOLF]` para `"wolf_grey"`;
uma cena de roteiro nos moldes do `play_bench.gd` (cena do hub, `start_playing`, assentar, pôr no chão por raio) que
cria lobos com `Creature.new()` como `CreatureRings._spawn_one` (espécie WOLF, chão do `_creatures` do hub, presa =
jogador) e mostra andar, galope, ataque e a traseira de perto, de lado; gravar com `tools_src/record.sh`
(`--write-movie`, `--fixed-fps 30`, janela fora da tela pelo `override.cfg` temporário, checagem headless antes) e
converter para mp4 com ffmpeg. Conferir num print que é o lobo cinza que aparece.

Avisar no relatório: os tempos `WINDUP` 0,4 / `RECOVER` 0,8 não mudaram; adotar o lobo cinza no jogo é uma linha em
`NAME_BY_SPECIES`; `CreatureBody._pace` toca os clipes em velocidade 1, então as patas patinam nas velocidades do
meio (os lobos rodeiam a presa a 4,1 m/s com o `Run`): é do lado do jogo.

## Problemas conhecidos

- **Traseira**: a coxa sai facetada vista de trás e a emenda com a garupa ainda marca; o jarrete fica grosso e em
  zigue-zague de lado; falta conferir a deformação do jarrete e da virilha no galope recolhido e no bote (nenhum
  quadro foi olhado depois do último ajuste de malha).
- **Pernas e rabo novos são de cor chapada** (uma amostra da pelagem por peça, `colour_at`): leem como massinha
  ao lado do dorso texturizado. Patas dianteiras ainda grossas, patas em forma de clava; o tronco novo deixa o
  peito liso. O dono gostou do desenho: não descaracterizar mais do que isso.
- **Run**: as patas direitas medem 6,89 e 7,12 m/s contra 7,5 (dentro dos 15% do teste, mas patinam um pouco).
- **Attack** termina 18 mm fora da pose inicial e `Hit` 2,5 mm (o jogo mistura em 0,15 s).
- `Death`: os ossos de dobra das pernas ainda não foram conferidos com os nomes novos.
- Trailer de commit: a tarefa pedia "Claude Opus 5.5"; a sessão manda "Claude Fable 5.2" (igual ao histórico do
  branch). Foi usado o da sessão.
