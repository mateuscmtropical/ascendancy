# Mocap de esgrima → clipes da espada (trabalho em andamento)

Objetivo: trocar os cortes de espada e broquel (hoje KayKit, `tools_src/build_melee_animations.py`) por movimento
capturado de vídeo real de esgrima histórica (CC BY). Primeiro só o **corte 1** (`melee/Slash_Diagonal`, direita →
esquerda); o dono aprova antes do resto (corte 2, de cima, mergulho, escudo, andar com escudo, guarda).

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
   `uvx yt-dlp -f "bv*[height<=480][ext=mp4]" -o "videos/%(id)s.%(ext)s" <url>`
2. Pontos de todos os quadros (CPU basta):
   ```
   pip install mediapipe opencv-python numpy matplotlib
   wget https://storage.googleapis.com/mediapipe-models/pose_landmarker/pose_landmarker_heavy/float16/latest/pose_landmarker_heavy.task
   MOCAP_DIR=<pasta com videos/ e o .task> python tools_src/mocap/extract_landmarks.py
   ```
   Sai `<id>.npz` e `<id>_eventos.jpg`: os golpes rápidos de cada mão (pico de velocidade do pulso, varredura lateral +/-).
3. Conferir um trecho e exportar o JSON que o Blender lê:
   `MOCAP_DIR=... python tools_src/mocap/analyze_window.py <id> <quadro_ini> <quadro_fim>`
   Imprime o comprimento dos membros (desvio pequeno = profundidade boa), a torção ombro/quadril e se esquerda e
   direita trocam. Desenha a figura de frente, de lado e de cima. Copiar o `.json` para `art/animations/mocap/`.
4. Retarget (Blender headless, CPU): preencher `MOCAP_CLIPS` em `tools_src/build_melee_animations.py`, tirar a mesma
   entrada de `CLIPS` e rodar `blender -b --factory-startup -P tools_src/build_melee_animations.py`.
   Precisa do pacote KayKit: `python tools_src/fetch_assets.py kaykit`.

## Estado (6/12)
- Feito: método e licenças; vídeos baixados em 480p; extração rodada no Colab para os 4 vídeos. Os `.npz` ficaram
  só no Colab: **rodar de novo o passo 2**.
- `tools_src/mocap_retarget.py`: escrito e **nunca rodado**. Cada osso recebe a rotação de um quadro de referência
  (direção do osso + normal da dobra do cotovelo/joelho) contra o mesmo quadro na pose T. A coluna divide a torção
  entre a linha do quadril e a dos ombros. A mão da espada segue a linha dos nós dos dedos (indicador − mindinho,
  pontos 20 − 18): numa pegada de martelo ela corre ao longo do cabo. O pé mais baixo vai ao chão e o pé plantado
  fica parado, então o quadril desce e dá o passo junto com as pernas.
- `MOCAP_CLIPS` está vazio: o jogo segue com os clipes KayKit.

## Próximos passos
1. Escolher o corte da direita para a esquerda (mandritto) na folha de eventos, de preferência com o arco perto do
   plano da imagem (a profundidade é o eixo fraco). Rodar `analyze_window.py`: membros estáveis, sem troca E/D.
   Se o esgrimista for canhoto, usar `mirrored=True`.
2. Retempo por fase, a 30 qps: preparação 6, golpe 4, continuação 14 (total 24, segurando a pose final),
   mais a volta à guarda.
3. O jogo não tem root motion e prende os pés no corte: o passo à frente precisa voltar dentro do clipe.
4. A guarda parada (`Sword_Idle`) sai do quadro 0 do `Slash_Diagonal`: mudar o corte muda a guarda.
5. Conferir no Blender o eixo da lâmina: na pose T a lâmina aponta para a frente (-Y no Blender), ver `MAIN_GRIP_BASIS`
   em `features/player/weapon_hands.gd`.
6. Medir `STRIKE/CHAIN/LENGTH_SECONDS_BY_MOVE[SLASH_DIAGONAL]` em `features/combat/unarmed_fighter.gd` (pico de
   velocidade da ponta da lâmina) e rodar `tests/unit/test_sword_and_shield.gd`.
7. Vídeo de revisão: `tests/shots/fight_reel.gd --reel=sword`. Folha lado a lado: HEMA × nosso × Elden Ring,
   de trás e de lado.
