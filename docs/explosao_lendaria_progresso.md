# Explosão lendária: progresso e passagem de bastão

Branch `feat/explosao-lendaria` (base `feat/destruicao-polimento`), PR #89
"Explosao lendaria: flipbooks e cogumelo nuclear". Pedido do dono: a explosão da magia lendária
estava "muito pequena, feia e ruim" para uma explosão nuclear. A pilha de círculos da carga
(`magic_circle_stack.gd`) não é para mexer.

## Feito

Rodada 1 (nuvem):
- `tools_src/bake_explosion_flipbooks.py`: Mantaflow + Cycles, atlas de dados 8x8 em
  `art/vfx/flipbooks/` (R luz de cima, B luz da direita, G calor, A opacidade).
- `art/shaders/flipbook_smoke.gdshader` e um material por camada.
- `MushroomCloud` reescrito em escala real (bola de fogo 60 m, chapéu a ~320 m, poeira a 300 m,
  onda de choque a 450 m, ~27 s), medido pela força da magia. Raio de jogo intacto.
- `ShotCapture --shot-times`, câmeras `BlastFar` e `BlastCaster`.

Rodada 2 (nuvem, polimento contra descrições de testes reais):
- **Chapéu novo** (`features/destruction/cap_puff_layout.gd`): um MultiMesh de 42 novelos, 32
  num anel que rola (para fora por cima, para dentro por baixo, depressa no começo) e 10 numa
  cúpula parada. Posição e rolar são calculados no shader (`rolls_as_cap`); nenhum script por
  quadro. O chapéu é escuro e fica em brasa por mais tempo por baixo, clareia por cima.
- **Miolo antigo removido**: o flipbook `cap` (jato batendo num teto) deixava um risco chato no
  topo e um bojo rosado; saíram o atlas, o material e a receita dele no script de bake.
- **Manchas de leopardo**: vinham de novelos girados até 180° (a luz assada virava de lado).
  Agora giram pouco, metade sai espelhada, e o relevo pesa menos (`relief_depth`).
- **Poeira**: novelos largos e baixos (rolo deitado), nascendo do pé da coluna até a frente, sem
  o buraco no meio e sem a muralha alta e transparente.
- **Coluna** mais grossa (1,5 raio), subindo até dentro do chapéu.
- **Grão do render**: `tools_src/flipbook_denoise.py` (mediana + borrão por quadro, cor pesada
  pela opacidade). Os quatro atlas foram refiltrados; somam 15 MB (eram 30 MB com o `cap`).
  O script de bake já chama o filtro.
- **Riscos horizontais** no quad achatado: o shader limita o mip a 3 e amplia a margem do
  quadro, então um quadro do atlas não vaza mais no vizinho.
- **Brasa**: a casca escura não nasce pronta (o novelo sai aceso e vai fechando) e o resto de
  calor fraco some na fumaça em vez de tingir o novelo de vermelho fosco.
- Cores: fumaça nova castanho-avermelhada, velha cinza-clara.
- Testes novos do layout do chapéu. Suíte: 241/241.

Rodada 3 (rebake: o cogumelo inteiro simulado):
- **Flipbook novo `mushroom`** (`build_mushroom` no script de bake, atlas 4096 px, quadro de
  512): uma bolha muito quente solta rente ao chão sobe, enrola-se num anel de vórtice e puxa
  pelo meio a poeira fria que o chão continua soltando. É a silhueta de verdade do cogumelo
  (chapéu, coluna alargada no pé, saia de poeira), num quad só em pé.
- **`MushroomCloud`**: o corpo (`_body`) fica preso ao chão e toca o flipbook uma vez na nuvem
  inteira, depressa no começo e quase parando no fim (`_growth`); alarga enquanto o chapéu abre
  (`BODY_STRETCH`). Os novelos do chapéu (`CapPuffLayout`) seguem o topo do corpo
  (`BODY_TOP_SHARE`, medido no atlas: 0,19 no primeiro quadro, 0,95 no último) e dão volume.
- **Instante de 4 a 7 s resolvido**: a bola de fogo agora fica no lugar, dura 5,5 s e some por
  opacidade; quem aparece por baixo é o corpo ainda em fogo, não mais o miolo cinza poroso.
- **Coluna antiga removida**: flipbook `stem`, material e receita (`build_stem`) saíram, junto do
  uniform `vertical_fade` do shader, que só ela usava.
- A luz laranja dura 11 s (o chapéu segue em brasa depois que a bola some).
- Teste novo: o corpo fica de pé no chão e chega à altura do chapéu. Suíte: 242/242.

Rodada 4 (local, GPU RTX 3060 Laptop, comparando com o vídeo de referência do dono):
- Conferido no Forward+ com GPU: o chapéu em MultiMesh aparece e rola (COLOR/INSTANCE_CUSTOM em
  ponto flutuante funcionam). `BlastFar` a carga cheia: 240-470 fps no palco de teste.
- **Cel no fogo e na fumaça** (`flipbook_smoke.gdshader`): `light_bands` (3) quebra a luz da
  fumaça em faixas de borda macia, `fire_bands` (4) quebra a cor do fogo; a sombra puxa para
  `shadow_tint` (castanho-roxo), nunca cinza. A referência é fogo estilizado em manchas chapadas,
  não fogo realista; os flipbooks ficam (silhueta e movimento simulados), só o tom mudou.
- **Névoa própria**: a nuvem escreve `FOG` com `haze_density` (0,0003) no lugar da névoa da cena,
  que a 400 m comia metade dela e deixava tudo lavado.
- Rampas: fumaça castanho-avermelhada mais escura (`cloud_ramp`, `dust_ramp`), fogo sem o topo
  branco (`fire_ramp`), menos energia (`fire_energy` 3 / 2 / 1,9) e calor do chapéu: a bola de
  fogo e o chapéu quente ficam amarelo-laranja em vez de branco estourado.
- Visto da câmera do conjurador (`BlastPlayer`, olho a 45 m) a nuvem fica toda acima do quadro:
  em jogo é preciso olhar para cima. Decisão de escala é do dono.

## Como renderizar na nuvem (sem GPU)

- Godot 4.7.2 Linux do GitHub (`godotengine/godot`, release `4.7.2-stable`), fora do repo.
- Vulkan por software: `VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json`, `xvfb-run`,
  `--rendering-driver vulkan --fixed-fps 10 --resolution 1920x1080`.
- **Usar `--fixed-fps 10` ou mais.** Com 1 ou 2 quadros por segundo os tweens e as partículas
  andam mais devagar que os temporizadores do `ShotCapture`, e o print sai de um instante
  errado (o efeito parece atrasado).
- Os tempos de `--shot-times` contam desde o começo da cena e incluem a carga (0,5 s em
  `--spell=0,3000,0.5`).

## Como assar na nuvem (Blender sem download)

`download.blender.org` e os espelhos seguem bloqueados, mas o Blender vem como módulo Python:
`python3.13 -m venv venv && venv/bin/pip install bpy==5.2.5 numpy` (o 5.3.0 também serve).
Rodar o script com `venv/bin/python` no lugar de `blender -b -P`.

**Defeito do módulo `bpy` (5.0, 5.2 e 5.3)**: as classes Python do Mantaflow vêm sem herança
(`LevelsetGrid` não herda de `Grid_Real`: "object has no attribute 'setConst'") e a simulação
aborta. No Blender instalado isso não acontece. Contorno usado nesta rodada, fora do repo: um
lançador que cria um domínio de fluido qualquer (para o módulo `manta` nascer), religa por
`ctypes` o `tp_base`, `tp_bases` e `tp_mro` de cada classe à sua base (grades -> `GridBase` ->
`PbClass`, `LevelsetGrid` -> `Grid_Real`, `MACGrid` -> `Grid_Vec3`, `FlagGrid` -> `Grid_int`,
formas -> `Shape`, partículas -> `ParticleBase`), chama `PyType_Modified` e só então roda o
script com `runpy.run_path`. O `mushroom` em `--quality=final` levou 12 minutos em 4 núcleos.

## Falta / ideias para a próxima rodada

1. **Fim da nuvem (19 s em diante)**: o corpo fica claro e rosado enquanto os novelos do chapéu
   ficam cinza-azulados, com manchas escuras; as duas camadas deveriam ter a mesma cor. O corpo
   quase parado no fim também parece congelado: falta movimento (rebake com mais quadros no fim
   ou um leve arrasto de UV).
2. **Chapéu torto**: a simulação saiu com o chapéu um pouco inclinado para um lado e estreito
   (o quad alarga 1,6x para compensar, o que achata os detalhes). Um rebake com a bolha mais
   larga, ou um teto de inversão suave, daria um chapéu mais aberto.
3. **Poeira no chão**: nos primeiros 6 s ainda são bolinhas separadas; só depois viram um
   tapete. Falta a frente contínua da onda de base.
4. **Sino de condensação** na coluna: não existe.
5. **Ordem de desenho**: o MultiMesh não ordena os novelos por profundidade; conferir em
   movimento.
6. **Palco de teste lavado** (céu e névoa claros): conferir na praça e à noite.
7. **FPS** nunca foi medido (só render por software). O corpo é um quad de ~340 x 550 m com
   atlas de 4096 px (64 MB de VRAM sem compressão); atenção ao overdraw.
8. A 45 m (distância mínima da magia) a bola de fogo de 60 m cobre quem conjura.
9. De muito perto o corpo é um quad só: sem paralaxe. De baixo (`BlastCaster`) passa bem.

## Problemas conhecidos

- `gdlint` acusa `tests/shots/fight_shots.gd:10` (linha longa): já vinha da base, não é deste PR.
- O shader depende de o MultiMesh entregar COLOR e INSTANCE_CUSTOM em ponto flutuante (raio
  negativo marca novelo parado). Funcionou no Vulkan por software; conferir no Forward+ com GPU.
- Os flipbooks `fireball`, `dust` e `smoke` não foram reassados nesta rodada; a receita deles
  não mudou.

## Prints (`docs/shots/explosao_lendaria/`)

- `antes_distante_antigo.png`: como era antes do PR.
- `distante_serie_1s_3s_6s_9s_13s_19s.png`: `BlastFar`, carga cheia.
- `distante_6s_cogumelo_em_fogo.png`, `distante_9s_chapeu_em_brasa.png`,
  `distante_13s_anel_rolando.png`, `distante_19s_nuvem_fria.png`.
- `conjurador_serie_0s_3s_7s_13s.png`, `conjurador_0s_clarao.png`,
  `conjurador_13s_brasa_por_baixo.png`: `BlastCaster`.
- `distante_carga_fraca_7s.png`: carga mínima (`--spell=0,300,0.5`), para comparar o tamanho.

## Referência usada na crítica (só descrição, nada copiado)

Bola de fogo branca que amarela, avermelha e perde o brilho; vira um vórtice em anel que rola e
puxa a coluna de terra pelo meio; chapéu claro em cima (condensação), tons castanho-avermelhados,
coluna marrom de poeira; anel de condensação breve.
- https://en.wikipedia.org/wiki/Mushroom_cloud
- https://www.lanl.gov/media/publications/national-security-science/1219-anatomy-of-a-mushroom-cloud
- https://www.livescience.com/why-nuclear-bomb-mushroom-cloud.html
