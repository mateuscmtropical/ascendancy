# Mocap de esgrima → clipes da espada (trabalho em andamento)

Objetivo: trocar os cortes de espada e broquel (KayKit, `tools_src/build_melee_animations.py`) por movimento
capturado de vídeo real de esgrima histórica (CC BY). Primeiro só o **corte 1** (`melee/Slash_Diagonal`), já capturado;
o dono aprova antes do resto (corte 2, de cima, mergulho, escudo, andar com escudo, guarda).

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

## Estado (6/12, noite)
- **Feito: corte 1** (`melee/Slash_Diagonal`): mandritto de Marozzo, parte 5 (qHQCWcjeo54, quadros 598–650,
  `art/animations/mocap/qHQCWcjeo54_586_676.json`). Guarda alta com a lâmina atravessada atrás da cabeça, a lâmina cai
  à frente, o pé direito passa para trás ~1,2 m e o quadril desce 10 cm na *coda lunga e stretta* (braço da espada
  atirado para trás em linha com a lâmina, broquel à frente), segura e volta à guarda. 38 quadros a 30 qps (1,27 s):
  guarda→preparação 0–8, lâmina estendida no alvo no quadro 12 (0,40 s = `STRIKE_SECONDS_BY_MOVE`), continuação
  até 20, segura até 28, volta até 38. `CHAIN` 0,67 s (chegou na continuação), `LENGTH` 1,27 s.
  Prova: `docs/review/sword_mocap/slash1_video_vs_rig.jpg`. Teste: `tests/unit/test_sword_mocap.gd` (falha 3/6 no
  clipe antigo: duração, quadril que não desce, lâmina que não passa).
- Avaliação honesta contra as referências (Dark Souls 3 / Elden Ring / Sakurai):
  - Tem: passo de verdade com quadril baixo, continuação longa e uma pose final distinta segurada, broquel perto e à
    frente, preparação grande com a lâmina atrás da cabeça.
  - Falta/duvidoso: (1) o vídeo é de perfil, então o lado a lado do corte cai no eixo de profundidade (o fraco): de
    trás o corte lê como descendente do lado direito, de cima para baixo e para trás, não um diagonal que cruza da
    direita para a esquerda. (2) A torção do tronco na preparação é pequena (o esgrimista quase não torce na guarda
    alta); falta o braço do broquel contrabalançando. (3) O passo é para TRÁS (é a esgrima real de Marozzo); jogos
    costumam avançar no golpe. (4) Na continuação o tronco inclina um pouco para trás. (5) Sem prova no jogo com a
    câmera real (a nuvem não tem placa de vídeo): falta um print/vídeo `fight_reel.gd --reel=sword` no PC, e conferir
    o encadeamento corte 1 → corte 2 (KayKit) aos 0,67 s com a base larga.
- Corte 2 e golpe de cima: NÃO assados (o corte 1 precisa da aprovação do dono antes). Candidatos achados:
  - Riverso (esquerda→direita, alterna o lado e o passo do corte 1): parte 1 (O0qB9dA0z6o) quadros ~955–995 (e a
    repetição em ~405–440): lâmina sobre o ombro esquerdo, corta à frente e para a direita com estocada do pé
    direito. Problemas: vídeo 640×360 e pessoa pequena, punho escondido atrás do corpo em 962–970 (visibilidade
    0,34–0,44) e troca de pernas no quadro 964 (tornozelos +0,11 → +0,73 com os pés juntos). Precisa de detecção de
    troca E/D (continuidade das pernas) antes.
  - Mandritto avançando (golpe pesado, de cima): parte 5, quadros ~509–545 ou ~855–905, três quartos de frente: o pé
    direito passa À FRENTE em estocada e a lâmina desce até baixo à frente. Punho sempre do lado direito (−0,3 a −0,5 m).
  - Neste vídeo todos os cortes são mandritti (punho nunca cruza para a esquerda).
- Bloqueios da nuvem: download.blender.org e itch.io barrados pelo proxy (Blender veio do PyPI, `bpy==5.2.3`; KayKit
  reaproveitado do glb). YouTube barrado (vídeos do ramo `fontes/noite`).

## Próximos passos
1. Dono: olhar a folha de prova e o corte no jogo; aprovar ou dizer o que muda (ex.: passo para a frente, mais torção).
2. Se aprovado: riverso (corte 2) com detecção de troca de pernas; golpe de cima (corte 3) do mandritto avançando.
3. Guarda parada (`Sword_Idle`) ainda é a do KayKit; trocar por uma guarda de esgrima capturada muda o começo de todos.
4. Medir os tempos de cada corte novo pela lâmina estendida no alvo (como no corte 1) e rodar os testes.
