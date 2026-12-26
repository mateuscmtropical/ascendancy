---
name: godot-run
description: Como rodar o jogo, testes headless e tirar prints sem incomodar o usuário (sem som, sem foco, janela fora da tela). Use antes de qualquer execução do Godot neste projeto.
---

# Rodar Godot com segurança

G=tools/Godot_v4.7.2-stable_win64_console.exe (sempre a versão _console para ver a saída).

## Regras
- Nunca mandar input para janela, nunca mexer no mouse. Sem som (`--audio-driver Dummy`).
- Nunca matar processo pelo nome. Se travar, achar o PID pelo CommandLine (`Get-CimInstance Win32_Process`) e matar só o que você abriu.
- Godot abre ALERTA MODAL (OS.alert) em erro fatal (ex.: projeto sem cena principal, project.godot quebrado). Isso aparece na tela do usuário. Prevenção: antes de qualquer execução com janela, rode a mesma coisa com `--headless` (alerta vira só texto no console) e confira que não há erro.
- Sempre passar a cena explícita na linha de comando.
- Usar `timeout` em toda execução.
- Modelo refeito no Blender em que só o `.bin` mudou (UV, normal) NÃO reimporta: o Godot compara o `.gltf`. Apagar `.godot/imported/<modelo>.gltf-*` antes do `--import`, senão foto e teste mostram o modelo velho.
- `class_name`, shader ou arquivo novo só existe para o Godot depois de um `--import`: sem ele o teste falha com "tipo não encontrado". Commitar junto o `.uid` que nasce.
- O `--import` costuma mexer em `.import` de música: `git checkout -q -- art/audio/music` antes do commit (menos se a mudança for sua ou do usuário).
- Não editar a worktree enquanto um Godot (teste, print, bench) roda nela: ele lê metade do arquivo velho e metade do novo.

## Trabalhar em outra worktree
`git worktree add <pasta> -b <ramo> origin/main`, junction `tools` → `tools` do checkout principal, `--import` uma vez. Uma worktree por entrega, uma só para bench (descartável).
Para apagar: **primeiro** desfazer a junction (`[System.IO.Directory]::Delete("<pasta>/tools", $false)` no PowerShell), **depois** `git worktree remove`. Na ordem inversa apaga-se o `tools` de verdade.

## Testes de lógica (sem janela nenhuma)
```
timeout 300 $G --headless --render-thread safe --audio-driver Dummy --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gexit
```
`--headless` = renderer dummy: não gera imagem. Serve para rede, seed, combate, NPC.
- Um arquivo só: somar `-gselect=test_x.gd`. A suíte inteira passa de 4 min: segundo plano.
- `--render-thread safe` é obrigatório no `--headless`: o projeto desenha em thread separada (`thread_model=2`), e o renderizador falso do Godot 4.7.2 não protege as listas de textura e malha. Criar uma enquanto outra é apagada dava, por acaso, `Parameter "texture" is null` ou `Parameter "m" is null` num teste qualquer.
- O GUT **pula calado** o arquivo de teste que não compila. `tests/unit/test_every_test_loads.gd` reprova nesse caso; rodando um arquivo só, conferir que a contagem de testes não veio zerada.
- "Passou" não basta: procurar também `SCRIPT ERROR` na saída.
- O `--headless` **não compila shader**: shader quebrado passa calado na suíte inteira. Mexeu em `.gdshader`/`.gdshaderinc`: compilar com `scripts/compile_shaders.gd` (no PC com a placa, ou na nuvem pelo Vulkan por software com `xvfb-run`, comando no começo do script) e procurar `SHADER ERROR`.

## Magia no mundo aberto
`tests/shots/wilds_blast_shots.tscn` lança a magia de verdade do jogador e tira vários prints numa rodada: `--spell=1,8 --shot-times=2,5,9 --view=player,side,far` (argumentos no começo de `tests/shots/wilds_blast_shots.gd`). O mundo é sorteado por `--seed`; para comparar duas versões, usar a mesma semente e os mesmos instantes.

## Na nuvem (Linux, sem placa de vídeo)
- Godot: baixar `Godot_v4.7.2-stable_linux.x86_64.zip` das releases do GitHub (a rede da nuvem alcança o GitHub) para o scratchpad; `--import` uma vez (~10 min) e a suíte inteira leva ~9 min.
- Blender: `pip install bpy==5.2.0` num venv (Python 3.13) roda os geradores `tools_src/build_*.py` com `python script.py`; render de conferência só em Cycles CPU (EEVEE pede EGL, que não há).
- A suíte sem tela às vezes reprova um teste sorteado com `Unexpected Errors` do motor (`Parameter "t" is null`, `"texture"`, `"m"` ou `"mem"`): é o renderizador de mentira, acontece também na main. Rodar o arquivo de novo, sozinho, antes de procurar defeito.
- Suíte em partes: um processo por arquivo, 3 por vez em 4 núcleos, cada um com seu `XDG_DATA_HOME` (senão dividem os saves): ~14 min.
- `.import` desfeito com `git checkout` pode perder o caminho do cache: o arquivo some para o jogo até o próximo `--import`.
- Prints: Vulkan por software (`VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json`) dentro de `xvfb-run -a -s "-screen 0 1920x1080x24"`, com `--resolution 1920x1080`. O mundo gerado (`wilds.tscn`) não sai nem em 15 min assim; interface vai no palco leve `tests/shots/inventory_shots.tscn` (`--view=inventory|hud --tab=weapons|materials --loot=0`), ~35 s por print.
- Lugares do plano do andar: o palco leve `tests/shots/place_shots.tscn` (só os pedaços em volta da câmera, sem relva nem bichos) sai em 35 a 65 s por print pelo Vulkan por software.
- Pelo Vulkan por software o Godot às vezes não fecha depois do `SHOT` (o processo fica parado sem CPU e o `timeout` inteiro passa): rodar em segundo plano, esperar a linha `SHOT` no log e matar pelo PID.
- `download.blender.org` é bloqueado; a roda `bpy==5.2.0` do pip funciona. Suíte inteira sem prender a máquina: um processo por arquivo, 4 por vez (~16 min).
- Depois do `--import`, não reverter os `.import` de `art/` antes de testar: os do repositório que vieram sem `path=` fazem `load` devolver nulo. Conferir no diff que só entraram caminho e `uid`, e commitar.
- O import tira `_Loop` do nome do clipe: pedir `Sitting_Idle`, não `Sitting_Idle_Loop`.
- Teste com a árvore pausada (inventário aberto): `wait_seconds` do GUT não anda; para esperar o layout de um quadro, `await get_tree().process_frame`.

## Prints (precisa de render real)
Sempre por `tools_src/shot.sh <cena.tscn> <saida.png> [NomeDaCamera3D]` (a cena precisa do nó `tests/shots/shot_capture.gd`). O script:
1. `--import` headless (rodar cena não reimporta asset alterado);
2. roda a cena `--headless` e aborta se houver ERROR (evita alerta modal na tela);
3. escreve `override.cfg` temporário: janela 64x64 sem borda, sem foco, sem splash, `stretch/mode=viewport` (render continua 1920x1080);
4. abre com `--screen 0`; no `_ready` a janela vai para (-20000,-20000); salva PNG e fecha; apaga `override.cfg`.
Usuário reclamou de janela grande abrindo na tela (2026-11-14): nunca abrir Godot com janela normal. `--position` negativo é ignorado (vai para 0,0 do monitor principal = monitor do usuário).
Não pôr "ERROR" em print de debug: o passo 2 trata como falha.
Godot no modo autocontido grava `user://` em `./Godot/app_userdata` (gitignored, com `.gdignore`).
Prints de trabalho: scratchpad. Imagem para o usuário ver: sempre em `C:\Users\mateu\Downloads\jogo\` com nome descritivo (nunca caminho do scratchpad).

## Validação visual
Todo print: ver inteiro + recortes ampliados (PIL, 2–3x) das áreas mudadas, na altura dos olhos do jogador (1.6 m). Ver skill `style-bible`.

## Conferir jogando (vídeo de conferência)
"Compila", "abre" ou "log sem erro" não é validação. Gravar curto e pequeno (`record.sh`) cobrindo parado, andar, virar, o verbo principal, montaria, um efeito, a interface e uma troca de cena; ver o vídeo inteiro. Anotar cada achado como sintoma → camada dona (asset, import, mecânica, interface, cena, luz, efeito) → correção → conferido em vídeo novo. Corrigir na camada dona (problema de asset não se remenda no código do jogo).

| Área | Procurar |
|---|---|
| Imagem | silhueta, costura, textura borrada, troca de LOD saltando, buraco, chão sem colisão, distância de desenho |
| Luz | exposição, sombra dura ou ausente, luz vazando por parede, superfície preta ou estourada, luz do personagem diferente da do cenário |
| Estilo | paleta, contraste e clima da `style-bible`; quadro limpo no estilo errado é falha |
| Efeitos | disparam no evento certo e param (sem laço preso, clarão de um quadro ou efeito depois da morte); escala plausível; nascem no osso/ponto certo e seguem o dono; som junto da animação |
| Frente em movimento | personagem olha para onde anda; golpe e magia saem para a frente; montaria anda de frente; projétil voa para onde aponta |
| Peças juntas | coisa na mão na empunhadura, não dentro do tronco; pés no chão; props apoiados; escala de pessoa × porta × cômodo; nada atravessando durante a animação |
| Jogabilidade | não cai do chão, não prende, não treme; câmera sem entrar em parede; controle sem eixo invertido; interface legível e ligada ao estado real; sem travada |
