# Mocap de esgrima → clipes da espada (trabalho em andamento)

> Estado: fora de uso. O dono reprovou os cortes capturados (corpo em pé e duro, broquel aberto); os cortes do jogo
> hoje são escritos por poses-chave em `tools_src/sword_moves.py` e o `build_melee_animations.py` não lê mais
> `MOCAP_CLIPS` nem há `tests/unit/test_sword_mocap.gd`. O texto abaixo fica como registro de como a captura foi feita.

Objetivo: trocar os cortes de espada e broquel (KayKit, `tools_src/build_melee_animations.py`) por movimento
capturado de vídeo real de esgrima histórica (CC BY). Os três cortes do combo já são capturados (`Slash_Diagonal`,
`Slash_Horizontal`, `Chop`); falta o dono aprovar no jogo. Ainda do KayKit: mergulho, escudo, guarda parada.

## Método escolhido: MediaPipe Pose Landmarker (heavy)
- Código Apache-2.0; modelo BlazePose GHUM 3D com model card "LICENSED UNDER Apache License, Version 2.0".
  Pode em jogo público e comercial. Dá 33 pontos 3D (metros, em volta do quadril) por quadro. Roda em **CPU**
  (no Colab rodou em 1 núcleo, ~30 quadros/s de vídeo 480p): não precisa de GPU.
- Descartados:
  - MoCapAnything V2: código e pesos MIT, mas o pipeline baixa o BRIA RMBG-1.4 (CC não comercial) e treina com Truebones Zoo.
  - MotionBERT: código Apache, pesos treinados em Human3.6M/AMASS (dados não comerciais).
  - MocapNET: licença FORTH, só uso não comercial.
  - GVHMR, WHAM, 4D-Humans, FrankMocap: dependem do corpo SMPL (não comercial).

## Vídeos (CC BY; a fonte NUNCA entra no repositório)
Licença conferida com `yt-dlp --print "%(license)s"`:
- Nimico, "Marozzo - Sword & Buckler - assault 1 - part 1": https://www.youtube.com/watch?v=O0qB9dA0z6o (CC BY)
- Nimico, "... part 3": https://www.youtube.com/watch?v=RZLwLqVa828 (CC BY)
- Nimico, "... part 5": https://www.youtube.com/watch?v=qHQCWcjeo54 (CC BY). É o melhor: sozinho, corpo inteiro, câmera parada.
- Stuart Peers, "MS I.33 - Right Shoulder Drill": https://www.youtube.com/watch?v=2d73PlEwbyA (CC BY)
- As partes 2, 4, 6 e 7 e "Tramazzone" do mesmo canal NÃO são CC BY (licença padrão): não usar.

Ao usar um trecho num clipe, pôr a linha de crédito (autor, título, URL, CC BY 4.0) em `CREDITS.md`, numa
seção "Motion capture".

## Comandos
1. Baixar (o YouTube barra o Colab e máquinas de nuvem com "Sign in to confirm you're not a bot"; num PC funciona):
   `uvx yt-dlp -f "bv*[height<=480][ext=mp4]" -o "videos/%(id)s.%(ext)s" <url>`. Os quatro vídeos também estão no
   ramo `fontes/noite` (`git show origin/fontes/noite:fontes/mocap/<id>.mp4 > videos/<id>.mp4`).
2. Pontos de todos os quadros (CPU basta; numa máquina Linux sem tela precisa de `libegl1 libgles2`):
   ```
   pip install mediapipe opencv-python numpy matplotlib
   wget https://storage.googleapis.com/mediapipe-models/pose_landmarker/pose_landmarker_heavy/float16/latest/pose_landmarker_heavy.task
   MOCAP_DIR=<pasta com videos/ e o .task> python tools_src/mocap/extract_landmarks.py
   ```
   Sai `<id>.npz` e `<id>_eventos.jpg`: os golpes rápidos de cada mão (pico de velocidade do pulso, varredura lateral +/-).
   Na nuvem (4 núcleos) os quatro vídeos levaram ~4 min.
   Para conferir um trecho, recortar os quadros em volta do quadril e desenhar pernas e braços por cima: o MediaPipe
   pinta esquerda/direita certo quase sempre; o que parece "troca de pernas" num perfil costuma ser um passo de verdade.
3. Conferir um trecho e exportar o JSON que o Blender lê:
   `MOCAP_DIR=... python tools_src/mocap/analyze_window.py <id> <quadro_ini> <quadro_fim>`
   Imprime o comprimento dos membros (desvio pequeno = profundidade boa), a torção ombro/quadril e se esquerda e
   direita trocam. Desenha a figura de frente, de lado e de cima. Copiar o `.json` para `art/animations/mocap/`.
4. Preencher a entrada em `MOCAP_CLIPS` (`tools_src/build_melee_animations.py`) e rodar
   `blender -b --factory-startup -P tools_src/build_melee_animations.py` (ou, sem Blender instalado,
   `pip install bpy==5.2.3` num venv de Python 3.13 e `python tools_src/build_melee_animations.py`). Sem o pacote KayKit
   (`python tools_src/fetch_assets.py kaykit`, baixa do itch.io) os outros clipes e a guarda são reaproveitados do
   `melee.glb` anterior, iguais (conferido: diferença 0 em todos os canais).
5. Folha de prova (vídeo × nosso boneco no ângulo da câmera do vídeo × de trás, Workbench na CPU; precisa de opencv no
   Python do Blender): `MOCAP_DIR=... python tools_src/mocap/review_sheet.py <clipe> <saida.jpg> [quadros da fonte...]`.
6. `godot --headless --import`, depois `tests/unit/test_sword_mocap.gd` e `tests/unit/test_sword_and_shield.gd`.

## Como o retarget funciona (`tools_src/mocap_retarget.py`)
- Cada osso recebe a rotação de um quadro de referência (direção do osso + normal da dobra do cotovelo/joelho) contra
  o mesmo quadro na pose T; a coluna divide a torção entre a linha do quadril e a dos ombros.
- Frente: o braço do broquel, que aponta para o adversário o trecho todo (o quadril na guarda alta fica de lado).
- Mãos: NÃO seguem os pontos dos dedos. Na velocidade do corte, de perfil, a linha indicador−mindinho pulava 5–160°
  entre quadros. Cada mão mantém o giro de repouso sobre o antebraço (rola com o plano do cotovelo) e o pulso da
  espada dobra pelo ângulo da lâmina lido no vídeo em alguns quadros (`blade_degrees`: 90 = atravessada como na guarda
  alta, pequeno = em linha com o braço). Dedos: a pegada de sempre (`key_constant`).
- Pés: o pé mais baixo vai ao chão; o plantado fica parado (o quadril anda por ele) desde a guarda; o que o passo
  desviou da postura da guarda é devolvido na saída.
- Entrada e saída: o clipe sai da guarda do jogo (`Sword_Idle`, quadro 0) e volta para ela (`blend_in`/`blend_out`,
  suavizado), então encadeia e repousa sem salto.

## Estado (6/12, madrugada)
- Limpeza dos pontos antes da suavização: `despike` (mediana de 7 quadros, `DESPIKE_RADIUS`/`DESPIKE_LIMIT`). Na
  velocidade do corte o pulso borrado ia para trás do cotovelo por 3 quadros (riverso, quadros 982–984): a lâmina
  virava para trás no meio do golpe.
- **Corte 1** (`melee/Slash_Diagonal`): mandritto de Marozzo, parte 5 (qHQCWcjeo54, quadros 598–650,
  `art/animations/mocap/qHQCWcjeo54_586_676.json`). Guarda alta com a lâmina atravessada atrás da cabeça, a lâmina cai
  à frente, o pé direito passa para trás ~1,2 m e o quadril desce 10 cm na *coda lunga e stretta* (braço da espada
  atirado para trás em linha com a lâmina, broquel à frente), segura e volta à guarda. 38 quadros a 30 qps (1,27 s);
  acerto 0,40 s, encadeia 0,67 s. Prova: `docs/review/sword_mocap/slash1_video_vs_rig.jpg`.
- **Corte 2** (`melee/Slash_Horizontal`): riverso de Marozzo, parte 1 (O0qB9dA0z6o, quadros 955–999,
  `O0qB9dA0z6o_945_999.json`). O pé direito passa para trás enquanto a mão da espada dobra até o ombro esquerdo (lâmina
  pendurada atrás), sobe alto e o corte atravessa da esquerda para a direita com o pé direito avançando ~0,9 m em
  estocada e o quadril descendo 10 cm; termina com o braço estendido em linha com a lâmina. Acerto 0,47 s, encadeia
  0,67 s, 1,27 s. Prova: `slash2_video_vs_rig.jpg`. O pé de trás fica plantado até o acerto; depois gira no
  calcanhar (sobe ~6 cm) e anda de volta na volta à guarda.
- **Corte 3** (`melee/Chop`): mandritto de cima avançando, parte 5 (quadros 519–552, `qHQCWcjeo54_510_556.json`).
  O pé direito sai para o lado (pisa em 0,13 s), a lâmina fica em pé sobre a cabeça atrás do broquel (0,30–0,47 s),
  cai pelo alvo (acerto 0,53 s) até embaixo na frente (ponta a ~0,45 m do chão) e segura numa base larga. Encadeia
  0,73 s, 1,27 s. Prova: `slash3_video_vs_rig.jpg` (o recorte do vídeo nessa folha sai descentrado: o tamanho 1080p
  com a pessoa na borda; o boneco está certo).
- Testes: `tests/unit/test_sword_mocap.gd` mede os três (tempos do `UnarmedFighter`, lâmina à frente no acerto, passo,
  quadril, pé no chão, pé plantado, volta à guarda, mão fechada; o riverso atravessa da esquerda para a direita; o de
  cima sobe acima de 1,7 m e desce abaixo de 0,7 m). Os clipes antigos do KayKit falham: riverso sem passo, sem
  quadril e com o pé de trás escorregando; o de cima sem passo, lâmina fora do alvo e sem descer.
- Avaliação honesta:
  - Melhor que o KayKit em tudo o que se mede: passo de verdade, quadril baixo, continuação longa, pose final segurada,
    lâmina que passa pelo alvo. O riverso avança no golpe (o que faltava no corte 1).
  - Fraco: (1) os três vídeos são de perfil ou três quartos, então o lado a lado cai na profundidade (o eixo pior):
    o riverso atravessa ~1 m da esquerda para a direita, mas mais para baixo e para a frente que deitado; não é um
    corte horizontal de jogo. (2) No golpe de cima o resolvedor de pés planta o pé direito e quem "anda" é o esquerdo
    para trás (0,5 m): no vídeo o corpo avança; no jogo o corpo fica no lugar e a base abre para trás. O quadril desce
    só 4 cm. (3) O braço do broquel é ruidoso quando fica atrás do corpo (riverso 0,28 s: o broquel abre para o lado).
    (4) No corte 1 o passo é para trás e a torção do tronco é pequena. (5) Nada foi visto no jogo com a câmera real nem
    encadeado em sequência (a nuvem não tem placa de vídeo): falta `fight_reel.gd --reel=sword` no PC.
  - Os três cortes têm a mesma duração (1,27 s) e encadeiam em 0,67–0,73 s: o combo inteiro fica mais lento que o do
    KayKit (0,4 s no corte 2). Pode pedir tempos mais curtos (comprimir a volta à guarda) depois de jogar.
- Bloqueios da nuvem: download.blender.org e itch.io barrados pelo proxy (Blender veio do PyPI, `bpy==5.2.3`; KayKit
  reaproveitado do glb). YouTube barrado (vídeos do ramo `fontes/noite`). MediaPipe numa máquina sem tela precisa de
  `apt-get install libegl1 libgles2`.

## Próximos passos
1. Dono: jogar o combo (três cortes encadeados) e olhar as três folhas; dizer o que muda (ritmo, passo, torção).
2. Golpe de cima: deixar o corpo avançar sobre o pé da frente (o resolvedor teria de plantar o pé de trás quando o
   vídeo mostra avanço; ex.: opção `planted_foot` por clipe em `MOCAP_CLIPS`).
3. Guarda parada (`Sword_Idle`) ainda é a do KayKit; trocar por uma guarda de esgrima capturada muda o começo de todos.
4. Mergulho (`Jump_Chop`) e escudo (`Blocking`) seguem do KayKit.
