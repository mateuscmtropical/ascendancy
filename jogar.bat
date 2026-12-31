@echo off
rem Abre o primeiro andar de Ascendancy (vila no centro, mundo gerado em volta). Usa o Godot portátil de tools\ se existir; senão, "godot" do PATH.
rem Argumentos opcionais: --character=male|female (pula a escolha), --cinematic (tour de câmera), --ruins (começa no campo de ruínas) ou --seed=N (semente do mundo).
rem --wilds abre o modo só mundo gerado (sem a vila); --seed=N escolhe a semente dele.
rem --keep abre esse mesmo mundo diante do portão da masmorra das armaduras vivas (a demo), com o herói pronto para ela; não mexe no seu progresso.
cd /d "%~dp0"
set GODOT=tools\Godot_v4.7.2-stable_win64.exe
if not exist "%GODOT%" set GODOT=godot
rem O Godot usa a escala do monitor principal em todos: com o principal em 150%%, um externo de 1920x1080 virava 2880x1620 e o jogo desenhava 2,25 vezes mais pontos do que a tela mostra.
set __COMPAT_LAYER=HIGHDPIAWARE
start "" "%GODOT%" --path . -- %*
