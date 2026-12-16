---
name: performance
description: Técnicas para deixar o jogo mais rápido sem tirar conteúdo (thread, adiantar cálculo, espalhar por quadros, GPU, lote, sombra, overdraw, compilação de shader), o que já foi tentado e piorou, e o perfilador por função. Use ao caçar travada ou fps baixo e ao escrever qualquer coisa pesada (muitas peças, plantas, partículas, magia grande). Para só medir, `fps-bench`.
---

# Otimizar sem perder qualidade

**Regra do usuário:** nunca com menos peças, menos destroços ou efeito mais pobre. Muda-se *como* o trabalho é feito, não quanto se vê. Ganho visual perdido = não é ganho.

## Ordem de trabalho
1. **Medir primeiro** (`fps-bench`), nunca otimizar por palpite: `timeline` diz em que segundo cai, `gpu_med_ms` contra `cpu_med_ms` diz de que lado está o peso, `worst_ms` e `low1` são a travada que o jogador sente (a média esconde).
2. **Achar a função** com o perfilador (abaixo). Se a soma das nossas funções é pequena e o quadro é longo, o custo está no motor: física, envio de malha, compilação de shader.
3. Escolher a técnica, mudar **uma coisa por vez**, medir de novo na mesma pasta, alternando commits.
4. Teste que falha sem a melhoria (contar chamadas, quadros ou fatias, não milissegundos) e print antes/depois.

## Técnicas para a CPU
| Sintoma | O que fazer | Exemplo |
|---|---|---|
| Conta pesada no instante do golpe | **Adiantar** enquanto a magia carrega: numa thread, sobre uma cópia dos dados, sem tocar em nó. O golpe só aplica o resultado | `features/wilds/wilds_flora_sweep.gd`, `foresee_world_impact` em `features/wilds/wilds_breakables.gd` |
| Nó pesado que nasce no golpe (chão de cratera) | **Rascunho fora da cena**: montar o nó e fazer a conta final dele numa thread, guardar o resultado, pôr liso na cena e só trocar os vetores no estouro. Cancelar é jogar fora; nada no mundo muda antes | `features/wilds/wilds_scar_draft.gd`, `WildsScarGround.foresee_blast` / `show_blast` |
| A previsão é refeita o tempo todo porque quem joga ainda decide | **Fixar a decisão no desenho do jogo**: a mira trava no meio da carga; o alvo anda em passos; a folga perdoa o tremido do mouse. Prever o degrau de agora **e o próximo** (quem joga solta no sino) | `features/combat/blast_forecast.gd`, `ChargeCircles.AIM_CIRCLES` |
| Muitas tarefas curtas num quadro só | **Fila com orçamento** por quadro (cerca de 2 ms), de perto para longe, para o jogador ver acontecer na ordem certa | `features/wilds/frame_jobs.gd` |
| Grade, relevo ou imagem varrida ponto a ponto em GDScript | Deixar o **motor** fazer em bloco: copiar fileira inteira (`slice` + `append_array`), escalar a imagem toda. Relevo da cratera: 43 → 3 ms | `features/wilds/wilds_scar.gd` |
| Procurar vizinho percorrendo tudo | **Índice por célula** | `features/wilds/wilds_flora_index.gd` |
| `MultiMesh` mudado instância por instância | Montar o **buffer do grupo** inteiro (na thread) e trocar uma vez | `features/wilds/wilds_swept_group.gd` |
| Ligar/desligar colisão criando e soltando centenas de nós | Várias formas num corpo só (**shape owners**) | `features/wilds/wilds_obstacles.gd` |
| Ler malha de volta da GPU | Guardar uma **cópia na CPU**. Corte e cratera nas ruínas, com a cratera espalhada em quadros: 277 → 122 ms | `features/destruction/mesh_surfaces.gd` |
| Corpo (`RigidBody3D`) que nasce às centenas no golpe | **Peças em branco** postas na cena durante a carga (sem malha nem forma: nada as vê nem acerta), 16 por quadro; o golpe só as **veste**. Estoque do tamanho do que o golpe solta (~900), não do teto do chão (260 não mudou nada). `_hit_standing` −16% no estouro, sem tela | `features/wilds/wilds_flora_debris.gd` |
| Tarefa que monta objeto mesmo sem nada para fazer | Olhar o índice **antes** de montar: 3 de 4 células de fogo do estouro já não têm planta. Queima −12% | `features/wilds/wilds_flora_fire.gd` |
| Conferir se um grupo inteiro mudou | Comparar o vetor inteiro (`==` de `PackedFloat32Array` é uma conta no motor) e pular o igual, em vez de anotar planta por planta | `WildsChunkContent.swap` |
| Duas passadas na mesma máscara | Uma pincelada só para os dois canais, com a lista de bytes feita uma vez por raio | `features/destruction/mask_brush.gd` |
| O mesmo trabalho feito duas vezes | Procurar quem chama: a colisão sob uma cratera que se junta a outra era refeita inteira e depois pedaço a pedaço | `features/wilds/wilds_scars.gd` |
| Procura cara todo quadro que quase nunca acha nada (plantas que o fogo queima) | **Thread só dela** sobre cópias, começando na hora do aviso; a thread principal só esconde o achado no quadro seguinte, e o que já sumiu não reenvia o grupo. 0,49 → 0,15 ms por quadro nos 2 primeiros segundos do fogo cheio, mesmas 8869 plantas nos mesmos quadros (sem tela) | `features/wilds/wilds_burnt_plants.gd` |
| Forma de colisão vestida no golpe | A **primeira vez que a forma entra num nó `CollisionShape3D`** custa ~35 µs; a que já passou por um nó, ~4. Passar a forma por um nó de um corpo sem camada durante a carga. Entrar e sair de um corpo pelo `PhysicsServer3D` não poupa nada. Medido no motor de desenvolvimento; no de jogo pronto pode não existir | `features/wilds/wilds_hull_forge.gd` |
| Mudança pequena reenviada a tudo (cada queimado da bola de fogo testava todos os ladrilhos de grama contra todos os cortes e reenviava a máscara de cada um) | Percorrer só as **células embaixo do que mudou** e reenviar **só o que mudou**: um queimado reenvia 1 de 25 ladrilhos, o pedaço longe nenhum | `WildsGrassCuts.masks_by_tile`, `features/wilds/wilds_tile_cut_masks.gd` |
| Um timer ou tween por peça, às centenas | **Um timer só** para todas, pela idade da mais velha | `Destruction._expire_later` |
| Nó "visível" sem nada aceso que segue um osso | Parar o `_process` e quem move o nó (`HandCharge` só segue o que `is_awake`) quando a última partícula morre: seguia a mão e mandava lugar e luz à placa todo quadro (8 chamadas → 0). Esconder só bola e luz, nunca a partícula (ver `Chamada que espera a thread de desenho`) | `features/player/hand_glow.gd` |
| Chão varrido amostra por amostra num quadrado em volta do golpe | Varrer só as amostras **debaixo da pegada** (o retângulo dela, não o quadrado da diagonal) e pedir as fatias por esse tamanho; tirar do laço o que é igual para o golpe inteiro (eixos, plano). Talho do corte riscado: 379 → 192 ms de script, 105 → 73 fatias, o mesmo chão byte a byte (sem tela) | `WildsScarGround.trench_area`, `features/destruction/trench_blade.gd` |
| Cena de efeito instanciada no quadro do golpe | **Estoque pronto na cena** enchido aos poucos (um nó pesado por passo de física) no começo e a cada carga; o golpe só pega. Montar a cena inteira num passo só custou 4 ms: espalhar também as partes dela. Corte: `_slash` 2,1 → 0,35 ms (deitado) e 5,8 → 0,8 ms (riscado), sem tela | `features/destruction/cleave_effect_stock.gd` |
| Trabalho de todo quadro longe demais para se ver | **Descansar pela distância** da câmera e acertar de uma vez na volta. Vitrais da catedral: 205 → 22 ms de script em 11 s de jogo | `features/sky/sun_through_glass.gd` |

C++ (GDExtension) está aprovado para o que continuar pesado depois disso; até agora não precisou.

## Técnicas para a GPU
| Sintoma | O que fazer | Exemplo |
|---|---|---|
| Animar centenas de coisas pela CPU | O **shader** anima a partir do instante de início; nada é reescrito por quadro | `features/wilds/wilds_tree_falls.gd` |
| Copa, capim ou fumaça com dezenas de camadas | Cortar o **vazio** do cartão (hexágono rente ao desenho) e os cartões que nenhum ângulo vê, com a imagem igual | `tools_src/trim_leaf_cards.py` |
| Sombra de copa cara | Malha **só para a sombra**, com menos camadas, mais tronco sem teste de alfa: correndo, 62 → 79 fps | `features/wilds/wilds_thin_crown.gd` |
| Material opaco com teste de alfa | Tirar o teste; ele impede o descarte antecipado | troncos |
| Travada só na **primeira** vez do efeito | É shader compilando: desenhar uma vez no carregamento e **manter vivo**, escondido. Se o material é solto, o shader vai junto e compila de novo | `features/destruction/effect_prewarm.gd` |
| Camada por cima (`material_overlay`) em centenas de peças | É um **segundo desenho** da malha. Pôr o efeito dentro do material (gêmeo do shader com o mesmo `.gdshaderinc`), aquecido antes do golpe; quem não tem gêmeo fica com a camada. Fuligem dos destroços: 430 a 581 desenhos a mais em 1,2 s do estouro → 0 | `features/destruction/sooty_materials.gd` |
| Muitos grupos de longe com 2 ou 3 plantas cada | **Um desenho por malha por pedaço** enquanto o pedaço está quieto; soltar na hora quando algo muda. Parado: 1541 → 1361 desenhos na montanha, 1937 → 1624 na mata; no pico do estouro quase nada (os pedaços da frente estão mexendo) | `features/wilds/wilds_far_groves.gd` |
| Modelo de várias superfícies fazendo sombra | **Malha só da sombra** com todas as superfícies juntas e os níveis de detalhe de cada uma (sem eles, +33 mil triângulos). Bichos: 512 → 432 desenhos de sombra, mesmos triângulos | `features/hub/single_shadow.gd` |
| `MultiMesh` pequeno escrito linha por linha todo quadro | Escrever as linhas num vetor guardado e mandar o **buffer uma vez**: 30 chamadas → 1 por quadro | `features/destruction/smoke_balls.gd` |

## Armadilhas que já custaram tempo
- **Altura que passa por um `Vector3` volta arredondada** (32 bits): comparada com a de 64 bits de antes, metade das amostras "desceu" um décimo de mícron e contou como cavada e queimada (o talho pintava de terra o quadrado inteiro em volta da lâmina). Devolver quanto mudou, não a altura nova, e provar duas varreduras iguais com comparação exata: foi ela que achou o defeito (`tests/unit/test_trench_sweep.gd`).
- **Perfil numa cópia com `class_name` novo**: sem `--import` na cópia o jogo roda com milhares de `SCRIPT ERROR` e a função some do perfil, parecendo ganho. Conferir a contagem de erros do registro antes de ler qualquer número.
- **Adiantou e não usou.** A previsão era jogada fora calada: comparação exata de `float` (usar `is_equal_approx`) e um raio da tempestade que tomava o lugar dela. Todo cálculo adiantado precisa de teste que prove que foi **usado**, e de um dono por quem lança.
- **Rascunho com dado velho.** O que a thread usa muda enquanto ela trabalha: copiar na thread principal o que vem da cena, entrar na **mesma fila** do estrago (senão copia um buraco meio cavado), guardar a hora do último estrago e refazer quando ela muda. O teste compara o chão previsto com o não previsto, amostra por amostra, também com um raio caindo no meio.
- **Rascunho pronto atrás da fila.** O que já está calculado aparece **direto no golpe**; se for para o fim da fila, espera o trabalho miúdo (na explosão cheia, 137 tarefas: a cratera aparecia segundos depois). E o que o golpe vai refazer (acertar as plantas) não se faz também ao abrir.
- **Adiantar não é baratear.** Medir o pior segundo por função antes de adiantar mais: no da explosão, criar as peças é ~2 ms de um quadro de 24 ms (com o perfil ligado); o resto é a física e o desenho delas voando, que é o efeito.
- **Nó fora da árvore não tem transformação global**: `to_local` e `global_position` devolvem zero com erro. Guardar o canto no mundo e contar a partir dele.
- **Nó solto com a fila ainda apontando para ele.** Tarefa com argumento tipado já solto dá erro de script e custou cerca de 30 ms. Tirar da cena na hora e só soltar quando a fila esvaziar.
- **Um lote único para o mundo todo** piorou: perde o corte por distância e o LOD. Lote por pedaço do mundo.
- **Aquecer shader que lê a tela** (`hint_screen_texture`): com ele no aquecimento, parado, o jogo ficou 3 a 4 fps mais lento em duas de três rodadas (cerca de 0,2 ms de GPU). Ficou fora do aquecimento. Suspeita ainda não medida: o primeiro corte de verdade cobrar o mesmo.
- **Desenho numa thread separada** (`thread_model=2` no `project.godot`): o servidor de desenho é uma tarefa do `WorkerThreadPool` e, esperando serviço, pega qualquer outra tarefa da fila; uma conta nossa de 150 ms ali segurava a tela 150 ms (estouro de ~25 para ~10 fps). Conta longa vai em **`OwnThreads`** (`features/wilds/own_threads.gd`), nunca no pool. Com isso, no PC do dono, estouro de 59–69 para 103–105 fps de média (`d93d86a` × `bc9aca0`, 2 voltas alternadas).
- **Chamada que espera a thread de desenho**: tudo que devolve valor do `RenderingServer` espera a fila inteira (`duplicate()` de malha ou de material de shader, `surface_get_arrays`, `MultiMesh.buffer` e `get_aabb` lidos, `create_convex_shape`), e toda `GPUParticles3D` que **passa a visível** pergunta se está parada (`particles_is_inactive`). Guardar cópia na CPU, deixar as partículas visíveis e paradas desde o começo e esconder só o que se vê (`features/combat/fireball.gd`, nó `_look` de `features/destruction/mushroom_cloud.gd`; teste `tests/unit/test_render_waits.gd`). Sem placa isso não se mede: provar por código e teste.
- **Previsão desligada sem ninguém saber.** A carga cheia chama raios que abrem crateras pequenas na área, e a conta adiantada das plantas era desligada de propósito quando havia chão para juntar: nenhuma planta chegava contada e o acerto planta por planta seguia no estouro (~210 ms). Contar também ao juntar (`WildsForeseenGround.seen_over`). Conferir no perfil se a conta adiantada some do instante do golpe.
- **Perfil sem tela** (nuvem, sem placa): mede só o tempo dos scripts por função, alternando commits; a thread de desenho e as esperas por ela não aparecem. Serve para provar ganho de script, nunca de fps.
- **Cortes pequenos na mata densa que não pagam o código** (medidos com `--toggle`): lâmina de um triângulo nos tufos de 36 a 64 m 0,12 ms; sombra das frutas nada; o horizonte inteiro 0,23 ms. O peso está nas árvores (3,2 ms), no capim (1,8) e no SSAO (1,3).
- **Aviso de fim entre threads é com mutex (ou semáforo), não bool solto**: o dado que a tarefa escreveu só vale para quem lê o aviso depois da barreira (`OwnThreads.is_done`).
- **Tarefa que espera uma thread não pode deixar a fila seguir.** Se a `FrameJobs` passa adiante, a tarefa seguinte usa o que a primeira ainda não terminou: um corte em duas árvores no mesmo quadro partia só a última. Parar a fila do quadro quando uma tarefa está segura (`is_held`, teste em `tests/unit/test_frame_jobs.gd`).
- **Uma peça que cresce no lugar de várias empilhadas** muda o que se vê: a mancha única da carga da bola de fogo andava junto com quem conjura andando e o chão queimado atrás voltava limpo. Antes de juntar, ver se as peças podem estar em lugares diferentes (`tests/unit/test_fireball_ground.gd`).
- **Adiar tudo** também falha: a árvore caía 8 s depois da explosão. O que o jogador olha vai na frente da fila.
- **Teto de fila menor sem trabalho menor** só espalha: com o teto de 2000 para 1350 µs e a fila custando o mesmo, a última árvore saiu 0,3 a 0,5 s mais tarde. Descer o teto só na proporção em que a fila ficou mais barata (medidor das peças, sem tela, 3 voltas alternadas). Com o teto em 1180 µs a última árvore ainda caía 0,1 a 0,5 s depois; em 1600 µs, antes (`WildsBreakables.JOB_BUDGET_USEC`).
- **Juntar pedaços vizinhos num desenho** troca o tom de ~4% das árvores: o sorteio de cor sai da posição no mundo e refazê-la de outro canto muda o último bit. Juntar só dentro do pedaço, com os números intocados.
- **O motor escolhe o nível de detalhe pelo desenho inteiro** (distância a um canto da caixa): grupo maior perde detalhe. Dar margem no `lod_bias` do desenho juntado e testar que nenhuma planta fica com menos.
- **Contar desenhos não precisa de placa**: `RenderingServer.viewport_get_render_info` pelo Vulkan por software dá os mesmos desenhos e triângulos; o tempo dele não vale. Tirar um tipo da vista pela camada, não por `visible` (reinicia partículas).
- **Malha lida de volta da placa por cada parte que a usa**: a inteira, a rala, a de sombra e a da queda de uma planta liam as mesmas superfícies (391 avisos de `mesh_get_surface` num jogo real, cada um um quadro esperando a thread de desenho). `MeshSurfaces.arrays_of` e `MeshLods.of` leem uma vez e devolvem cópia funda (vetores empacotados passam por referência); só para malha de vida longa.
- **Pico de 10 a 30 ms no quadro da previsão sem tela é pouco confiável na nuvem**: com 2 núcleos a thread da conta (`WildsFloraSweep`) disputa o núcleo com a principal, e funções baratas (`views_in`, `ground_of`) aparecem com até 10 ms. Trocar o laço de `views_in` pelos pedaços carregados não mudou o pior quadro (30,5 para 32,6 ms): desfeito. Confirmar na L4 antes de mexer.

## Medir direito
- Comparar na **mesma pasta**: o mesmo commit em duas pastas deu números diferentes.
- Fixar o sorteio (raios da tempestade) nos dois lados; senão um raio a mais decide o resultado.
- Três ou mais rodadas, alternando os commits, com a GPU sozinha. Diferença menor que a variação entre rodadas não é resultado.
- Medir também **parado**: melhoria no estouro pode custar fps no resto do jogo.

```
# fps limpo, alternando dois commits numa worktree descartável (com a junction tools)
bash .claude/skills/performance/scripts/bench_ab.sh <worktree> 3 <base> <mudança>
# tempo por função e por fase do quadro
env PROFILE=1 OUT=<pasta> bash .claude/skills/performance/scripts/bench_ab.sh <worktree> 1 <commit>
python .claude/skills/performance/scripts/phases.py <pasta>/*.txt
```
No registro com `PROFILE=1`: `BENCH PROF` = ms por função em cada segundo (`MAX` = pior chamada), `BENCH SLOW` e `BENCH FRAME` = o que havia em cada quadro lento, com shaders compilados (`pipe_*`) e nós criados, `BENCH PHASE` = física, processo e desenho. As funções medidas ficam em `TARGETS`, no começo de `scripts/profile_functions.py`: acrescentar ali as da mudança nova (linha `no <arquivo> <função>` na saída = nome que mudou). O perfilador pesa; serve para achar, não para comparar.

Só as magias de corte e bola de fogo, sem tela: a mesma cena com `-- --spells --out=<saida.json>` (corte deitado, corte riscado, bola de fogo perto e rasante, ~3 min, conta também os nós da cena).

Sem tela (`--headless --fixed-fps 60`, nuvem): `tools_src/cpu_standard.sh <godot> <saida.json>` roda a rota padrão com tempo de jogo fixo e grava o custo de CPU por etapa (média, pior segundo, física); para saber por função, `python .claude/skills/performance/scripts/profile_all.py <pasta do projeto>` instrumenta os scripts **na pasta** (rodar só numa cópia descartável, nunca na pasta de trabalho) e `EXTRA="arquivo.gd:funcao,..."` acrescenta funções. O renderizador falso devolve malhas vazias: ganho em leitura de malha só aparece na L4.
