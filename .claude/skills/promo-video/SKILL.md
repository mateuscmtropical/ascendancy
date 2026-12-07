---
name: promo-video
description: Use BEFORE planning, recording, editing or delivering ANY Ascendancy promo/marketing/trailer video. Lists every video already made (never repeat its story, look, music or technique), trailer best practices, the recording/edit pipeline, the review checklist and the delivery rules.
---

# Vídeos de divulgação

Regra do dono: **cada vídeo é novo em história, estilo, música E técnica.** Refazer um formato aprovado, só com o jogo atualizado, é rejeitado ("fez igual o outro, mas pior"). Um vídeo de marketing mostra **tudo que o jogo tem até agora**, não um ponto só.

## Antes de começar
1. Releia a tabela "Já feitos" e escolha conceito + técnica fora dela. Na dúvida, mande um ajudante Haiku pesquisar ideias de trailer e escolha uma que não repita.
2. Liste o que existe no jogo HOJE (todos os PRs abertos: interiores, fazenda, céu, animais, combate, mobs) e monte o vídeo cobrindo tudo. Para filmar o que ainda não está na main, grave numa worktree local com as branches mescladas (sem push).
3. Use todos os recursos da skill `creative-tools`: narração (Fish Audio), música gerada (Google Flow), modelos (Tripo) quando ajudarem.
4. Se o prazo só permitir repetir formato, avise ANTES e deixe o dono decidir.

## Já feitos (não repetir)
| Vídeo | Conceito | Técnica | Música |
|---|---|---|---|
| promo/tour (`promo_shots.gd`, `promo_director.gd`, `full_shots.gd`) | passeio pela cidade | câmeras de jogo em rota, cortes simples | pad ambiente + sinos (`compose_promo_music.py`) — estilo que o dono prefere |
| drone (`drone_reel.tscn`) | sobrevoo | câmera aérea contínua | — |
| épico | — | — | orquestral épico (`compose_epic_music.py`) — o dono NÃO gostou do estilo |
| trailer de marketing (`marketing_shots.gd`, `marketing_timeline.py`, `cut_marketing_trailer.py`) | lenda da mula em cold open, cidade, noite, luta | clipes 60 fps + edição ffmpeg no beat, cartelas Cinzel, grade por ato, letterbox, câmera lenta | `compose_marketing_music.py` |
| "Uma noite em Ascendancy" v1/v2 (`night_take_director.gd`, `night_take_route.gd`) | heroína da praça à cripta e de volta, dia virando noite | plano-sequência sem corte; v2 com câmera em órbita, lanterna | `compose_night_take_music.py` |
| "Every door opens somewhere" (`doors_director.gd`, `doors_route.gd`, `cut_doors_trailer.py`) | heroína jogada de verdade entrando em cada loja, depois casarão, Saci, catedral, cripta, céu, Mula; mosaico das 8 lojas e guilda por último | gameplay real (PlayerController/PlayerCamera do jogo com teclas injetadas, navmesh), cortes de porta dupla (xfade vertopen), mosaico 4x2, legendas e título em IM FELL English | Google Flow Music ("Cozy Town Trailer", 75 BPM) cortada nos compassos. v2: câmera atrás dela vendo o lugar e olhar em volta ao chegar ("sweep"), gráficos no máximo, título sem frase embaixo, entrega completa + comprimida |
| "Hearth and Steel" v2 (`world_action_director.gd`, `world_action_shots_a..e.gd`, `cut_world_action.py`) | vida em paz na vila → ameaça → luta com magia e Mula → ópera com explosão máxima → calma, golpe final, estrelas e título | 54 tomadas de gameplay real em 5 atos, CineRig (órbita, ombro, grua), QA + prévia automática por tomada, diretores agy por ato, corte no compasso | `hearth_and_steel.ogg` (181 s) |
| "The Contract" (`contract_director.gd`, `contract_shots.gd`, `cut_contract_trailer.py`) — **REPROVADO ("horrível, lixo")** | missão do fazendeiro: contrato, javalis, slimes, noite, entrega | 9 tomadas longas na câmera do ombro, HUD na tela, corte no beat | `promo_contrato.m4a`, 99 BPM. Medido: 13 planos em 93 s (mediana 4,7 s), HUD ligado, fogo tapando metade do vídeo, 10 s dela parada, nenhuma comparação com referência |

Acrescente uma linha aqui a cada vídeo entregue.

## Referências do dono: Elden Ring + Zelda (2026-12-07) — LEIA ANTES DE QUALQUER TRAILER
O dono escolheu como base o "ELDEN RING - Official Gameplay Reveal" e o "Zelda: Tears of the Kingdom - Official Trailer #3". Medidas em `docs/trailer_referencias.md`. Vídeos em `Downloads/jogo/refs/` (ref1 = ER, ref2 = Zelda).

| | Planos | Mediana | Por trecho | BPM |
|---|---|---|---|---|
| Elden Ring | 112 em 179 s | 1,2 s | 0-15 s 2,2 · 15-60 1,9 · 60-120 1,2 · 120+ 1,0 | 152 |
| Zelda TotK 3 | 84 em 234 s | 1,7 s | abertura de 15-23 s, depois 1,4-1,9 | 96 |
| The Contract (reprovado) | 13 em 93 s | 4,7 s | 15-60 s: 13 s | 99 |

### O que acontece na tela (não é só tempo de corte)
- **Ação em quase todo plano.** No ER, ~55% dos planos são luta, ~20% mundo e viagem, ~10% clima e história, e o resto é título. A heroína SEMPRE faz algo: golpe, esquiva, magia, cavalgada, salto, escalada.
- **Ela e o inimigo no mesmo quadro, no meio do golpe.** O plano de luta mostra quem ataca, quem recebe, o impacto (faísca, fogo, poeira, lasca voando) e a reação do inimigo. Nunca só ela parada, nem só o bicho.
- **Ameaça que cresce.** O ER vai de soldado a bando, gigante puxando carroça, chefe de elite, dragão cuspindo fogo e chefe final. Mostra escala: bicho grande e ela pequena no quadro.
  - Para nós: javali sozinho → bando de javalis → slimes em grupo → lobos à noite → goblins e bandidos → explosão máxima.
- **Cada plano traz algo NOVO.** O Zelda nunca repete verbo seguido: corre, escala, plana, nada, monta, constrói, luta, lança. Cada plano é um verbo, um lugar, um bicho ou uma magia diferente do anterior.
  - Verbos nossos: andar e correr na vila, montar a Mula, rolar, bloquear com o broquel, cortar com a espada, combo de socos e chutes, bola de fogo.
  - Mais: corte (Cleave) partindo casa, árvore ou morro; explosão com cogumelo; fogo se espalhando no capim; árvore caindo; conversar e aceitar missão; loja; noite com lanterna.
- **Magia e destruição são pico, não fundo.** Cada cor forte (fogo laranja, raio vermelho, azul) é um soco de 0,6 a 1,2 s no clímax. O fogo nunca ocupa metade do vídeo nem tapa ela e o alvo.
- **Dinamismo:** inimigo vindo NA DIREÇÃO da lente, salto atravessando o quadro, entulho voando, câmera andando junto da ação. Zero plano parado: no The Contract ela ficou 10 s parada olhando o portão.
- **Mundo primeiro.**
  - O ER abre com clima (close de armadura, encapuzado, luz de vela) e uma frase do narrador.
  - O Zelda abre com 15 s de céu e ilhas, e o nome do jogo só aparece aos ~20 s, em cima de ação (queda livre).
  - Depois vêm vistas largas (vale, castelo, serra) com ela pequena na paisagem.
- **História contada por narrador:** uma frase curta por bloco, como no ER ("The Golden Order is broken", "Foul Tarnished", "They will fight", "And they will die"). Para nós, a voz Fish "Movie Trailer Voice", com amostra ao dono antes.
- **Rostos e aliados:** os dois usam close de rosto, do vilão e dos aliados. Isso conflita com a regra do dono "câmera atrás dela", então perguntar antes de usar.
- **Fim:** clímax de cortes de ~1 s → preto → título → um último plano curto de impacto (no ER, inimigo pulando; no Zelda, calma) → logo, sem frase (regra do dono).
- **Sem HUD** em nenhum plano: vida, missões, avisos de item, contador de fps.

### Estrutura modelo (proporções do ER, aplicar ao tamanho do vídeo)
| % do vídeo | Bloco | Plano típico | Conteúdo |
|---|---|---|---|
| 0–12% | clima | 2–4 s | detalhe dela, da arma ou do fogo à noite + 1ª frase do narrador |
| 12–30% | mundo | 2–4 s | vistas (vila, campo, serra, céu) com ela pequena; montada ou correndo |
| 30–45% | primeira ameaça | 1–2 s | javali ou bando atacando, primeiros golpes, esquiva |
| 45–60% | escuro/noite | 1–1,5 s | lobos à noite, cripta, lanterna, susto |
| 60–80% | escalada | ~1 s | grupos, bandidos, magias de cores alternadas, destruição |
| 80–92% | clímax | 0,6–1 s | explosão máxima, corte partindo morro ou casa, golpe final |
| 92–100% | título | 3–8 s | preto → título → plano curto → logo |

### Medir ANTES de mostrar (obrigatório)
1. Rodar `tools_src/trailer_measure.py <video> <pasta>` na L4, com `pip install "scenedetect[opencv]" librosa`. Sai: número de planos, mediana por trecho, BPM e folhas `planos_N.png` com um quadro do meio de cada plano.
2. Metas:
   - mediana de 1,2 a 1,8 s;
   - abertura de 2 a 4 s;
   - clímax de até 1 s;
   - nenhum plano acima de 4 s fora da abertura e do título.
3. Olhar as folhas e marcar em cada plano o verbo, o bicho, o lugar e a magia. Reprovar se houver:
   - dois planos seguidos com o mesmo verbo;
   - plano sem ela fazendo nada;
   - luta sem o inimigo no quadro;
   - fogo cobrindo ela e o alvo;
   - HUD visível;
   - menos de ~50% de ação.
4. Para uma referência nova:
   - baixar no PC do dono com o yt-dlp, num venv do scratchpad (o YouTube recusa o IP da L4, e o dono autorizou o download local);
   - subir para a L4 com `colab.py sobe`;
   - medir do mesmo jeito.

## Boas práticas de trailer (pesquisa 2026-11-20)
- Jogo de verdade nos primeiros 2–3 s; nada de logo, fade ou lenda narrada abrindo. Logo/título só no fim (≤ 3 s).
- Gênero claro cedo (exploração, combate). Promessas concretas, não "mundo profundo".
- 60–90 s para o trailer principal da Steam; parar quando acabar material novo.
- Muita gente assiste sem som: a imagem conta sozinha; narração e texto não competem ao mesmo tempo.
- Steam: 1920x1080, 30/60 fps, H.264/AAC. Os 6 primeiros segundos viram o microtrailer.
- Fontes: derek-lieu.com (estrutura Gênero → Gancho → Conteúdo), partner.steamgames.com/doc/store/trailer, howtomarketagame.com.

## Pipeline
- Gravar: `bash tools_src/record.sh <cena.tscn> <saida.avi>` (roda checagem headless antes e falha em qualquer ERROR; janela fora da tela, sem som). Movie writer em fps fixo: o tempo do jogo segue o vídeo.
- Diretor em `tests/promo/<nome>_director.gd` + roteiro em `<nome>_route.gd`/tabela; luz do dia por `hub.set_time_of_day(t)`; esconder UI e avisos do jogo (ex.: `$Prompt` do `SecretPassage`).
- Céu final: se a branch do céu ainda não entrou, gravar com `git show <commit>:art/shaders/sky.gdshader > art/shaders/sky.gdshader` sem commitar.
- Música/narração: gerar antes e cortar o vídeo nos tempos dela, ou retimar as deixas (`CUES`) pelas durações medidas (`NAME legs=`).
- Montagem: ffmpeg (`xstack` para quadros lado a lado, `fade`, `afade`, `-movflags +faststart`).

## Conferência (obrigatória antes de entregar)
- Extrair quadros a cada 1–3 s (e a cada 0,2 s nas curvas e passagens estreitas), montar folha e olhar: câmera dentro de parede/laje, heroína tapada, morador na frente da lente, aviso de UI, objeto flutuando.
- Corrigir e regravar; contar ao dono o que sobrou de defeito.

## Movimento e caminho (erros que o dono já pegou — nunca repetir)
- **Ela só anda onde gente anda**: rua, calçada, praça, trilha. Nunca contra parede, canteiro, sebe, banco. Na vila toda rota a pé passa pela navmesh do jogo (`HeroPilot.go_to` faz sozinho); nunca linha reta entre pontos escolhidos no olho.
- Personagem e câmera com animação de verdade do jogo (entrada injetada), nada de deslizar, teleportar ou lerp de posição. Princípios da Disney (antecipação, arcos, slow-in/out, follow-through) também na câmera.
- **Nada parado**: cada segundo com ação ou movimento dela; pose de carga também tem corpo e câmera se mexendo.
- Nada na frente da lente: árvore/palmeira/poste da vila (sem colisão!), capim e flor com a lente baixa no mato, o corpo da mula, parede. Explosão e magia inteiras dentro do quadro (o cogumelo todo, sem corte na borda, sem quadro branco).
- Mirante/clímax: lente baixa olhando um pouco para cima (ela contra o céu e o vale), nunca de cima para o chão cinza.
- Noite: o diretor clareia (`CinemaLook`: piso de ambiente + luz de preenchimento azul nela); conferir que ela lê na folha.
- Magia carregando no fim da tomada vaza para a próxima: o piloto cancela ao trocar (`HeroPilot.release_all`); o mundo é restaurado de novo durante o assentamento.
- Tomada longe: esperar o chão carregar antes de contar (senão ela cai pelo terreno).

## Conferência automática (antes de gravar a final)
- QA headless por tomada (~25 s por arquivo de tabela): `QA <tomada> occluded= smallest= mean= still= pushing= stuck_at= low= by=` (`tests/promo/shot_qa.gd`, `cine_rig.gd`). Metas: occluded ≤ 0,2 s; tamanho médio 0,15–0,8 da altura da tela; still ≤ 0,3 s; **pushing = 0**; low ≥ 1,1 m no mato.
- Número verde NÃO basta: várias tomadas verdes ficaram ruins no vídeo. Sempre prévia em vídeo (`--preview`, 3D em meia resolução) + folha de quadros 4 qps de cada tomada, olhada antes de aprovar.
- Gravação final em lote pode dar diferente da prévia (estado da tomada anterior: montada, terreno carregando devagar com gráfico no máximo). Compare o QA final com o da prévia; qualquer `pushing`/`stuck_at` novo = olhar os quadros e regravar só aquela tomada sozinha (`--shots=nome`), e cortar com `bruto.avi=nome@cues` extra.
- Dois lotes em paralelo: um voo sobre floresta trava o outro (CPU); ponha os voos no mesmo lote ou grave voos sozinhos.
- Gravação final só depois disso, com marcas de início (`--cues=`) para o corte não depender de somar durações.

## Diretor agy (quando o dono pedir)
- Agy chefe dono do plano e da aprovação; assistentes agy por ato, cada um só no seu arquivo de tabela. Dar a eles o QA e um robô de prévia (pedem `PREVIEW: tomada,...` e recebem as folhas). Chefe pode não conseguir rodar programas: robô roda o QA para ele.
- **Agy aprova só pela imagem** (ordem do dono): para cada tomada, uma linha por fileira da folha com o checklist (ela legível ~35–50% da altura, lente livre, ação todo segundo, caminho de gente, efeito inteiro e noite legível, nível de trailer); qualquer NÃO = refazer. Número verde não aprova.
- Receitas que funcionam: câmera a 2,5–4 m, lente a 1,2–1,6 m; 3/4 de frente no impacto; montada só em chão plano; rota ao longo de cerca/margem, nunca contra; `stuck_at` mostra onde ela empurra; carregando magia ela se mexe; rota longa o bastante para não parar antes do fim.
- Clímax em mirante/crista: a lente do lado do vale fica livre; a do lado do capim alto enche a lente. Se o efeito está do lado ruim, gire a tomada 180° (`facing_deg`) e mande o feitiço para o outro lado, com a câmera `over_shoulder` baixa (1,7 m, 3,4 m atrás) no lado limpo. Ela e os círculos/explosão cabem juntos.
- Lente alta (3+ m) olhando longe deixa ela colada na borda de baixo. Para ela e o céu juntos, use lente baixa (1,6–2 m) num ponto sem capim.
- Mula fora do quadro quando ela anda a pé: `"mula_at": Vector3(...)` na tomada (sem `start: mounted`), longe do eixo da lente.
- Carregando magia ela não anda (o jogo trava o passo): `go` durante a carga vira `pushing`. A pose de carga com as mãos em fogo e a câmera andando já conta como ação.
- Árvore e capim não têm colisão, então o QA não vê folha colada na lente. O robô de prévia reprova `FOLIAGE/OBJECT IN LENS` (`tools_src/lens_check.py`: quadro >85% verde). Prévia + vereditos: `python tools_src/preview_shots.py <tag> tomada1,tomada2`. Rota de corrida passa a 7+ m das árvores.
- Eu reviso cada take final quadro a quadro antes de mostrar qualquer coisa ao dono; trecho de prévia ao dono só depois de conferir caminho, lente e parada.

## Luz, lente e edição (valores em `lighting-atmosphere`)
- Luz da tomada: sol de lado ou por trás (~135° da direção da lente); de frente achata. Clímax e chegadas na hora dourada (contraluz + rim nela); noite com contraste e poças de luz quente, não só escura e azul.
- Lente: lugar e interior 24–35 mm (fov ~53–38°), ela de perto 85 mm (fov ~16°), sem inclinar a câmera em prédio (vertical reta).
- Chuva/neve/poeira só leem com luz atrás; brasa e poeira pedem feixe de luz e glow.
- Edição: mesma taxa de quadros em tudo antes de cortar (misturar fps desliza o áudio); trilha cortada no fim do vídeo com fade de saída; nenhuma conversão de cor escondida no caminho (grade só de propósito, por ato).
- Render longo: guardar quadros/AVI bruto antes de codificar; codificar direto e travar no meio perde tudo.

## Direção de tomada
- Cada tomada tem uma tarefa só: mostrar o espaço, revelar alguém, seguir uma ação, mostrar reação ou segurar o resultado. Movimento de câmera serve à tarefa.
- Um movimento dominante por tomada curta; diminuir no instante do contato ou da revelação. Precisa inverter lado ou atravessar parede: cortar.
- Manter a linha de ação e o lado da tela entre cortes (quem vai para a direita continua indo para a direita). Cruzar só com uma tomada que mostre a nova geografia.
- Enquadrar o caminho inteiro do movimento quando a ação depende do corpo, do alvo ou do objeto; fechar só depois da relação estabelecida.
- Seguindo alguém: dizer quem, de que lado, e como termina o quadro. Toda tomada termina no resultado ou num ponto de referência que a próxima herda.
- Corte só quando a próxima tomada traz informação nova; mudança pequena = mover a câmera.
- Atuação: preparação → ação → reação → recuperação/resultado. Intenção pelo olhar, giro do corpo e troca de peso.
- Vocabulário: zoom (lente) ≠ aproximar (câmera anda); pan/tilt giram parada; travelling desloca; pedestal sobe/desce; arco gira em volta; tremor leve/forte; rolagem.
- **Trailer**: cada bloco prova uma promessa: preparação → ação dela → resposta do mundo/inimigo → recompensa. Aprofundar a mesma promessa (uso mais difícil, consequência maior) antes de pular para outra. Terminar com prova de escopo, não com frase.
- **Magia/golpe especial**: antes do efeito crescer, mostrar quem lança, o alvo, de onde vem o poder e o caminho. Sinal → disparo → prova do poder → resultado ou pose final. Partículas não podem esconder o corpo, o contato nem a reação. Som: aviso antes, pico no disparo/impacto, recua para mostrar o estrago. Câmera lenta só no trecho destacado; a consequência em velocidade normal.
- Som preso ao que se vê; música com um arco ligado aos blocos (apresenta, cresce, pico ou corte, resolve).

## Câmera, título e gráficos (pedidos do dono)
- Mostrando lugares, a câmera vai atrás dela vendo o que ela vê (não de lado nem de frente); dentro, o olhar passeia pelo lugar como quem contempla.
- Título no fim só com o nome do jogo: nada de frase de efeito embaixo.
- Gravar com os gráficos no máximo (a cena de gravação não lê o settings.cfg do jogador; o diretor força pelo GameSettings).

## Entrega
- Três `.mp4` em `C:\Users\mateu\Downloads\jogo\`, 1080p, nome descritivo: qualidade total (`<nome>_full.mp4`, CRF ~12), leve < 98 MB (`_leve`, 30 qps, 2 passes) e WhatsApp ≤ 180 MB (`_whatsapp`, ~170 MB, 60 qps, 2 passes). As duas comprimidas com `aq-mode=3`, senão a noite pixela; `cut_world_action.py` já gera as três. Avisar o dono de mandar no WhatsApp como documento, para não recomprimir.
- Apagar o .avi bruto e as pastas de conferência depois.
- Commitar só os scripts do vídeo (diretor, roteiro, música) na branch do vídeo; nunca o shader do céu emprestado.
